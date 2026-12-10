const ConfigTypes = require("@Shared/ConfigTypes")
const Difficulty = require("@Shared/Towers/Difficulty")
const EconomyFeatures = require("@Shared/Shop/EconomyFeatures")
const GamePassesConfig = require("@Config/GamePasses")
const MessagesConfig = require("@Config/Messages")
const ProjectConfig = require("@Config/Project")

type SavedRunsConfig = ConfigTypes.SavedRunsConfig
type SavedRunSlot = ConfigTypes.SavedRunSlot

export type Lock = {
	wins: number?,
	pass: string?,
	passId: number?,
}

const MAX_SLOTS = 30
const NAME_LENGTH = 24
const MAX_CHECKPOINTS = 200
const MIN_AUTOSAVE_INTERVAL = 5

const SavedRunSlots = {
	MAX_SLOTS = MAX_SLOTS,
	NAME_LENGTH = NAME_LENGTH,
	MAX_CHECKPOINTS = MAX_CHECKPOINTS,
	MIN_AUTOSAVE_INTERVAL = MIN_AUTOSAVE_INTERVAL,
}

function SavedRunSlots.config(): SavedRunsConfig?
	const config = ProjectConfig.savedRuns
	if
		config == nil
		or config.enabled == false
		or not ProjectConfig.allJumpsEnabled
		or MessagesConfig.savedRuns == nil
		or #config.slots == 0
	then
		return nil
	end
	return config
end

function SavedRunSlots.count(): number
	const config = SavedRunSlots.config()
	return if config ~= nil then math.min(#config.slots, MAX_SLOTS) else 0
end

function SavedRunSlots.autoSaveInterval(): number
	const config = SavedRunSlots.config()
	const wanted = if config ~= nil then config.autoSaveInterval else MIN_AUTOSAVE_INTERVAL
	return math.max(wanted, MIN_AUTOSAVE_INTERVAL)
end

function SavedRunSlots.maxCheckpoints(): number
	const config = SavedRunSlots.config()
	const wanted = if config ~= nil then math.floor(config.maxCheckpoints) else 0
	return math.clamp(wanted, 1, MAX_CHECKPOINTS)
end

const function slotAt(index: number): SavedRunSlot?
	const config = SavedRunSlots.config()
	if
		config == nil
		or index ~= math.floor(index)
		or index < 1
		or index > SavedRunSlots.count()
	then
		return nil
	end
	return config.slots[index]
end

const function passId(slot: SavedRunSlot): number?
	const name = slot.gamePass
	const pass = if name ~= nil then GamePassesConfig[name] else nil
	if pass == nil or not EconomyFeatures.gamePassActive(pass) then
		return nil
	end
	return pass.id
end

function SavedRunSlots.isOffered(index: number): boolean
	const slot = slotAt(index)
	if slot == nil then
		return false
	end
	return slot.gamePass == nil or passId(slot) ~= nil
end

function SavedRunSlots.lock(
	index: number,
	allJumpsWins: number,
	ownsPass: (name: string, id: number) -> boolean
): Lock?
	const slot = slotAt(index)
	if slot == nil or not SavedRunSlots.isOffered(index) then
		return {}
	end
	const wins = slot.allJumps
	if wins ~= nil and allJumpsWins < wins then
		return { wins = wins }
	end
	const name = slot.gamePass
	const id = passId(slot)
	if name ~= nil and id ~= nil and not ownsPass(name, id) then
		return { pass = name, passId = id }
	end
	return nil
end

function SavedRunSlots.passIds(): { number }
	const ids: { number } = {}
	for index = 1, SavedRunSlots.count() do
		const slot = slotAt(index)
		const id = if slot ~= nil then passId(slot) else nil
		if id ~= nil and table.find(ids, id) == nil then
			table.insert(ids, id)
		end
	end
	return ids
end

function SavedRunSlots.towerName(acronym: string): string
	const tower = Difficulty.getTower(acronym)
	return if tower ~= nil then tower.name else acronym
end

function SavedRunSlots.cleanName(text: string): string?
	const oneLine = string.gsub(text, "%c", " ")
	const single = string.gsub(oneLine, "%s+", " ")
	const trimmed = string.match(single, "^%s*(.-)%s*$") or ""
	if trimmed == "" or utf8.len(trimmed) == nil then
		return nil
	end
	const cut = utf8.offset(trimmed, NAME_LENGTH + 1)
	return if cut ~= nil then string.sub(trimmed, 1, cut - 1) else trimmed
end

return SavedRunSlots
