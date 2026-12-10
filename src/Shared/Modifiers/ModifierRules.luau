const ConfigTypes = require("@Shared/ConfigTypes")
const MessagesConfig = require("@Config/Messages")
const ModifiersConfig = require("@Config/Modifiers")
const Portals = require("@Shared/Towers/Portals")
const ProjectConfig = require("@Config/Project")

type Modifier = ConfigTypes.Modifier

export type Mode = "Normal" | "AllJumps"

const SEPARATOR = ","
const MAX_KEY_LENGTH = 32

const ModifierRules = {
	MAX_KEY_LENGTH = MAX_KEY_LENGTH,
	EFFECTS = table.freeze({
		"Spin",
		"LowFieldOfView",
		"Blur",
		"Earthquake",
		"TunnelVision",
		"NoStopping",
		"NoColors",
		"FirstPerson",
		"Darkness",
		"CosmicClone",
		"LowGravity",
		"InvertedMovement",
	}),
}

function ModifierRules.usableKey(key: string): boolean
	return key ~= "" and #key <= MAX_KEY_LENGTH and string.find(key, SEPARATOR, 1, true) == nil
end

const usable: { Modifier } = {}
const byKey: { [string]: Modifier? } = {}
const order: { [string]: number } = {}
for _, modifier in ModifiersConfig.list do
	if ModifierRules.usableKey(modifier.key) and byKey[modifier.key] == nil then
		table.insert(usable, modifier)
		byKey[modifier.key] = modifier
		order[modifier.key] = #usable
	end
end

function ModifierRules.enabled(): boolean
	return ModifiersConfig.enabled and #usable > 0 and MessagesConfig.modifiers ~= nil
end

function ModifierRules.get(key: string): Modifier?
	return byKey[key]
end

function ModifierRules.list(): { Modifier }
	return usable
end

function ModifierRules.normalize(keys: { string }): { string }
	const seen: { [string]: boolean } = {}
	const set: { string } = {}
	for _, key in keys do
		if byKey[key] ~= nil and not seen[key] then
			seen[key] = true
			table.insert(set, key)
		end
	end
	table.sort(set, function(left: string, right: string): boolean
		return order[left] < order[right]
	end)
	return set
end

function ModifierRules.encode(keys: { string }): string
	return table.concat(ModifierRules.normalize(keys), SEPARATOR)
end

function ModifierRules.decode(text: string?): { string }
	if text == nil or text == "" then
		return {}
	end
	return ModifierRules.normalize(string.split(text, SEPARATOR))
end

function ModifierRules.names(keys: { string }): { string }
	const names: { string } = {}
	for _, key in keys do
		const modifier = byKey[key]
		if modifier ~= nil then
			table.insert(names, modifier.name)
		end
	end
	return names
end

function ModifierRules.refusedIn(keys: { string }, mode: Mode): string?
	for _, key in keys do
		const modifier = byKey[key]
		if modifier ~= nil and mode == "AllJumps" and modifier.allJumps == false then
			return key
		end
	end
	return nil
end

function ModifierRules.keepAllowed(keys: { string }, mode: Mode): { string }
	const kept: { string } = {}
	for _, key in keys do
		if ModifierRules.refusedIn({ key }, mode) == nil then
			table.insert(kept, key)
		end
	end
	return kept
end

function ModifierRules.counts(keys: { string }): boolean
	for _, key in keys do
		const modifier = byKey[key]
		if modifier ~= nil and modifier.counts == false then
			return false
		end
	end
	return true
end

function ModifierRules.awardsBadges(keys: { string }): boolean
	for _, key in keys do
		const modifier = byKey[key]
		if modifier ~= nil and modifier.badges == false then
			return false
		end
	end
	return true
end

function ModifierRules.blocksSavedRuns(keys: { string }): string?
	for _, key in keys do
		const modifier = byKey[key]
		if modifier ~= nil and modifier.savedRuns == false then
			return key
		end
	end
	return nil
end

const function clamp(value: number, limits: ConfigTypes.ModifierLimits): number
	return math.clamp(value, limits.min, math.max(limits.min, limits.max))
end

function ModifierRules.ticketMultiplier(keys: { string }): number
	local multiplier = 1
	for _, key in keys do
		const modifier = byKey[key]
		if modifier ~= nil then
			multiplier *= math.max(modifier.tickets or 1, 0)
		end
	end
	return clamp(multiplier, ModifiersConfig.tickets)
end

function ModifierRules.eloWeight(keys: { string }): number
	if #keys == 0 then
		return 1
	end
	local weight = 1
	for _, key in keys do
		const modifier = byKey[key]
		if modifier ~= nil then
			weight += modifier.elo or 0
		end
	end
	return clamp(weight, ModifiersConfig.elo)
end

function ModifierRules.offers(name: string): boolean
	const excluded = ModifiersConfig.excludedTowers
	return Portals.leadsTo(name) and (excluded == nil or table.find(excluded, name) == nil)
end

function ModifierRules.allowsMode(mode: string): boolean
	return mode == "Normal" or (mode == "AllJumps" and ProjectConfig.allJumpsEnabled)
end

return ModifierRules
