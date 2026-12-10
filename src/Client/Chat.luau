const Players = game:GetService("Players")
const TextChatService = game:GetService("TextChatService")

const AccountData = require("@Shared/Accounts/AccountData")
const ChatConfig = require("@Config/Chat")
const EconomyFeatures = require("@Shared/Shop/EconomyFeatures")
const EloProfile = require("@Shared/Accounts/EloProfile")
const Formatting = require("@Shared/Formatting")
const GamePassesConfig = require("@Config/GamePasses")
const GroupRanks = require("@Shared/Accounts/GroupRanks")
const PlayerAttributes = require("@Shared/PlayerAttributes")

type Leaderboard = typeof(AccountData.Client.GetLeaderboard("Elo"))

const ChatTagsData = ChatConfig.tags
const ELO_BOARD = "Elo"
const eloRanks: { [number]: number? } = {}

const gamePassTags: { [number]: string? } = {}
for _, pass in GamePassesConfig do
	if EconomyFeatures.gamePassActive(pass) and pass.kind == "VIP" then
		gamePassTags[pass.id] = pass.chatTag
	end
end

type ResolverData = {
	tag: string?,
	lookup: number,
	attributeConnection: RBXScriptConnection,
}

const resolvers: { [number]: ResolverData? } = {}
const gamePassOwnershipAttributes: { [string]: boolean? } = {}

for gamePassId in gamePassTags do
	gamePassOwnershipAttributes[PlayerAttributes.ownsGamePass(gamePassId)] = true
end

const function tagFromGamePass(player: Player): string?
	for id, name in gamePassTags do
		if player:GetAttribute(PlayerAttributes.ownsGamePass(id)) == true then
			return name
		end
	end
	return nil
end

const function tagFromGroupsAsync(player: Player): string?
	const ranksByGroup: { [number]: { number } } = {}

	const function ranksInAsync(groupId: number): { number }
		const cached = ranksByGroup[groupId]
		if cached ~= nil then
			return cached
		end

		const ranks = GroupRanks.getAsync(player, groupId) or {}
		ranksByGroup[groupId] = ranks
		return ranks
	end

	for _, group in ChatTagsData.byGroup do
		for _, rank in ranksInAsync(group.groupId) do
			const named = group.roles[rank]
			if named ~= nil then
				return named
			end
		end
	end
	return nil
end

const function resolvePlayerTagAsync(player: Player): string?
	const tagName = ChatTagsData.byUser[player.UserId]
		or tagFromGamePass(player)
		or tagFromGroupsAsync(player)

	const tagData = if tagName ~= nil then ChatTagsData.styles[tagName] else nil
	if tagData == nil then
		return nil
	end
	return Formatting.chatTag(tagData)
end

const Chat = {}

const function refreshPlayerTagAsync(player: Player): ()
	const resolver = resolvers[player.UserId]
	if resolver == nil then
		return
	end
	resolver.lookup += 1
	const lookup = resolver.lookup
	const tag = resolvePlayerTagAsync(player)
	-- The group lookup yields: a pass that loaded meanwhile started a newer
	-- lookup, and a player who left has no resolver to write to.
	if resolvers[player.UserId] == resolver and resolver.lookup == lookup then
		resolver.tag = tag
	end
end

const function cachePlayerTagAsync(player: Player): ()
	const existing = resolvers[player.UserId]
	if existing ~= nil then
		existing.attributeConnection:Disconnect()
	end

	resolvers[player.UserId] = {
		tag = nil,
		lookup = 0,
		attributeConnection = player.AttributeChanged:Connect(function(attributeName)
			if gamePassOwnershipAttributes[attributeName] then
				refreshPlayerTagAsync(player)
			end
		end),
	}
	refreshPlayerTagAsync(player)
end

const function getPlayerTag(userId: number): string?
	const resolver = resolvers[userId]
	return if resolver ~= nil then resolver.tag else nil
end

const function updateEloRanks(entries: Leaderboard): ()
	table.clear(eloRanks)
	for _, entry in entries do
		eloRanks[entry.UserId] = entry.Rank
	end
end

function Chat.start(): ()
	if EloProfile.isEnabled() then
		const data = AccountData.Client
		data.OnLeaderboard:Connect(function(name: string, entries: Leaderboard)
			if name == ELO_BOARD then
				updateEloRanks(entries)
			end
		end)
		updateEloRanks(data.GetLeaderboard(ELO_BOARD))
	end

	Players.PlayerAdded:Connect(cachePlayerTagAsync)

	for _, player in Players:GetPlayers() do
		task.spawn(cachePlayerTagAsync, player)
	end

	Players.PlayerRemoving:Connect(function(player)
		const resolver = resolvers[player.UserId]
		if resolver ~= nil then
			resolver.attributeConnection:Disconnect()
		end
		resolvers[player.UserId] = nil
	end)

	TextChatService.OnIncomingMessage = function(
		message: TextChatMessage
	): TextChatMessageProperties
		const props = Instance.new("TextChatMessageProperties")
		const source: TextSource? = message.TextSource
		const player = if source ~= nil then Players:GetPlayerByUserId(source.UserId) else nil
		if player == nil then
			return props
		end

		const rank = eloRanks[player.UserId]
		const tag = getPlayerTag(player.UserId)
		local prefix = message.PrefixText
		if tag ~= nil then
			prefix = `{tag} {prefix}`
		end
		if rank ~= nil then
			prefix = `#{rank} {prefix}`
		end
		if rank ~= nil or tag ~= nil then
			props.PrefixText = prefix
		end

		return props
	end
end

return Chat
