const AccountTypes = require("@Shared/Accounts/AccountTypes")
const Areas = require("@Shared/Teleport/Areas")
const ConfigTypes = require("@Shared/ConfigTypes")
const Difficulty = require("@Shared/Towers/Difficulty")
const ExtendedCompletions = require("@Shared/Towers/ExtendedCompletions")

type Area = ConfigTypes.TeleportArea
type PlayerData = AccountTypes.PlayerData
type World = ConfigTypes.TeleportWorld

export type Card = {
	area: Area,
	sub: Area?,
}

type TowerEntry = {
	acronym: string,
	tower: ConfigTypes.Tower,
}

-- The hub's tower catalogue is fixed for the life of the place.
const towersByArea: { [string]: { TowerEntry }? } = {}
const RingLayout = {}

function RingLayout.cards(world: World): { Card }
	const cards: { Card } = {}
	for _, area in world.areas do
		if area.disabled == true or area.placeId <= 0 then
			continue
		end

		if area.sub ~= true then
			table.insert(cards, { area = area })
			continue
		end

		const last = cards[#cards]
		if last == nil then
			warn(`Config > Worlds: {world.id} > {area.id} is a subrealm with no Area above it.`)
			continue
		end
		if last.sub == nil then
			last.sub = area
		else
			warn(
				`Config > Worlds: {world.id} > {area.id} is a second subrealm under {last.area.id}.`
			)
		end
	end
	return cards
end

function RingLayout.selected(card: Card, onSub: boolean): Area
	if onSub and card.sub ~= nil then
		return card.sub
	end
	return card.area
end

function RingLayout.towers(areaId: string): { TowerEntry }
	const cached = towersByArea[areaId]
	if cached ~= nil then
		return cached
	end
	const wholeAreaExtended = ExtendedCompletions.isExtendedArea(areaId)
	const entries: { TowerEntry } = {}
	for acronym, tower in Difficulty.towersInArea(areaId) do
		if Difficulty.isRush(acronym) then
			continue
		end
		if not wholeAreaExtended and ExtendedCompletions.isExtended(acronym) then
			continue
		end
		table.insert(entries, { acronym = acronym, tower = tower })
	end

	table.sort(entries, function(a: TowerEntry, b: TowerEntry): boolean
		if a.tower.difficulty ~= b.tower.difficulty then
			return a.tower.difficulty < b.tower.difficulty
		end
		return a.acronym < b.acronym
	end)
	towersByArea[areaId] = table.freeze(entries)
	return entries
end

function RingLayout.isBeaten(data: PlayerData, acronym: string): boolean
	return table.find(data.completedTowers, acronym) ~= nil
end

function RingLayout.isAllJumpsOnly(data: PlayerData, acronym: string): boolean
	return not RingLayout.isBeaten(data, acronym)
		and table.find(data.completedAjTowers, acronym) ~= nil
end

function RingLayout.areaProgress(areaId: string, data: PlayerData?): (number, number)
	const entries = RingLayout.towers(areaId)
	if data == nil then
		return 0, #entries
	end

	local beaten = 0
	for _, entry in entries do
		if RingLayout.isBeaten(data, entry.acronym) then
			beaten += 1
		end
	end
	return beaten, #entries
end

function RingLayout.totalProgress(data: PlayerData?): (number, number)
	local beaten = 0
	local total = 0
	for _, area in Areas.list() do
		if ExtendedCompletions.isExtendedArea(area.id) then
			continue
		end
		const areaBeaten, areaTotal = RingLayout.areaProgress(area.id, data)
		beaten += areaBeaten
		total += areaTotal
	end
	return beaten, total
end

return RingLayout
