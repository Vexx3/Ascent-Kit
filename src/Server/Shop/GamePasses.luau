const LogService = game:GetService("LogService")
const Players = game:GetService("Players")

const AccountData = require("@Shared/Accounts/AccountData")
const BlinkServer = require("@ServerNetwork/BlinkServer")
const CharacterSpawns = require("@Server/Accounts/CharacterSpawns")
const ConfigTypes = require("@Shared/ConfigTypes")
const CosmeticsService = require("@Server/Cosmetics/CosmeticsService")
const EconomyFeatures = require("@Shared/Shop/EconomyFeatures")
const Events = require("@Server/Events")
const Formatting = require("@Shared/Formatting")
const GamePassesConfig = require("@Config/GamePasses")
const MessagesConfig = require("@Config/Messages")
const PermanentTools = require("@Server/Shop/PermanentTools")
const PlayerAttributes = require("@Shared/PlayerAttributes")
const TowerTickets = require("@Shared/Shop/TowerTickets")
const Trove = require("@Packages/trove")

type PassDefinition = ConfigTypes.GamePass
type ToolPass = ConfigTypes.ToolGamePass

const Data = AccountData.Server

const missingToolWarnings: { [string]: boolean? } = {}
local started = false

const GamePasses = {}

const function setOwnershipAttribute(player: Player, pass: PassDefinition, owned: boolean): ()
	player:SetAttribute(PlayerAttributes.ownsGamePass(pass.id), owned)
end

const function grantTool(player: Player, passName: string, pass: ToolPass): ()
	const template = PermanentTools.findToolTemplate(pass.tool)
	if template == nil then
		if missingToolWarnings[passName] ~= true then
			missingToolWarnings[passName] = true
			warn(
				`Game pass {passName} needs a Tool named {pass.tool} in ServerStorage.TicketShopItems.Tools.`
			)
		end
		return
	end

	PermanentTools.grant(player, template, `GamePass:{passName}`, "GamePass")
end

const function grantTickets(player: Player, passName: string, amount: number): ()
	if amount <= 0 then
		return
	end

	const rewardKey = `GamePass:{passName}:Tickets`
	local granted = false
	const success, message = Data.Transaction(player, function()
		const data = Data.Get(player)
		if not data.claimedGamePassRewards.Add(rewardKey) then
			return
		end
		data.tickets.Increment(amount, {
			Flow = "Source",
			TransactionType = "Gameplay",
			ItemSku = passName,
		})
		granted = true
	end)
	if not success then
		LogService:Warn("Could not grant {pass} tickets to {player}: {reason}", {
			pass = passName,
			player = player.Name,
			userId = player.UserId,
			reason = tostring(message),
		})
		return
	end
	if not granted then
		return
	end

	Events.ticketsAwarded:Fire(player, amount, "GamePass")
	-- After a transaction, which can yield past a player leaving, and firing to
	-- one who has gone makes Blink keep a buffer for them it never frees.
	if player.Parent ~= Players then
		return
	end
	BlinkServer.ClientNotification.Fire(
		player,
		Formatting.fill(MessagesConfig.rewards.gamePassTickets, {
			Amount = tostring(amount),
			Currency = Formatting.currencyWord(amount),
			GamePass = passName,
		}),
		nil,
		"Award"
	)
end

function GamePasses.watch(player: Player, playerTrove: Trove.Trove): ()
	for passName, pass in GamePassesConfig do
		if not EconomyFeatures.gamePassActive(pass) then
			continue
		end
		playerTrove:Add(Data.ObserveOwned(player, passName, function(owned, trial)
			if player.Parent ~= Players then
				return
			end
			setOwnershipAttribute(player, pass, owned)
			if pass.kind == "Tool" then
				if owned then
					grantTool(player, passName, pass)
				else
					PermanentTools.revoke(player, `GamePass:{passName}`)
				end
			elseif pass.kind == "VIP" and owned and not trial then
				CosmeticsService.unlockPlayerCosmetic(player, "Trails", pass.trail)
				grantTickets(player, passName, math.floor(pass.tickets))
			end
			if owned then
				Events.gamePassApplied:Fire(player, passName)
			end
		end) :: Trove.Trackable)
	end
end

const function regrantTools(player: Player): ()
	for passName, pass in GamePassesConfig do
		if
			EconomyFeatures.gamePassActive(pass)
			and pass.kind == "Tool"
			and Data.GetState(player) == "Ready"
		then
			if Data.Owns(player, passName) then
				grantTool(player, passName, pass)
			end
		end
	end
end

function GamePasses.getTowerTicketMultiplier(player: Player): number
	if Data.GetState(player) ~= "Ready" then
		return 1
	end

	return TowerTickets.passMultiplier(function(passName)
		return Data.Owns(player, passName)
	end)
end

function GamePasses.start(): ()
	if started then
		return
	end
	started = true

	CharacterSpawns.each(regrantTools)
end

return GamePasses
