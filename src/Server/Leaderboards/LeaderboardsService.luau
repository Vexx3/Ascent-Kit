const Players = game:GetService("Players")
const UserService = game:GetService("UserService")

const AccountData = require("@Shared/Accounts/AccountData")
const AccountTypes = require("@Shared/Accounts/AccountTypes")
const BlinkServer = require("@ServerNetwork/BlinkServer")
const ClientInput = require("@Shared/ClientInput")
const Cooldown = require("@Server/Cooldown")
const ProjectConfig = require("@Config/Project")
const TimesStore = require("@Server/Leaderboards/TimesStore")
const TowersConfig = require("@Config/Towers")

type Kind = TimesStore.Kind
type TowerStats = { [string]: AccountTypes.TowerStat }
type TimeEntry = BlinkServer.TimeEntry
type TimesBoard = BlinkServer.TimesBoard

type Cached = {
	entries: { TimeEntry },
	at: number,
}

const CACHE_SECONDS = 60
const FETCH_WAIT_SECONDS = 10
const NAME_SECONDS = 900
const NAME_CACHE_LIMIT = 2000
const MAX_NAME_LENGTH = 64
const PAGE_SIZE = 100

const Data = AccountData.Server

const enabled = ProjectConfig.leaderboardsEnabled ~= false
local started = false
const requests = Cooldown.burst(4, 10)
const boards: { [string]: Cached? } = {}
const fetching: { [string]: ("Reading" | "Changed")? } = {}
const names: { [number]: { name: string, at: number }? } = {}
local namesHeld = 0

const LeaderboardsService = {}

const function exists(kind: Kind, name: string): boolean
	const isRush = TowersConfig.rushes[name] ~= nil
	if kind == "Rush" then
		return isRush
	end
	return TowersConfig.towers[name] ~= nil and not isRush
end

const function cacheName(userId: number, name: string): ()
	if names[userId] == nil then
		if namesHeld >= NAME_CACHE_LIMIT then
			table.clear(names)
			namesHeld = 0
		end
		namesHeld += 1
	end
	names[userId] = { name = name, at = os.clock() }
end

const function resolveNamesAsync(userIds: { number }): { [number]: string }
	const resolved: { [number]: string } = {}
	const missing: { number } = {}
	const now = os.clock()
	for _, userId in userIds do
		const player = Players:GetPlayerByUserId(userId)
		const known = names[userId]
		if player ~= nil then
			resolved[userId] = player.Name
		elseif known ~= nil and now - known.at < NAME_SECONDS then
			resolved[userId] = known.name
		else
			table.insert(missing, userId)
		end
	end

	if #missing > 0 then
		const success, infos = pcall(function()
			return UserService:GetUserInfosByUserIdsAsync(missing)
		end)
		if success then
			for _, info in infos do
				resolved[info.Id] = info.Username
				cacheName(info.Id, info.Username)
			end
		end
	end

	for _, userId in userIds do
		if resolved[userId] == nil then
			resolved[userId] = tostring(userId)
		end
	end
	return resolved
end

const function invalidateRead(board: string): ()
	if fetching[board] ~= nil then
		fetching[board] = "Changed"
	end
end

const function fetchAsync(board: string): Cached?
	if fetching[board] then
		const startedAt = os.clock()
		while fetching[board] and os.clock() - startedAt < FETCH_WAIT_SECONDS do
			task.wait(0.1)
		end
		return boards[board]
	end

	fetching[board] = "Reading"
	const entries = TimesStore.readAsync(board)
	if entries ~= nil then
		const userIds: { number } = {}
		for _, entry in entries do
			table.insert(userIds, entry.userId)
		end
		const resolved = resolveNamesAsync(userIds)
		const rows: { TimeEntry } = {}
		for _, entry in entries do
			table.insert(rows, {
				userId = entry.userId,
				name = string.sub(resolved[entry.userId], 1, MAX_NAME_LENGTH),
				time = entry.time,
			})
		end
		if fetching[board] == "Reading" then
			boards[board] = { entries = rows, at = os.clock() }
		end
	end
	fetching[board] = nil
	return boards[board]
end

const function patchHeld(board: string, player: Player, seconds: number): ()
	const held = boards[board]
	if held == nil then
		return
	end
	const rows = held.entries
	for index, row in rows do
		if row.userId == player.UserId then
			table.remove(rows, index)
			break
		end
	end
	table.insert(rows, { userId = player.UserId, name = player.Name, time = seconds })
	table.sort(rows, function(left: TimeEntry, right: TimeEntry): boolean
		return left.time < right.time
	end)
	for index = #rows, PAGE_SIZE + 1, -1 do
		table.remove(rows, index)
	end
end

const function boardFor(kind: unknown, name: unknown, allJumps: unknown): string?
	local boardKind: Kind
	if kind == "Tower" then
		boardKind = "Tower"
	elseif kind == "Rush" then
		boardKind = "Rush"
	else
		return nil
	end
	const cleanName = ClientInput.name(name, MAX_NAME_LENGTH)
	if
		cleanName == nil
		or type(allJumps) ~= "boolean"
		or (allJumps and not ProjectConfig.allJumpsEnabled)
	then
		return nil
	end
	if not exists(boardKind, cleanName) then
		return nil
	end
	return TimesStore.boardName(boardKind, cleanName, allJumps)
end

const function requestBoardAsync(player: Player, request: unknown): TimesBoard?
	if type(request) ~= "table" then
		return nil
	end
	const fields = request :: { [string]: unknown }
	const board = boardFor(fields.kind, fields.name, fields.allJumps)
	if board == nil then
		return nil
	end

	const held = boards[board]
	if held ~= nil and os.clock() - held.at < CACHE_SECONDS then
		return { entries = held.entries }
	end
	if not requests.allow(player) then
		return if held ~= nil then { entries = held.entries } else nil
	end
	const fetched = fetchAsync(board)
	return if fetched ~= nil then { entries = fetched.entries } else nil
end

function LeaderboardsService.recordBest(
	player: Player,
	kind: Kind,
	name: string,
	allJumps: boolean,
	seconds: number
): ()
	if not enabled or not ClientInput.isFinite(seconds) or seconds <= 0 then
		return
	end
	const board = TimesStore.boardName(kind, name, allJumps)
	if board == nil then
		return
	end

	TimesStore.write(board, player.UserId, seconds, function(landed)
		if not landed then
			return
		end
		invalidateRead(board)
		patchHeld(board, player, seconds)
		if player.Parent ~= Players or Data.GetState(player) ~= "Ready" then
			return
		end
		Data.Get(player).boardTimes.Child(board).Set(seconds)
	end)
end

function LeaderboardsService.syncPlayer(player: Player): ()
	if not enabled or Data.GetState(player) ~= "Ready" then
		return
	end
	const data = Data.Get(player)
	const written = (data.boardTimes.Get() :: unknown) :: { [string]: number }

	const function offer(kind: Kind, name: string, allJumps: boolean, best: number): ()
		const board = TimesStore.boardName(kind, name, allJumps)
		if board == nil or best <= 0 then
			return
		end
		const onBoard = written[board]
		if onBoard == nil or best < onBoard then
			LeaderboardsService.recordBest(player, kind, name, allJumps, best)
		end
	end

	const function offerAll(kind: Kind, stats: TowerStats): ()
		for name, stat in stats do
			if not exists(kind, name) then
				continue
			end
			offer(kind, name, false, stat.bestWinTime)
			if ProjectConfig.allJumpsEnabled then
				offer(kind, name, true, stat.bestAjWinTime)
			end
		end
	end

	offerAll("Tower", (data.towerStats.Get() :: unknown) :: TowerStats)
	offerAll("Rush", (data.towerRushStats.Get() :: unknown) :: TowerStats)
end

function LeaderboardsService.eraseAsync(userId: number): boolean
	local cleared = true
	const function eraseFromAsync(kind: Kind, name: string): ()
		for _, allJumps in { false, true } do
			const board = TimesStore.boardName(kind, name, allJumps)
			if board == nil then
				continue
			end
			invalidateRead(board)
			boards[board] = nil
			cleared = TimesStore.removeAsync(board, userId) and cleared
			-- Also invalidate reads started while the delete was yielding.
			invalidateRead(board)
			boards[board] = nil
		end
	end

	for acronym in TowersConfig.towers do
		if exists("Tower", acronym) then
			eraseFromAsync("Tower", acronym)
		end
	end
	for rush in TowersConfig.rushes do
		eraseFromAsync("Rush", rush)
	end
	return cleared
end

function LeaderboardsService.start(): ()
	if started or not enabled then
		return
	end
	started = true
	BlinkServer.GetTimesBoard.On(requestBoardAsync)
end

return LeaderboardsService
