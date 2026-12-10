const LogService = game:GetService("LogService")

const AccountData = require("@Shared/Accounts/AccountData")
const BlinkServer = require("@ServerNetwork/BlinkServer")
const Difficulty = require("@Shared/Towers/Difficulty")
const EconomyConfig = require("@Config/Economy")
const EconomyFeatures = require("@Shared/Shop/EconomyFeatures")
const Events = require("@Server/Events")
const Formatting = require("@Shared/Formatting")
const GamePasses = require("@Server/Shop/GamePasses")
const MessagesConfig = require("@Config/Messages")
const ProjectConfig = require("@Config/Project")
const TowerRegistry = require("@Server/Towers/TowerRegistry")
const TowerTickets = require("@Shared/Shop/TowerTickets")
const TowerTypes = require("@Shared/Towers/TowerTypes")

type TowerInfo = TowerTypes.TowerInfo

const TicketConfig = EconomyConfig.tickets
const Data = AccountData.Server

const Tickets = {}

const function allowsRebeats(folder: Instance?, acronym: string): boolean
	const attribute = if folder ~= nil then folder:GetAttribute("AllowRebeats") else nil
	if type(attribute) == "boolean" then
		return attribute
	end
	const override = TicketConfig.perTower[acronym]
	return override ~= nil and override.allowRebeats == true
end

const function cooldownKey(acronym: string): string
	return `TowerTicket:{acronym}`
end

const function cooldownSeconds(): number
	return math.max(0, TicketConfig.cooldownDays * 86400)
end

function Tickets.sendCooldowns(player: Player): ()
	if
		not EconomyFeatures.ticketsEnabled()
		or cooldownSeconds() <= 0
		or Data.GetState(player) ~= "Ready"
	then
		return
	end

	const remaining: { [string]: number } = {}
	for acronym in Difficulty.allTowers() do
		const tower = TowerRegistry.get(acronym)
		const folder = if tower ~= nil then tower.folder else nil
		if allowsRebeats(folder, acronym) or TowerTickets.baseReward(acronym, folder) == 0 then
			continue
		end
		const onCooldown, seconds = Data.PeekCooldown(player, cooldownKey(acronym))
		if onCooldown then
			remaining[acronym] = seconds
		end
	end
	if next(remaining) ~= nil then
		BlinkServer.TicketCooldowns.Fire(player, remaining)
	end
end

function Tickets.awardTickets(player: Player, tower: TowerInfo, multiplier: number?): number
	if not EconomyFeatures.ticketsEnabled() or Data.GetState(player) ~= "Ready" then
		return 0
	end

	const acronym = tower.folder.Name
	const baseReward = TowerTickets.baseReward(acronym, tower.folder)
	if baseReward == 0 then
		return 0
	end
	const reward = TowerTickets.reward(
		baseReward,
		GamePasses.getTowerTicketMultiplier(player),
		multiplier or 1
	)
	if reward <= 0 then
		return 0
	end

	const seconds = cooldownSeconds()
	const key = cooldownKey(acronym)
	const armed = not allowsRebeats(tower.folder, acronym) and seconds > 0
	if armed then
		const onCooldown = Data.OnCooldown(player, key, seconds)
		if onCooldown then
			return 0
		end
	end

	const success, message = pcall(function()
		-- Tagged, or the award reaches no economy analytics: Scribe emits only
		-- for a tagged mutation, and untagged awards would show tickets spent
		-- and none earned.
		Data.Get(player).tickets.Increment(reward, {
			Flow = "Source",
			TransactionType = "Gameplay",
			ItemSku = acronym,
		})
	end)
	if not success then
		if armed then
			Data.ClearCooldown(player, key)
		end
		LogService:Warn("Failed to award Tickets for {player} on {tower}: {reason}", {
			player = player.Name,
			userId = player.UserId,
			tower = acronym,
			reason = tostring(message),
		})
		return 0
	end

	if armed then
		BlinkServer.TicketCooldowns.Fire(player, { [acronym] = seconds })
	end
	Events.ticketsAwarded:Fire(player, reward, "Tower")
	const color = Difficulty.getTowerColors(acronym):ToHex()
	BlinkServer.ClientNotification.Fire(
		player,
		Formatting.fill(MessagesConfig.rewards.towerTickets, {
			Amount = tostring(reward),
			Currency = Formatting.currencyWord(reward),
			Tower = `<font color="#{color}">{acronym}</font>`,
			TowerWord = ProjectConfig.towerWord,
			Cooldown = Formatting.formatCooldown(seconds),
		}),
		nil,
		"Award"
	)

	return reward
end

return Tickets
