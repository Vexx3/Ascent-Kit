const DataStoreService = game:GetService("DataStoreService")
const LogService = game:GetService("LogService")

const AccountData = require("@Shared/Accounts/AccountData")
const Retry = require("@Server/Retry")

export type Kind = "Tower" | "Rush"

type Entry = {
	userId: number,
	time: number,
}

type Write = {
	board: string,
	userId: number,
	centiseconds: number,
	slot: number,
	done: (boolean) -> (),
	cancelled: boolean?,
}

const PREFIXES: { [Kind]: { normal: string, allJumps: string } } = {
	Tower = { normal = "LB_Time_", allJumps = "LB_TimeAJ_" },
	Rush = { normal = "LB_RushTime_", allJumps = "LB_RushTimeAJ_" },
}
-- Roblox refuses a DataStore name longer than this.
const MAX_STORE_NAME = 50
const PAGE_SIZE = 100
const CENTISECONDS = 100
const BUDGET_RESERVE = 2
const BUDGET_WAIT = 1
const WRITE_ATTEMPTS = 3
const WRITE_FIRST_WAIT = 2

const live = AccountData.mode == "Live"
const stores: { [string]: OrderedDataStore? } = {}
const mockBoards: { [string]: { [number]: number }? } = {}
const queue: { [number]: Write? } = {}
local first, last = 1, 0
const pending: { [string]: Write? } = {}
const removing: { [string]: boolean? } = {}
local activeWrite: Write? = nil
local draining = false

const TimesStore = {}

const function store(name: string): OrderedDataStore
	const found = stores[name]
	if found ~= nil then
		return found
	end
	const made = DataStoreService:GetOrderedDataStore(name)
	stores[name] = made
	return made
end

const function hasBudget(requestType: Enum.DataStoreRequestType): boolean
	return DataStoreService:GetRequestBudgetForRequestType(requestType) > BUDGET_RESERVE
end

const function waitForBudgetAsync(requestType: Enum.DataStoreRequestType): ()
	while not hasBudget(requestType) do
		task.wait(BUDGET_WAIT)
	end
end

function TimesStore.boardName(kind: Kind, name: string, allJumps: boolean): string?
	const prefixes = PREFIXES[kind]
	const full = (if allJumps then prefixes.allJumps else prefixes.normal) .. name
	return if #full <= MAX_STORE_NAME then full else nil
end

function TimesStore.longestName(kind: Kind): number
	return MAX_STORE_NAME - #PREFIXES[kind].allJumps
end

function TimesStore.readAsync(board: string): { Entry }?
	if not live then
		const entries: { Entry } = {}
		const times = mockBoards[board]
		if times ~= nil then
			for userId, centiseconds in times do
				table.insert(entries, { userId = userId, time = centiseconds / CENTISECONDS })
			end
		end
		table.sort(entries, function(left: Entry, right: Entry): boolean
			return left.time < right.time
		end)
		for index = #entries, PAGE_SIZE + 1, -1 do
			table.remove(entries, index)
		end
		return entries
	end

	if not hasBudget(Enum.DataStoreRequestType.GetSortedAsync) then
		return nil
	end
	const success, result = pcall(function()
		return store(board):GetSortedAsync(true, PAGE_SIZE):GetCurrentPage()
	end)
	if not success then
		LogService:Warn("Could not read the {board} times board: {reason}", {
			board = board,
			reason = tostring(result),
		})
		return nil
	end

	const entries: { Entry } = {}
	for _, item in result :: { { key: string, value: number } } do
		const userId = tonumber(item.key)
		if userId ~= nil and type(item.value) == "number" and item.value > 0 then
			table.insert(entries, { userId = userId, time = item.value / CENTISECONDS })
		end
	end
	return entries
end

const function drainAsync(): ()
	while first <= last do
		const write = queue[first]
		queue[first] = nil
		first += 1
		if write == nil then
			continue
		end
		pending[`{write.board}/{write.userId}`] = nil
		activeWrite = write

		waitForBudgetAsync(Enum.DataStoreRequestType.SetIncrementSortedAsync)
		const success, reason = Retry.withBackoffAsync(WRITE_ATTEMPTS, WRITE_FIRST_WAIT, function()
			if not write.cancelled then
				store(write.board):SetAsync(tostring(write.userId), write.centiseconds)
			end
			return nil
		end)
		activeWrite = nil
		if not success then
			LogService:Warn("Could not put {userId}'s time on the {board} times board: {reason}", {
				board = write.board,
				userId = write.userId,
				reason = tostring(reason),
			})
		end
		task.spawn(write.done, success and not write.cancelled)
	end
	first, last = 1, 0
	draining = false
end

function TimesStore.write(board: string, userId: number, seconds: number, done: (boolean) -> ()): ()
	const key = `{board}/{userId}`
	if removing[key] then
		task.spawn(done, false)
		return
	end
	const centiseconds = math.round(seconds * CENTISECONDS)
	if not live then
		const times = mockBoards[board] or {}
		mockBoards[board] = times
		times[userId] = centiseconds
		task.spawn(done, true)
		return
	end

	const waiting = pending[key]
	if waiting ~= nil then
		const superseded = waiting.done
		waiting.centiseconds = centiseconds
		waiting.done = done
		task.spawn(superseded, false)
		return
	end
	last += 1
	const write: Write =
		{ board = board, userId = userId, centiseconds = centiseconds, done = done, slot = last }
	pending[key] = write
	queue[last] = write
	if not draining then
		draining = true
		task.spawn(drainAsync)
	end
end

function TimesStore.removeAsync(board: string, userId: number): boolean
	if not live then
		const times = mockBoards[board]
		if times ~= nil then
			times[userId] = nil
		end
		return true
	end

	const key = `{board}/{userId}`
	while removing[key] do
		task.wait(0.1)
	end
	removing[key] = true
	const waiting = pending[key]
	if waiting ~= nil then
		pending[key] = nil
		queue[waiting.slot] = nil
		task.spawn(waiting.done, false)
	end
	const active = activeWrite
	if active ~= nil and active.board == board and active.userId == userId then
		active.cancelled = true
		-- A SetAsync already sent cannot be cancelled. Delete only after it
		-- finishes, and prevent any retry or queued successor from restoring it.
		while activeWrite == active do
			task.wait(0.1)
		end
	end

	waitForBudgetAsync(Enum.DataStoreRequestType.SetIncrementSortedAsync)
	const success, reason = Retry.withBackoffAsync(WRITE_ATTEMPTS, WRITE_FIRST_WAIT, function()
		store(board):RemoveAsync(tostring(userId))
		return nil
	end)
	removing[key] = nil
	if not success then
		LogService:Warn("Could not take {userId} off the {board} times board: {reason}", {
			board = board,
			userId = userId,
			reason = tostring(reason),
		})
	end
	return success
end

return TimesStore
