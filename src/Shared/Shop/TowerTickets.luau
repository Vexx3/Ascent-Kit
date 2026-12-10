const ConfigTypes = require("@Shared/ConfigTypes")
const Difficulty = require("@Shared/Towers/Difficulty")
const EconomyConfig = require("@Config/Economy")
const EconomyFeatures = require("@Shared/Shop/EconomyFeatures")
const GamePassesConfig = require("@Config/GamePasses")

const TicketConfig = EconomyConfig.tickets

const TowerTickets = {}

const function ownMultiplier(acronym: string, folder: Instance?): number
	const attribute = if folder ~= nil then folder:GetAttribute("TicketMultiplier") else nil
	if type(attribute) == "number" then
		return attribute
	end
	const override = TicketConfig.perTower[acronym]
	return if override ~= nil and override.multiplier ~= nil then override.multiplier else 1
end

function TowerTickets.baseReward(acronym: string, folder: Instance?): number
	const tower = Difficulty.getTower(acronym)
	const difficulty = if tower ~= nil then Difficulty.getName(tower.difficulty) else "default"
	const reward = TicketConfig.rewards[difficulty] or 0
	if reward == 0 then
		return 0
	end
	const towerType = Difficulty.getTowerType(tower)
	const typeMultiplier = if towerType ~= nil then towerType.ticketMultiplier or 1 else 1
	return math.floor(reward * typeMultiplier * ownMultiplier(acronym, folder))
end

function TowerTickets.passMultiplier(
	owns: (passName: string, pass: ConfigTypes.GamePass) -> boolean
): number
	local multiplier = 1
	for passName, pass in GamePassesConfig do
		if EconomyFeatures.gamePassActive(pass) and pass.kind == "VIP" and owns(passName, pass) then
			multiplier *= pass.ticketMultiplier
		end
	end
	return multiplier
end

function TowerTickets.reward(
	baseReward: number,
	passMultiplier: number,
	modifierMultiplier: number
): number
	return math.floor(baseReward * passMultiplier * math.max(modifierMultiplier, 0))
end

return TowerTickets
