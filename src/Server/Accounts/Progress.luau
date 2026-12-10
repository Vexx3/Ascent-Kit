const LogService = game:GetService("LogService")

const AccountData = require("@Shared/Accounts/AccountData")
const AccountTypes = require("@Shared/Accounts/AccountTypes")
const Difficulty = require("@Shared/Towers/Difficulty")
const EloProfile = require("@Shared/Accounts/EloProfile")

type TowerStat = AccountTypes.TowerStat

const Data = AccountData.Server

const DEFAULT_STAT: TowerStat = {
	attempts = 0,
	wins = 0,
	allJumpsWins = 0,
	totalTimeSpent = 0,
	bestWinTime = 0,
	bestAjWinTime = 0,
}

const function getDataAsync(player: Player): AccountData.PlayerAccessor?
	if Data.GetState(player) == "Ready" then
		return Data.Get(player)
	end
	const data = AccountData.waitForDataAsync(player)
	return data
end

const function copyStat(value: TowerStat?): TowerStat
	return table.clone(value or DEFAULT_STAT)
end

const function recordWin(
	stat: TowerStat,
	runTime: number,
	boostUsed: boolean,
	allJumps: boolean
): ()
	if allJumps then
		stat.allJumpsWins += 1
		const best = stat.bestAjWinTime
		if not boostUsed and runTime > 0 and (best == 0 or runTime < best) then
			stat.bestAjWinTime = runTime
		end
	else
		stat.wins += 1
		const best = stat.bestWinTime
		if not boostUsed and runTime > 0 and (best == 0 or runTime < best) then
			stat.bestWinTime = runTime
		end
	end

	stat.totalTimeSpent += runTime
end

const function bestTime(stat: TowerStat, allJumps: boolean): number
	return if allJumps then stat.bestAjWinTime else stat.bestWinTime
end

const Progress = {}

function Progress.incrementTowerAttemptAsync(player: Player, towerName: string): ()
	const data = getDataAsync(player)
	if data == nil then
		return
	end

	-- `Child` rather than an index: an acronym spelled like one of Scribe's
	-- methods, such as `Max` or `Count`, would reach the method instead.
	const entry = data.towerStats.Child(towerName)
	const stat = copyStat(entry.Get())
	stat.attempts += 1
	entry.Set(stat)
end

function Progress.addTowerTimeSpentAsync(player: Player, towerName: string, seconds: number): ()
	const data = getDataAsync(player)
	const duration = math.max(seconds, 0)
	if data == nil or duration <= 0 then
		return
	end

	const entry = data.towerStats.Child(towerName)
	const stat = copyStat(entry.Get())
	stat.totalTimeSpent += duration
	entry.Set(stat)
end

function Progress.recordTowerWinAsync(
	player: Player,
	towerName: string,
	runTimeSeconds: number,
	boostUsed: boolean,
	allJumps: boolean?
): (number, number)
	const data = getDataAsync(player)
	if data == nil then
		return 0, 0
	end

	const runTime = math.round(math.max(runTimeSeconds, 0) * 100) / 100
	const entry = data.towerStats.Child(towerName)
	const isAllJumps = allJumps == true
	const stat = copyStat(entry.Get())
	const previous = bestTime(stat, isAllJumps)
	recordWin(stat, runTime, boostUsed, isAllJumps)
	entry.Set(stat)
	return previous, bestTime(stat, isAllJumps)
end

function Progress.incrementRushAttemptAsync(player: Player, rushName: string): ()
	const data = getDataAsync(player)
	if data == nil then
		return
	end

	const entry = data.towerRushStats.Child(rushName)
	const stat = copyStat(entry.Get())
	stat.attempts += 1
	entry.Set(stat)
end

function Progress.recordRushWinAsync(
	player: Player,
	rushName: string,
	runTimeSeconds: number,
	boostUsed: boolean,
	allJumps: boolean?
): (number, number)
	if getDataAsync(player) == nil then
		return 0, 0
	end

	const runTime = math.round(math.max(runTimeSeconds, 0) * 100) / 100
	const isAllJumps = allJumps == true
	local previous, best = 0, 0
	const success, message = Data.Transaction(player, function()
		const data = Data.Get(player)
		data.completedTowerRushes.Add(rushName)
		const entry = data.towerRushStats.Child(rushName)
		const stat = copyStat(entry.Get())
		previous = bestTime(stat, isAllJumps)
		recordWin(stat, runTime, boostUsed, isAllJumps)
		entry.Set(stat)
		best = bestTime(stat, isAllJumps)
	end)
	if not success then
		LogService:Warn("Could not save {rush} completion for {player}: {reason}", {
			rush = rushName,
			player = player.Name,
			userId = player.UserId,
			reason = tostring(message),
		})
		return 0, 0
	end
	return previous, best
end

const function addCompletionAsync(
	player: Player,
	towerName: string,
	points: number,
	allJumps: boolean
): boolean
	if getDataAsync(player) == nil then
		return false
	end

	local added = false
	const success, message = Data.Transaction(player, function()
		const data = Data.Get(player)
		const completed = if allJumps then data.completedAjTowers else data.completedTowers
		if not completed.Add(towerName) then
			return
		end
		const count = if allJumps then data.allJumps else data.towers
		count.Increment(points)
		added = true
	end)
	if not success then
		const what = if allJumps then "all-jumps completion" else "completion"
		LogService:Warn("Could not save {tower} {what} for {player}: {reason}", {
			tower = towerName,
			what = what,
			player = player.Name,
			userId = player.UserId,
			reason = tostring(message),
		})
	end
	return success and added
end

function Progress.incrementTowersAsync(player: Player, towerName: string, points: number): boolean
	return addCompletionAsync(player, towerName, points, false)
end

function Progress.incrementAllJumpsAsync(player: Player, towerName: string, points: number): boolean
	return addCompletionAsync(player, towerName, points, true)
end

const function pointsFor(towerName: string, allJumps: boolean): number
	const tower = Difficulty.getTower(towerName)
	local points = if tower ~= nil then tower.towerPoints or 1 else 1
	if allJumps and tower ~= nil and tower.allJumpsPoints ~= nil then
		points = tower.allJumpsPoints
	end
	return points
end

const function setCompletionAsync(
	player: Player,
	towerName: string,
	allJumps: boolean,
	completed: boolean
): boolean
	if Data.GetState(player) ~= "Ready" then
		return false
	end
	const points = pointsFor(towerName, allJumps)
	const mode: EloProfile.Mode = if allJumps then "AllJumps" else "Normal"

	local changed = false
	const success, message = Data.Transaction(player, function()
		const data = Data.Get(player)
		const set = if allJumps then data.completedAjTowers else data.completedTowers
		const count = if allJumps then data.allJumps else data.towers
		const credits = if allJumps then data.eloAjTowers else data.eloTowers
		if completed then
			if not set.Add(towerName) then
				return
			end
			count.Increment(points)
			if EloProfile.canCredit(mode, false) then
				credits.Add(towerName)
			end
		else
			if not set.Remove(towerName) then
				return
			end
			count.Set(math.max(0, count.Get() - points))
			credits.Remove(towerName)
			data.eloModifierRuns.Remove(EloProfile.modifierKey(mode, towerName))
		end
		data.elo.Set(
			EloProfile.calculate(
				data.eloTowers.Get(),
				data.eloAjTowers.Get(),
				data.eloModifierRuns.Get()
			).score
		)
		changed = true
	end)
	if not success then
		LogService:Warn("Could not change {player}'s {tower} completion: {reason}", {
			player = player.Name,
			userId = player.UserId,
			tower = towerName,
			reason = tostring(message),
		})
	end
	return success and changed
end

function Progress.grantCompletionAsync(
	player: Player,
	towerName: string,
	allJumps: boolean
): boolean
	return setCompletionAsync(player, towerName, allJumps, true)
end

function Progress.revokeCompletionAsync(
	player: Player,
	towerName: string,
	allJumps: boolean
): boolean
	return setCompletionAsync(player, towerName, allJumps, false)
end

return Progress
