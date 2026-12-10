const AccountTypes = require("@Shared/Accounts/AccountTypes")
const Areas = require("@Shared/Teleport/Areas")
const ConfigTypes = require("@Shared/ConfigTypes")
const Difficulty = require("@Shared/Towers/Difficulty")
const EloProfile = require("@Shared/Accounts/EloProfile")
const Formatting = require("@Shared/Formatting")
const MessagesConfig = require("@Config/Messages")
const ProjectConfig = require("@Config/Project")
const TowersConfig = require("@Config/Towers")
const WorldsConfig = require("@Config/Worlds")

type PlayerData = AccountTypes.PlayerData
type Area = ConfigTypes.TeleportArea
type Requirements = ConfigTypes.Requirements
type World = ConfigTypes.TeleportWorld

export type Progress = {
	text: string,
	richText: string,
	met: boolean,
}

const NO_TOWERS: { [string]: number? } = {}
const Locks = MessagesConfig.locks

const function isPlayable(area: Area): boolean
	return area.disabled ~= true and area.placeId > 0
end

const firstRating = Difficulty.ratingRange()
const difficultyRatings: { [string]: number? } = {}
for index, difficulty in TowersConfig.difficulties do
	difficultyRatings[difficulty.name] = firstRating + index - 1
end

const towerRatingsByWorld: { [string]: { [string]: number }? } = {}
const allTowerRatings: { [string]: number? } = {}
const worldByArea: { [string]: string? } = {}
for _, area in Areas.list() do
	worldByArea[area.id] = area.worldId
	if towerRatingsByWorld[area.worldId] == nil then
		towerRatingsByWorld[area.worldId] = {}
	end
end
for acronym, tower in TowersConfig.towers do
	const rating = math.floor(tower.difficulty)
	allTowerRatings[acronym] = rating

	const worldId = worldByArea[tower.area]
	const ratings = if worldId ~= nil then towerRatingsByWorld[worldId] else nil
	if ratings ~= nil then
		ratings[acronym] = rating
	end
end

const playableWorlds: { World } = {}
const areasByPlaceId: { [number]: { world: World, area: Area }? } = {}
for _, world in WorldsConfig.worlds do
	if world.disabled == true then
		continue
	end

	local listed = false
	for _, area in world.areas do
		if not isPlayable(area) then
			continue
		end
		if not listed then
			table.insert(playableWorlds, world)
			listed = true
		end
		if areasByPlaceId[area.placeId] == nil then
			areasByPlaceId[area.placeId] = { world = world, area = area }
		end
	end
end

const TeleportRequirements = {}

function TeleportRequirements.badgeAttribute(badgeId: number): string
	return `OwnsBadge_{badgeId}`
end

function TeleportRequirements.badgeIds(): { number }
	const seen: { [number]: boolean } = {}
	const ids: { number } = {}
	for _, world in WorldsConfig.worlds do
		for _, area in world.areas do
			const requirements = area.requirements
			const badges = if requirements ~= nil then requirements.requiredBadges else nil
			if badges == nil then
				continue
			end
			for _, badge in badges do
				if badge.id > 0 and not seen[badge.id] then
					seen[badge.id] = true
					table.insert(ids, badge.id)
				end
			end
		end
	end
	return ids
end

function TeleportRequirements.getWorlds(): { World }
	return playableWorlds
end

function TeleportRequirements.findArea(worldId: string, areaId: string): (World?, Area?)
	for _, world in playableWorlds do
		if world.id ~= worldId then
			continue
		end

		for _, area in world.areas do
			if area.id == areaId and isPlayable(area) then
				return world, area
			end
		end
		return world, nil
	end
	return nil, nil
end

const function line(
	template: string,
	values: { [string]: string },
	met: boolean,
	color: Color3?
): Progress
	const rich: { [string]: string } = {}
	for key, value in values do
		rich[key] = Formatting.escapeRichText(value)
	end
	const difficulty = rich.Difficulty
	if color ~= nil and difficulty ~= nil then
		rich.Difficulty = `<font color="#{color:ToHex()}">{difficulty}</font>`
	end
	return {
		text = Formatting.fill(template, values),
		richText = Formatting.fill(template, rich),
		met = met,
	}
end

const function counted(
	template: string,
	count: number,
	required: number,
	difficulty: string?,
	color: Color3?
): Progress
	const values: { [string]: string } = {
		Required = tostring(required),
		Count = tostring(math.min(count, required)),
		TowerWord = if required == 1
			then ProjectConfig.towerWord
			else ProjectConfig.towerWordPlural,
	}
	if difficulty ~= nil then
		values.Difficulty = difficulty
	end
	return line(template, values, count >= required, color)
end

const function addCompletionProgress(
	lines: { Progress },
	data: PlayerData,
	world: World?,
	requirements: Requirements
): ()
	const completed: { [string]: boolean } = {}
	for _, acronym in data.completedTowers do
		completed[acronym] = true
	end

	if requirements.requiredTowers ~= nil then
		for _, acronym in requirements.requiredTowers do
			const beaten = completed[acronym] == true
			table.insert(
				lines,
				line(Locks.tower, { Tower = acronym, Count = if beaten then "1" else "0" }, beaten)
			)
		end
	end

	if requirements.towerCompletions == nil and requirements.difficulties == nil then
		return
	end

	const scopedTowers = if requirements.scope == "All" or world == nil
		then allTowerRatings
		else towerRatingsByWorld[world.id] or NO_TOWERS

	local completedCount = 0
	const completedByRating: { [number]: number } = {}
	for acronym in completed do
		const rating = scopedTowers[acronym]
		if rating == nil then
			continue
		end

		completedCount += 1
		completedByRating[rating] = (completedByRating[rating] or 0) + 1
	end

	const requiredCompletions = requirements.towerCompletions
	if requiredCompletions ~= nil then
		table.insert(
			lines,
			counted(
				if requiredCompletions == 1 then Locks.oneCompletion else Locks.completions,
				completedCount,
				requiredCompletions
			)
		)
	end

	if requirements.difficulties == nil then
		return
	end

	for index, difficulty in TowersConfig.difficulties do
		const required = requirements.difficulties[difficulty.name]
		if required == nil then
			continue
		end
		const rating = firstRating + index - 1

		local completedAtOrAbove = 0
		for completedRating, amount in completedByRating do
			if completedRating >= rating then
				completedAtOrAbove += amount
			end
		end
		table.insert(
			lines,
			counted(
				if required == 1 then Locks.oneDifficulty else Locks.difficulty,
				completedAtOrAbove,
				required,
				difficulty.name,
				difficulty.color
			)
		)
	end

	for difficultyName in requirements.difficulties do
		if difficultyRatings[difficultyName] == nil then
			table.insert(lines, line(Locks.misconfigured, {}, false))
			return
		end
	end
end

function TeleportRequirements.progressOf(
	player: Player,
	data: PlayerData,
	world: World?,
	requirements: Requirements,
	ignoreBadges: boolean?
): { Progress }
	const lines: { Progress } = {}
	if requirements.requiredBadges ~= nil and ignoreBadges ~= true then
		for _, badge in requirements.requiredBadges do
			if badge.id <= 0 then
				continue
			end
			const attribute = TeleportRequirements.badgeAttribute(badge.id)
			const owned = player:GetAttribute(attribute) == true
			table.insert(
				lines,
				line(Locks.badge, {
					Badge = badge.name or tostring(badge.id),
					Count = if owned then "1" else "0",
				}, owned)
			)
		end
	end

	addCompletionProgress(lines, data, world, requirements)

	const elo = requirements.elo
	if elo ~= nil and EloProfile.isEnabled() then
		table.insert(
			lines,
			line(Locks.elo, {
				Required = tostring(elo),
				Count = tostring(math.min(math.floor(data.elo), elo)),
			}, data.elo >= elo)
		)
	end
	return lines
end

function TeleportRequirements.getProgress(
	player: Player,
	data: PlayerData,
	world: World,
	area: Area,
	ignoreBadges: boolean?
): { Progress }
	const requirements = area.requirements
	if requirements == nil then
		return {}
	end
	return TeleportRequirements.progressOf(player, data, world, requirements, ignoreBadges)
end

function TeleportRequirements.getLock(
	player: Player,
	data: PlayerData,
	world: World,
	area: Area,
	ignoreBadges: boolean?
): Progress?
	for _, progress in TeleportRequirements.getProgress(player, data, world, area, ignoreBadges) do
		if not progress.met then
			return progress
		end
	end
	return nil
end

function TeleportRequirements.getLockReason(
	player: Player,
	data: PlayerData,
	world: World,
	area: Area,
	ignoreBadges: boolean?
): string?
	const lock = TeleportRequirements.getLock(player, data, world, area, ignoreBadges)
	return if lock ~= nil then lock.text else nil
end

function TeleportRequirements.findAreaByPlaceId(placeId: number): (World?, Area?)
	const found = areasByPlaceId[placeId]
	if found == nil then
		return nil, nil
	end
	return found.world, found.area
end

return TeleportRequirements
