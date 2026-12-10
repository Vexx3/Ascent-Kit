const Support = require("./Support")

const saves: { [number]: Support.Loaded } = {}
local reads = 0
local budget = 100
local pauseRead = false
local handler: ((Player, number) -> Support.Loaded)? = nil

const AccountLifecycle = Support.load("src/Server/Accounts/AccountLifecycle.luau", {
	["@Shared/Accounts/AccountData"] = {
		Server = {
			GetOffline = function(userId: number)
				reads += 1
				if pauseRead then
					coroutine.yield()
				end
				return saves[userId]
			end,
		},
	},
	["@Shared/Accounts/AccountTypes"] = {},
	["@ServerNetwork/BlinkServer"] = {
		GetCompletionData = {
			On = function(listener)
				handler = listener
			end,
		},
	},
	["@Server/Cooldown"] = Support.cooldown,
	["@Shared/ClientInput"] = Support.clientInput,
	["@Server/Events"] = { playerDataReady = { Fire = function() end } },
	["@Server/Leaderboards/LeaderboardsService"] = { syncPlayer = function() end },
	["@Config/Messages"] = Support.messages,
	["@Server/Cosmetics/CosmeticsService"] = {},
	["@Config/Elo"] = {},
	["@Shared/Accounts/Migrations"] = Support.load("src/Shared/Accounts/Migrations.luau", {
		["@Shared/Formatting"] = Support.formatting,
		["@Config/Towers"] = { towers = { ToH = { name = "Tower of Hell" } } },
		["@Config/Project"] = { timings = { maximumQuickResetDelay = 3 } },
		["@Config/Settings"] = { quickResetDelay = 1 },
	}, {}),
	["@Config/Project"] = {},
	["@Packages/scribe"] = {},
	["@Server/Shop/GamePasses"] = {},
	["@Packages/signal"] = {
		new = function()
			local waiter: thread? = nil
			return {
				Wait = function()
					waiter = coroutine.running()
					return coroutine.yield()
				end,
				Fire = function(_self: unknown, result: unknown)
					if waiter ~= nil then
						assert(coroutine.resume(waiter, result))
					end
				end,
				Destroy = function() end,
			}
		end,
	},
	["@Server/Shop/ShopService"] = {},
	["@Server/Shop/Tickets"] = {},
	["@Server/Towers/TowerTools"] = {},
	["@Packages/trove"] = {},
}, {
	Players = {
		PlayerAdded = { Connect = function() end },
		PlayerRemoving = { Connect = function() end },
		GetPlayers = function()
			return {}
		end,
		GetPlayerByUserId = function()
			return nil
		end,
	},
	DataStoreService = {
		GetRequestBudgetForRequestType = function()
			return budget
		end,
	},
}, { Enum = Support.engine.Enum })

AccountLifecycle.start()
assert(handler ~= nil, "the lookup handler is registered")

const asker = {} :: Player
const function lookup(userId: number)
	return (handler :: Support.Loaded)(asker, userId)
end

const function assertFitsSchema(reply: Support.Loaded, label: string): ()
	assert(type(reply) == "table", `{label}: a reply`)
	for _, field in { "completedTowers", "completedAjTowers", "completedTowerRushes" } do
		const list = reply[field]
		assert(type(list) == "table", `{label}: {field} is a list`)
		for _, item in list do
			assert(type(item) == "string", `{label}: {field} holds strings`)
		end
	end
	for _, field in { "towerStats", "towerRushStats" } do
		const stats = reply[field]
		assert(type(stats) == "table", `{label}: {field} is a map`)
		for key, stat in stats do
			assert(type(key) == "string", `{label}: {field} is keyed by acronym`)
			for _, number in
				{
					"attempts",
					"wins",
					"allJumpsWins",
					"totalTimeSpent",
					"bestWinTime",
					"bestAjWinTime",
				}
			do
				const value = stat[number]
				assert(
					type(value) == "number" and value == value,
					`{label}: {field}.{key}.{number} is a number`
				)
			end
		end
	end
	const elo = reply.elo
	assert(
		type(elo) == "number" and elo % 1 == 0 and elo >= 0 and elo <= 2 ^ 32 - 1,
		`{label}: elo fits a u32`
	)
end

saves[1] = {
	completedTowers = { "ToH" },
	completedAjTowers = {},
	towerStats = {
		ToH = {
			attempts = 4,
			wins = 1,
			allJumpsWins = 0,
			totalTimeSpent = 312.5,
			bestWinTime = 190.25,
			bestAjWinTime = 0,
		},
	},
	completedTowerRushes = {},
	towerRushStats = {},
	elo = 105,
}
const current = lookup(1)
assertFitsSchema(current, "current save")
assert(current.towerStats.ToH.bestWinTime == 190.25, "a best time comes through as seconds")
assert(current.elo == 105, "and the Elo as saved")

saves[2] = { completedTowers = { "ToE" } }
const older = lookup(2)
assertFitsSchema(older, "save from before Elo")
assert(older.completedTowers[1] == "ToE", "what the save does have survives")
assert(older.elo == 0, "and what it lacks reads as zero")

saves[3] = { Towers = 2, CompletedTowers = { ToH = "Insane", ToE = "Easy" } }
const oldKit = lookup(3)
assertFitsSchema(oldKit, "old-kit save")
assert(
	#oldKit.completedTowers == 2 and oldKit.completedTowers[1] == "ToE",
	"an old-kit save is brought forward before it is read"
)

saves[4] = {
	completedTowers = { "ToH", 7, false },
	towerStats = { ToH = { attempts = "three", bestWinTime = 0 / 0 }, [5] = {}, Broken = true },
	elo = -40,
}
const damaged = lookup(4)
assertFitsSchema(damaged, "damaged save")
assert(#damaged.completedTowers == 1, "entries that are not acronyms are dropped")
assert(damaged.towerStats.ToH.bestWinTime == 0, "NaN reads as zero")
assert(damaged.towerStats.Broken == nil, "a stat that is not a table is dropped")

assert(lookup(999) == nil, "nobody saved under that ID is no reply, not an empty chart")

const before = reads
for _, bad in { 0.5, -1, 0, 0 / 0, math.huge } do
	assert(lookup(bad) == nil, `{bad} is not a user id`)
end
assert(reads == before, "a malformed id reads nothing")

assert(lookup(1) ~= nil and reads == before, "the same chart opened again is read from memory")

saves[5] = { completedTowers = { "ToH" } }
budget = 5
assert(lookup(5) == nil, "a low budget is left for loading and saving players")
assert(reads == before, "and nothing is read to find that out")
budget = 100
assert(lookup(5) ~= nil and reads == before + 1, "and the lookup works once there is room")

const overlappingReads = reads
saves[6] = { completedTowers = { "ToH" } }
pauseRead = true
const owner = coroutine.create(function()
	assert(lookup(6).completedTowers[1] == "ToH", "the first viewer gets the chart")
end)
const follower = coroutine.create(function()
	assert(lookup(6).completedTowers[1] == "ToH", "the waiting viewer gets the same chart")
end)
assert(coroutine.resume(owner))
assert(coroutine.resume(follower))
assert(coroutine.resume(owner))
assert(
	coroutine.status(follower) == "dead" and reads == overlappingReads + 1,
	"two viewers share one offline read"
)

print("PASS completion lookups fit the schema whatever the save looks like")

return nil
