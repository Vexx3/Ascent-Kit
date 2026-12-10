const Areas = require("@Shared/Teleport/Areas")
const Difficulty = require("@Shared/Towers/Difficulty")
const TowersConfig = require("@Config/Towers")

const extendedAreas: { [string]: boolean? } = {}
for _, area in Areas.list() do
	if area.extended == true then
		extendedAreas[area.id] = true
	end
end

const ExtendedCompletions = {}

function ExtendedCompletions.isExtendedArea(areaId: string): boolean
	return extendedAreas[areaId] == true
end

function ExtendedCompletions.isExtended(acronym: string): boolean
	if Difficulty.isRush(acronym) then
		return true
	end
	const tower = TowersConfig.towers[acronym]
	if tower == nil then
		return false
	end
	return tower.extended == true or extendedAreas[tower.area] == true
end

return ExtendedCompletions
