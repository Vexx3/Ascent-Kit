const Support = require("./Support")

const task = {
	spawn = function(callback: (...unknown) -> (), ...: unknown)
		callback(...)
	end,
	wait = function()
		return 0
	end,
}

type Item = { key: string, value: number }

const function fakeDataStores()
	const stores: { [string]: { [string]: number } } = {}
	const calls = { sets = 0, reads = 0, removes = 0 }
	const budget: { [string]: number } = {}
	const service = {
		GetOrderedDataStore = function(_, name: string)
			const data = stores[name] or {}
			stores[name] = data
			return {
				SetAsync = function(_, key: string, value: number)
					calls.sets += 1
					data[key] = value
				end,
				RemoveAsync = function(_, key: string)
					calls.removes += 1
					data[key] = nil
				end,
				GetSortedAsync = function(_, ascending: boolean, pageSize: number)
					calls.reads += 1
					const items: { Item } = {}
					for key, value in data do
						table.insert(items, { key = key, value = value })
					end
					table.sort(items, function(left: Item, right: Item): boolean
						if ascending then
							return left.value < right.value
						end
						return left.value > right.value
					end)
					const page = {}
					for index = 1, math.min(pageSize, #items) do
						page[index] = items[index]
					end
					return {
						GetCurrentPage = function()
							return page
						end,
					}
				end,
			}
		end,
		GetRequestBudgetForRequestType = function(_, requestType: EnumItem)
			return budget[requestType.Name] or 100
		end,
	}
	return service, stores, calls, budget
end

const function loadTimesStore(mode: string, dataStores: Support.Loaded, scheduler: Support.Loaded?)
	const tasks = scheduler or task
	return Support.load("src/Server/Leaderboards/TimesStore.luau", {
		["@Shared/Accounts/AccountData"] = { mode = mode },
		["@Server/Retry"] = Support.load("src/Server/Retry.luau", {}, {}, { task = tasks }),
	}, { DataStoreService = dataStores }, { task = tasks })
end

do
	const scheduled: { () -> () } = {}
	const scheduler = {
		spawn = function(callback: Support.Loaded, ...: unknown)
			const args = table.pack(...)
			table.insert(scheduled, function()
				callback(table.unpack(args, 1, args.n))
			end)
		end,
		wait = coroutine.yield,
	}
	const dataStores, stores, calls = fakeDataStores()
	const times = loadTimesStore("Live", dataStores, scheduler)
	local landed: boolean? = nil
	times.write("queued", 1, 42, function(success: boolean)
		landed = success
	end)
	assert(times.removeAsync("queued", 1), "deletion can cancel work before draining starts")
	for _, callback in scheduled do
		callback()
	end
	assert(
		stores.queued["1"] == nil and calls.sets == 0 and landed == false,
		"cancelled writes never land or report success"
	)
	table.clear(scheduled)

	local superseded: boolean? = nil
	local newest: boolean? = nil
	times.write("best", 1, 42, function(ok: boolean)
		superseded = ok
	end)
	times.write("best", 1, 39, function(ok: boolean)
		newest = ok
	end)
	while #scheduled > 0 do
		const callback = table.remove(scheduled, 1) :: () -> ()
		callback()
	end
	assert(
		superseded == false and newest == true and stores.best["1"] == 3900,
		"only the latest queued best lands"
	)

	const original = dataStores.GetOrderedDataStore
	dataStores.GetOrderedDataStore = function(self: unknown, name: string)
		const backing = original(self, name)
		const write = backing.SetAsync
		backing.SetAsync = function(store: unknown, key: string, value: number)
			coroutine.yield()
			write(store, key, value)
		end
		return backing
	end
	times.write("active", 1, 42, function(success: boolean)
		landed = success
	end)
	const drain = coroutine.create(table.remove(scheduled, 1) :: () -> ())
	assert(coroutine.resume(drain))
	local deleted = false
	const erase = coroutine.create(function()
		deleted = times.removeAsync("active", 1)
	end)
	assert(coroutine.resume(erase))
	assert(not deleted, "deletion waits for the outstanding storage write")
	times.write("active", 1, 25, function() end)
	assert(coroutine.resume(drain))
	assert(coroutine.resume(erase))
	for _, callback in scheduled do
		callback()
	end
	assert(
		deleted and stores.active["1"] == nil and landed == false,
		"in-flight and concurrent writes cannot undo deletion"
	)
end

do
	const TimesStore = loadTimesStore("Live", (fakeDataStores()))
	assert(TimesStore.boardName("Tower", "ToH", false) == "LB_Time_ToH", "a tower's Normal board")
	assert(
		TimesStore.boardName("Tower", "ToH", true) == "LB_TimeAJ_ToH",
		"a tower's All Jumps board"
	)
	assert(TimesStore.boardName("Rush", "TR1", false) == "LB_RushTime_TR1", "a rush's Normal board")
	assert(
		TimesStore.boardName("Rush", "TR1", true) == "LB_RushTimeAJ_TR1",
		"a rush's All Jumps board"
	)
	assert(
		TimesStore.boardName("Tower", string.rep("x", 60), false) == nil,
		"a name too long for a DataStore makes no board"
	)
	assert(
		#("LB_TimeAJ_" .. string.rep("x", TimesStore.longestName("Tower"))) == 50,
		"the longest name allowed fills the 50 bytes exactly"
	)
end

do
	const dataStores, stores, calls, budget = fakeDataStores()
	const TimesStore = loadTimesStore("Live", dataStores)

	const landed: { boolean } = {}
	TimesStore.write("LB_Time_ToH", 1, 41.2, function(ok: boolean)
		table.insert(landed, ok)
	end)
	task.wait()
	assert(stores.LB_Time_ToH["1"] == 4120, "a time is stored as whole centiseconds")
	assert(landed[1] == true, "and the caller hears it landed")

	TimesStore.write("LB_Time_ToH", 2, 63.55, function() end)
	TimesStore.write("LB_Time_ToH", 3, 12.01, function() end)
	task.wait()
	const entries = assert(TimesStore.readAsync("LB_Time_ToH"), "a board with times reads")
	assert(#entries == 3, "every time on the board comes back")
	assert(entries[1].userId == 3 and entries[1].time == 12.01, "fastest first, in seconds")
	assert(entries[3].userId == 2, "slowest last")

	budget.GetSortedAsync = 1
	const readsBefore = calls.reads
	assert(TimesStore.readAsync("LB_Time_ToH") == nil, "a board is not read with no budget left")
	assert(calls.reads == readsBefore, "and no request is spent finding that out")
	budget.GetSortedAsync = nil

	assert(TimesStore.removeAsync("LB_Time_ToH", 3), "a player can be taken off a board")
	assert(stores.LB_Time_ToH["3"] == nil, "and their time is gone")
end

do
	const untouchable = setmetatable({}, {
		__index = function(_, key)
			error(`Mock mode reached DataStoreService.{key}`)
		end,
	})
	const TimesStore = loadTimesStore("Mock", untouchable)
	TimesStore.write("LB_Time_ToH", 1, 30.5, function() end)
	TimesStore.write("LB_Time_ToH", 2, 20.25, function() end)
	const entries = assert(TimesStore.readAsync("LB_Time_ToH"), "a mock board reads")
	assert(#entries == 2 and entries[1].userId == 2, "a mock board sorts as a real one")
	TimesStore.removeAsync("LB_Time_ToH", 2)
	assert(
		#assert(TimesStore.readAsync("LB_Time_ToH"), "read again") == 1,
		"and forgets on removal"
	)
end

const dataStores, stores, calls = fakeDataStores()
const TimesStore = loadTimesStore("Live", dataStores)

local clock = 1000
local cooldownOpen = true
local handler: ((Support.Loaded, Support.Loaded) -> Support.Loaded)? = nil
const playersService = {}
const profiles: { [Support.Loaded]: Support.Loaded } = {}
local nameCalls = 0

const function player(userId: number, name: string)
	return { UserId = userId, Name = name, Parent = playersService }
end
playersService.GetPlayerByUserId = function(_, userId: number)
	for each in profiles do
		if each.UserId == userId then
			return each
		end
	end
	return nil
end

const data = {
	GetState = function(who)
		return if profiles[who] ~= nil then "Ready" else "Loading"
	end,
	Get = function(who)
		const profile = profiles[who]
		return {
			boardTimes = {
				Get = function()
					return table.clone(profile.boardTimes)
				end,
				Child = function(key: string)
					return {
						Set = function(value: number)
							profile.boardTimes[key] = value
						end,
					}
				end,
			},
			towerStats = {
				Get = function()
					return profile.towerStats
				end,
			},
			towerRushStats = {
				Get = function()
					return profile.towerRushStats
				end,
			},
		}
	end,
}

const function loadService(allJumpsEnabled: boolean)
	return Support.load("src/Server/Leaderboards/LeaderboardsService.luau", {
		["@Shared/Accounts/AccountData"] = { Server = data, mode = "Live" },
		["@Shared/Accounts/AccountTypes"] = {},
		["@ServerNetwork/BlinkServer"] = {
			GetTimesBoard = {
				On = function(listener)
					handler = listener
				end,
			},
		},
		["@Shared/ClientInput"] = Support.clientInput,
		["@Server/Cooldown"] = {
			burst = function()
				return {
					allow = function()
						return cooldownOpen
					end,
				}
			end,
		},
		["@Config/Project"] = { allJumpsEnabled = allJumpsEnabled },
		["@Server/Leaderboards/TimesStore"] = TimesStore,
		["@Config/Towers"] = {
			towers = {
				ToH = { name = "Tower of Hell" },
				ToE = { name = "Tower of Errors" },
				TR1 = { name = "Tower Rush One" },
			},
			rushes = { TR1 = { towers = { "ToH", "ToE" } } },
		},
	}, {
		Players = playersService,
		UserService = {
			GetUserInfosByUserIdsAsync = function(_, userIds: { number })
				nameCalls += 1
				const infos = {}
				for _, userId in userIds do
					table.insert(infos, { Id = userId, Username = `user{userId}` })
				end
				return infos
			end,
		},
	}, {
		task = task,
		os = {
			clock = function()
				return clock
			end,
		},
	})
end

const Leaderboards = loadService(true)
Leaderboards.start()
assert(handler ~= nil, "the board request is answered")
const function ask(who, request)
	return (handler :: Support.Loaded)(who, request)
end

const kiel = player(1, "kiel")
profiles[kiel] = { towerStats = {}, towerRushStats = {}, boardTimes = {} }

const refused: { [string]: unknown } = {
	["no table"] = "ToH",
	["an unknown kind"] = { kind = "Obby", name = "ToH", allJumps = false },
	["an unknown tower"] = { kind = "Tower", name = "ToNope", allJumps = false },
	["a rush asked for as a tower"] = { kind = "Tower", name = "TR1", allJumps = false },
	["a tower asked for as a rush"] = { kind = "Rush", name = "ToH", allJumps = false },
	["a number for a name"] = { kind = "Tower", name = 0 / 0, allJumps = false },
	["no mode"] = { kind = "Tower", name = "ToH" },
	["an overlong name"] = { kind = "Tower", name = string.rep("x", 65), allJumps = false },
}
for label, request in refused do
	assert(ask(kiel, request) == nil, `{label} is refused`)
end
assert(calls.reads == 0, "and nothing was read for any of them")

Leaderboards.recordBest(kiel, "Tower", "ToH", false, 41.2)
task.wait()
assert(stores.LB_Time_ToH["1"] == 4120, "a new best is written to its board")
assert(profiles[kiel].boardTimes.LB_Time_ToH == 41.2, "and recorded in the save once it lands")
Leaderboards.recordBest(kiel, "Tower", "ToH", false, 0 / 0)
Leaderboards.recordBest(kiel, "Tower", "ToH", false, 0)
task.wait()
assert(calls.sets == 1, "a time that is not a real best is never written")

local board = assert(ask(kiel, { kind = "Tower", name = "ToH", allJumps = false }), "a board")
assert(#board.entries == 1 and board.entries[1].name == "kiel", "the board names its players")
assert(calls.reads == 1, "one read")
ask(kiel, { kind = "Tower", name = "ToH", allJumps = false })
assert(calls.reads == 1, "a second ask within the minute is answered from memory")

const rival = player(2, "rival")
profiles[rival] = { towerStats = {}, towerRushStats = {}, boardTimes = {} }
Leaderboards.recordBest(rival, "Tower", "ToH", false, 30)
board = ask(kiel, { kind = "Tower", name = "ToH", allJumps = false })
assert(board.entries[1].userId == 2, "a new best goes to the top of the held board at once")
assert(calls.reads == 1, "without reading the board again")

clock += 61
cooldownOpen = false
board = ask(kiel, { kind = "Tower", name = "ToH", allJumps = false })
assert(board ~= nil and calls.reads == 1, "an over-eager player gets the held board, unread")
assert(
	ask(kiel, { kind = "Tower", name = "ToE", allJumps = false }) == nil,
	"and nothing for a board nobody has read yet"
)
cooldownOpen = true
board = ask(kiel, { kind = "Tower", name = "ToH", allJumps = false })
assert(calls.reads == 2, "an expired board is read again")

const strangers = player(3, "unused")
TimesStore.write("LB_Time_ToE", 77, 50, function() end)
TimesStore.write("LB_Time_ToE", 78, 51, function() end)
task.wait()
const callsBefore = nameCalls
board = ask(strangers, { kind = "Tower", name = "ToE", allJumps = false })
assert(nameCalls == callsBefore + 1, "players outside the server cost one lookup between them")
assert(board.entries[1].name == "user77", "and come back by name")

const veteran = player(9, "veteran")
profiles[veteran] = {
	towerStats = {
		ToH = { bestWinTime = 100, bestAjWinTime = 150 },
		ToE = { bestWinTime = 0, bestAjWinTime = 0 },
		ToGone = { bestWinTime = 5, bestAjWinTime = 0 },
	},
	towerRushStats = { TR1 = { bestWinTime = 400, bestAjWinTime = 0 } },
	boardTimes = { LB_Time_ToH = 100 },
}
local setsBefore = calls.sets
Leaderboards.syncPlayer(veteran)
task.wait()
assert(calls.sets == setsBefore + 2, "only the bests not yet on a board are written")
assert(stores.LB_TimeAJ_ToH["9"] == 15000, "the All Jumps best")
assert(stores.LB_RushTime_TR1["9"] == 40000, "and the rush")
assert(stores.LB_Time_ToGone == nil, "a tower Config no longer names is left alone")
setsBefore = calls.sets
Leaderboards.syncPlayer(veteran)
task.wait()
assert(calls.sets == setsBefore, "and joining again writes nothing")

const noAllJumps = loadService(false)
noAllJumps.start()
assert(
	ask(kiel, { kind = "Tower", name = "ToH", allJumps = true }) == nil,
	"an All Jumps board is refused when the mode is off"
)
const newcomer = player(10, "newcomer")
profiles[newcomer] = {
	towerStats = { ToH = { bestWinTime = 90, bestAjWinTime = 120 } },
	towerRushStats = {},
	boardTimes = {},
}
noAllJumps.syncPlayer(newcomer)
task.wait()
assert(stores.LB_TimeAJ_ToH["10"] == nil, "nor is an All Jumps best put on one")
assert(stores.LB_Time_ToH["10"] == 9000, "while the Normal best still is")

const removesBefore = calls.removes
assert(Leaderboards.eraseAsync(9), "an erasure clears every board")
assert(calls.removes == removesBefore + 6, "it walks every board, both modes")
assert(stores.LB_RushTime_TR1["9"] == nil, "and the player is gone from each")

do
	const service = loadService(true)
	service.start()
	const read = TimesStore.readAsync
	TimesStore.readAsync = function(name: string)
		const snapshot = read(name)
		coroutine.yield()
		return snapshot
	end
	local result: Support.Loaded = nil
	const fetch = coroutine.create(function()
		result = ask(kiel, { kind = "Tower", name = "ToH", allJumps = false })
	end)
	assert(coroutine.resume(fetch))
	assert(service.eraseAsync(1))
	assert(coroutine.resume(fetch))
	assert(result == nil, "a pre-erasure snapshot is never cached after deletion")
	TimesStore.readAsync = read
	result = ask(kiel, { kind = "Tower", name = "ToH", allJumps = false })
	for _, entry in result.entries do
		assert(entry.userId ~= 1, "the next read cannot resurrect the erased row")
	end
end

do
	const service = loadService(true)
	service.start()
	const request = { kind = "Tower", name = "ToH", allJumps = false }
	const write = TimesStore.write
	local complete: Support.Loaded
	TimesStore.write = function(_board: string, _user: number, _time: number, done: (boolean) -> ())
		complete = done
	end
	service.recordBest(kiel, "Tower", "ToH", false, 12)
	ask(kiel, request)
	complete(true)
	assert(
		ask(kiel, request).entries[1].time == 12,
		"a read during a pending write cannot hide a committed best"
	)
	service.recordBest(kiel, "Tower", "ToH", false, 8)
	complete(false)
	assert(
		ask(kiel, request).entries[1].time == 12,
		"a failed write leaves the last committed best on the board"
	)
	TimesStore.write = write
end

return nil
