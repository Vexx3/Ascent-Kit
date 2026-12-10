const Players = game:GetService("Players")
const TextChatService = game:GetService("TextChatService")

const BlinkServer = require("@ServerNetwork/BlinkServer")
const MessagesConfig = require("@Config/Messages")

const muteRevision: { [Player]: number? } = {}
const silenced: { [Player]: { TextSource }? } = {}
const frozen: { [Player]: boolean? } = {}
local started = false

const Moderation = {}

const function silence(player: Player, source: TextSource): ()
	const sources = silenced[player]
	if sources ~= nil and source.CanSend then
		source.CanSend = false
		table.insert(sources, source)
	end
end

const function applyMute(player: Player, on: boolean): ()
	if not on then
		for _, source in silenced[player] or {} do
			source.CanSend = true
		end
		silenced[player] = nil
		return
	end
	silenced[player] = silenced[player] or {}
	for _, descendant in TextChatService:GetDescendants() do
		if descendant:IsA("TextSource") and descendant.UserId == player.UserId then
			silence(player, descendant)
		end
	end
end

const function applyFreeze(player: Player, on: boolean): ()
	const character = player.Character
	const root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
	if root ~= nil and root:IsA("BasePart") then
		root.Anchored = on
	end
end

const function notify(player: Player, message: string): ()
	if player.Parent == Players then
		BlinkServer.ClientNotification.Fire(player, message)
	end
end

function Moderation.mute(player: Player, minutes: number?): ()
	const revision = (muteRevision[player] or 0) + 1
	muteRevision[player] = revision
	applyMute(player, true)
	notify(player, MessagesConfig.commands.muted)

	if minutes ~= nil and minutes > 0 then
		task.delay(minutes * 60, function()
			if muteRevision[player] == revision then
				Moderation.unmute(player)
			end
		end)
	end
end

function Moderation.unmute(player: Player): boolean
	if silenced[player] == nil then
		return false
	end
	muteRevision[player] = (muteRevision[player] or 0) + 1
	applyMute(player, false)
	notify(player, MessagesConfig.commands.unmuted)
	return true
end

function Moderation.setFrozen(player: Player, on: boolean): boolean
	if (frozen[player] == true) == on then
		return false
	end
	if on then
		frozen[player] = true
	else
		frozen[player] = nil
	end
	applyFreeze(player, on)
	return true
end

function Moderation.start(): ()
	if started then
		return
	end
	started = true

	TextChatService.DescendantAdded:Connect(function(descendant)
		if not descendant:IsA("TextSource") then
			return
		end
		const source: TextSource = descendant
		if const player = Players:GetPlayerByUserId(source.UserId) then
			silence(player, source)
		end
	end)

	const function watch(player: Player): ()
		player.CharacterAdded:Connect(function()
			if frozen[player] == true then
				task.defer(applyFreeze, player, true)
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end

	Players.PlayerRemoving:Connect(function(player)
		muteRevision[player] = nil
		silenced[player] = nil
		frozen[player] = nil
	end)
end

return Moderation
