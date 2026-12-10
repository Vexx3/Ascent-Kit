const Areas = require("@Shared/Teleport/Areas")
const ConfigTypes = require("@Shared/ConfigTypes")
const Difficulty = require("@Shared/Towers/Difficulty")
const ExtendedCompletions = require("@Shared/Towers/ExtendedCompletions")

type TowerData = ConfigTypes.Tower

type TowerEntry = {
	acronym: string,
	data: TowerData,
}

export type DifficultyEntry = {
	acronym: string,
	data: TowerData,
	areaEmblem: string,
}

export type HardestTower = {
	difficulty: number,
	acronym: string?,
}

const Catalog = {}

function Catalog.buildAreaEntries(areaId: string, extended: boolean): { TowerEntry }
	const entries: { TowerEntry } = {}
	for acronym, towerData in Difficulty.towersInArea(areaId) do
		if not extended and ExtendedCompletions.isExtended(acronym) then
			continue
		end
		table.insert(entries, { acronym = acronym, data = towerData })
	end

	table.sort(entries, function(a: TowerEntry, b: TowerEntry): boolean
		const aRush = Difficulty.isRush(a.acronym)
		const bRush = Difficulty.isRush(b.acronym)
		if aRush ~= bRush then
			return bRush
		end
		return a.data.difficulty < b.data.difficulty
	end)
	return entries
end

function Catalog.buildByDifficulty(
	extended: boolean
): ({ [number]: { DifficultyEntry } }, { number })
	const towersByDifficulty: { [number]: { DifficultyEntry } } = {}
	for _, area in Areas.list() do
		for acronym, towerData in Difficulty.towersInArea(area.id) do
			if not extended and ExtendedCompletions.isExtended(acronym) then
				continue
			end

			const rating = math.floor(towerData.difficulty)
			local entries = towersByDifficulty[rating]
			if entries == nil then
				entries = {}
				towersByDifficulty[rating] = entries
			end
			table.insert(entries, {
				acronym = acronym,
				data = towerData,
				areaEmblem = area.emblem or "",
			})
		end
	end

	const sortedRatings = {}
	for rating in towersByDifficulty do
		table.insert(sortedRatings, rating)
	end
	table.sort(sortedRatings)
	return towersByDifficulty, sortedRatings
end

function Catalog.updateHardest(
	hardest: HardestTower,
	difficulty: number,
	acronym: string
): HardestTower
	if difficulty > hardest.difficulty then
		return { difficulty = difficulty, acronym = acronym }
	end
	return hardest
end

function Catalog.formatProgress(completed: number, total: number, label: string?): (string, number)
	const ratio = if total > 0 then math.clamp(completed / total, 0, 1) else 0
	const tenths = if total > 0
		then math.floor(math.clamp(completed, 0, total) * 1000 / total)
		else 0
	const formattedPercent = string.format("%.1f", tenths / 10)
	const labelText = if label ~= nil and label ~= "" then ` {label}` else ""
	return `{completed}/{total}{labelText} ({formattedPercent}%)`, ratio
end

return Catalog
