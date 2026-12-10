const Players = game:GetService("Players")

const AccountData = require("@Shared/Accounts/AccountData")
const AccountTypes = require("@Shared/Accounts/AccountTypes")
const Areas = require("@Shared/Teleport/Areas")
const Badges = require("@Server/Towers/Badges")
const ConfigTypes = require("@Shared/ConfigTypes")
const EloProfile = require("@Shared/Accounts/EloProfile")
const Events = require("@Server/Events")
const TeleportRequirements = require("@Shared/Teleport/TeleportRequirements")
const TowersConfig = require("@Config/Towers")

type PlayerData = AccountTypes.PlayerData
type Requirements = ConfigTypes.Requirements

type Goal = {
	id: number,
	requirements: Requirements?,
	areas: { { string } },
	sessionSeconds: number?,
	allJumps: boolean,
}

const SESSION_CHECK_INTERVAL = 30

const function areaTowers(areaId: string): { string }
	local wholeAreaExtended = false
	for _, area in Areas.list() do
		if area.id == areaId then
			wholeAreaExtended = area.extended == true
		end
	end
	const towers: { string } = {}
	for acronym, tower in TowersConfig.towers do
		if
			tower.area == areaId
			and TowersConfig.rushes[acronym] == nil
			and (wholeAreaExtended or tower.extended ~= true)
		then
			table.insert(towers, acronym)
		end
	end
	return towers
end

const goals: { Goal } = {}
local timed = false
for _, badge in TowersConfig.goalBadges or {} do
	if badge.id <= 0 then
		continue
	end
	const base: Requirements = {
		towerCompletions = badge.towerCompletions,
		difficulties = badge.difficulties,
		requiredTowers = badge.requiredTowers,
		elo = if EloProfile.isEnabled() then badge.elo else nil,
		scope = "All",
	}
	const hasBase = base.towerCompletions ~= nil
		or base.difficulties ~= nil
		or base.requiredTowers ~= nil
		or base.elo ~= nil
	const requirements: Requirements? = if hasBase then base else nil
	const areas: { { string } } = {}
	for _, areaId in badge.completedAreas or {} do
		table.insert(areas, areaTowers(areaId))
	end
	const minutes = badge.sessionMinutes
	if minutes ~= nil then
		timed = true
	end
	if requirements == nil and #areas == 0 and minutes == nil then
		continue
	end
	const goal: Goal = {
		id = badge.id,
		requirements = requirements,
		areas = areas,
		sessionSeconds = if minutes ~= nil then minutes * 60 else nil,
		allJumps = badge.allJumps == true,
	}
	table.insert(goals, goal)
end

const tried: { [Player]: { [number]: boolean }? } = {}
const joinedAt: { [Player]: number? } = {}
local started = false

const GoalBadges = {}

const function reached(player: Player, data: PlayerData, goal: Goal): boolean
	const completed = if goal.allJumps then data.completedAjTowers else data.completedTowers

	const requirements = goal.requirements
	if requirements ~= nil then
		const counted = table.clone(data)
		counted.completedTowers = completed
		for _, line in TeleportRequirements.progressOf(player, counted, nil, requirements) do
			if not line.met then
				return false
			end
		end
	end

	if #goal.areas > 0 then
		const beaten: { [string]: boolean } = {}
		for _, acronym in completed do
			beaten[acronym] = true
		end
		for _, towers in goal.areas do
			if #towers == 0 then
				return false
			end
			for _, acronym in towers do
				if not beaten[acronym] then
					return false
				end
			end
		end
	end

	const seconds = goal.sessionSeconds
	if seconds ~= nil then
		const joined = joinedAt[player]
		if joined == nil or os.clock() - joined < seconds then
			return false
		end
	end
	return true
end

const function check(player: Player): ()
	const data = AccountData.read(player)
	if data == nil then
		return
	end
	const done: { [number]: boolean } = tried[player] or {}
	tried[player] = done
	for _, goal in goals do
		if done[goal.id] ~= true and reached(player, data, goal) then
			done[goal.id] = true
			Badges.award(player, goal.id)
		end
	end
end

const function joined(player: Player): ()
	if joinedAt[player] == nil then
		joinedAt[player] = os.clock()
	end
end

function GoalBadges.start(): ()
	if started or #goals == 0 then
		return
	end
	started = true

	Players.PlayerAdded:Connect(joined)
	Events.playerDataReady:Connect(check)
	Events.towerWon:Connect(check)
	Events.rushWon:Connect(check)
	Players.PlayerRemoving:Connect(function(player)
		tried[player] = nil
		joinedAt[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		joined(player)
		task.spawn(check, player)
	end

	if timed then
		task.spawn(function()
			while started do
				task.wait(SESSION_CHECK_INTERVAL)
				for _, player in Players:GetPlayers() do
					check(player)
				end
			end
		end)
	end
end

return GoalBadges
