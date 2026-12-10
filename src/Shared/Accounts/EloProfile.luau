const Difficulty = require("@Shared/Towers/Difficulty")
const Elo = require("@Shared/Accounts/Elo")
const EloConfig = require("@Config/Elo")
const ModifierRules = require("@Shared/Modifiers/ModifierRules")
const ProjectConfig = require("@Config/Project")
const TowersConfig = require("@Config/Towers")

export type Mode = "Normal" | "AllJumps"

type Profile = {
	eloTowers: { string },
	eloAjTowers: { string },
	eloModifierRuns: { [string]: string }?,
	elo: number,
}

const RATING_OFFSET = 1 - Difficulty.ratingRange()

const warned: { [string]: boolean? } = {}

const EloProfile = {}

Elo.validate(EloConfig, #TowersConfig.difficulties)

const function modeConfig(mode: Mode): Elo.ModeConfig
	return if mode == "AllJumps" then EloConfig.allJumps else EloConfig.normal
end

function EloProfile.isEnabled(): boolean
	return EloConfig.enabled ~= false
end

const function enabled(mode: Mode): boolean
	const settings = modeConfig(mode)
	return EloProfile.isEnabled()
		and settings.enabled
		and settings.multiplier > 0
		and (mode ~= "AllJumps" or ProjectConfig.allJumpsEnabled)
end

function EloProfile.canCredit(mode: Mode, isRush: boolean): boolean
	return enabled(mode) and (not isRush or modeConfig(mode).countRushClears)
end

function EloProfile.towerWorth(towerId: string, mode: Mode, weight: number): number
	const tower = TowersConfig.towers[towerId]
	if not enabled(mode) or tower == nil then
		return 0
	end
	return Elo.pointsFor(tower.difficulty + RATING_OFFSET, EloConfig.points)
		* modeConfig(mode).multiplier
		* weight
end

const function addClears(weights: { [string]: number }, clears: { string }, mode: Mode): ()
	if not enabled(mode) then
		return
	end

	const weight = modeConfig(mode).multiplier
	for _, towerId in clears do
		const existing = weights[towerId]
		if existing == nil or weight > existing then
			weights[towerId] = weight
		end
	end
end

function EloProfile.modifierKey(mode: Mode, towerId: string): string
	return `{mode}:{towerId}`
end

const function addModifierClears(
	weights: { [string]: number },
	modifierRuns: { [string]: string }
): ()
	for key, set in modifierRuns do
		const mode, towerId = string.match(key, "^(%a+):(.+)$")
		if (mode ~= "Normal" and mode ~= "AllJumps") or towerId == nil then
			continue
		end
		const clearMode: Mode = if mode == "AllJumps" then "AllJumps" else "Normal"
		if not enabled(clearMode) then
			continue
		end
		const weight = modeConfig(clearMode).multiplier
			* ModifierRules.eloWeight(ModifierRules.decode(set))
		const existing = weights[towerId]
		if existing == nil or weight > existing then
			weights[towerId] = weight
		end
	end
end

function EloProfile.calculate(
	normalClears: { string },
	allJumpsClears: { string },
	modifierRuns: { [string]: string }?
): Elo.Score
	const weights: { [string]: number } = {}
	addClears(weights, normalClears, "Normal")
	addClears(weights, allJumpsClears, "AllJumps")
	if modifierRuns ~= nil then
		addModifierClears(weights, modifierRuns)
	end

	const catalog: { [string]: { difficulty: number } } = {}
	for towerId in weights do
		const tower = TowersConfig.towers[towerId]
		if tower ~= nil then
			catalog[towerId] = { difficulty = tower.difficulty + RATING_OFFSET }
		end
	end

	const result = Elo.calculate(weights, catalog, #TowersConfig.difficulties, EloConfig.points)
	for _, towerId in result.excluded do
		if not warned[towerId] then
			warned[towerId] = true
			warn(`Elo excluded {towerId}: missing tower or invalid difficulty in Config > Towers`)
		end
	end
	return result
end

function EloProfile.initialize(data: Profile): ()
	data.elo = EloProfile.calculate(data.eloTowers, data.eloAjTowers, data.eloModifierRuns).score
end

return EloProfile
