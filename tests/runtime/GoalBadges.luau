const Support = require("./Support")

const configTypes = {}
const TowersConfig = Support.load(
	"src/Config/Towers.luau",
	{ ["@Shared/ConfigTypes"] = configTypes },
	{}
)

const INSANE, EXTREME, EASY = 8, 9, 1

const function towerAt(rating: number): string
	local found: string? = nil
	for acronym, tower in TowersConfig.towers do
		if TowersConfig.rushes[acronym] == nil and math.floor(tower.difficulty) == rating then
			if found == nil or acronym < found then
				found = acronym
			end
		end
	end
	return assert(found, `the shipped Config has no tower rated {rating}`)
end

const easy, extreme = towerAt(EASY), towerAt(EXTREME)
const others: { string } = {}
for acronym, tower in TowersConfig.towers do
	const rating = math.floor(tower.difficulty)
	if TowersConfig.rushes[acronym] == nil and rating < INSANE and acronym ~= easy then
		table.insert(others, acronym)
	end
end
table.sort(others)
assert(#others >= 3, "the shipped Config has towers below Insane")

-- Ring 1 gets an event tower, which "every tower in Ring 1" must leave out.
const eventTower = others[3]
TowersConfig.towers[eventTower].extended = true
const ring1: { string } = {}
for acronym, tower in TowersConfig.towers do
	if tower.area == "Ring1" and TowersConfig.rushes[acronym] == nil and acronym ~= eventTower then
		table.insert(ring1, acronym)
	end
end
assert(#ring1 >= 2, "the shipped Config has towers in Ring1")

TowersConfig.goalBadges = {
	{ id = 11, towerCompletions = 3 },
	{ id = 22, difficulties = { Insane = 1 } },
	{ id = 33, requiredTowers = { easy, others[1] } },
	{ id = 44, elo = 1000 },
	{ id = 55, towerCompletions = 2, elo = 500 },
	{ id = 0, towerCompletions = 1 },
	{ id = 66, difficulties = { Misspelt = 1 } },
	{ id = 77 },
	{ id = 81, completedAreas = { "Ring1" } },
	{ id = 82, completedAreas = { "Nowhere" } },
	{ id = 91, towerCompletions = 2, allJumps = true },
	{ id = 101, sessionMinutes = 180 },
}

const WorldsConfig = {
	hubPlaceId = 1,
	personalServers = { codeLength = 16, ownerLeaveGracePeriod = 600 },
	worlds = {
		{
			id = "World1",
			name = "World 1",
			areas = { { id = "Ring1", name = "Ring 1", placeId = 1 } },
		},
	},
}

const Areas = Support.load("src/Shared/Teleport/Areas.luau", {
	["@Shared/ConfigTypes"] = configTypes,
	["@Config/Worlds"] = WorldsConfig,
}, {})
const Requirements = Support.load("src/Shared/Teleport/TeleportRequirements.luau", {
	["@Shared/Accounts/EloProfile"] = Support.eloProfile,
	["@Shared/Towers/Difficulty"] = Support.difficulty(TowersConfig),
	["@Shared/Accounts/AccountTypes"] = {},
	["@Shared/Formatting"] = Support.formatting,
	["@Config/Messages"] = Support.messages,
	["@Config/Project"] = { towerWord = "Tower", towerWordPlural = "Towers" },
	["@Shared/Teleport/Areas"] = Areas,
	["@Shared/ConfigTypes"] = configTypes,
	["@Config/Towers"] = TowersConfig,
	["@Config/Worlds"] = WorldsConfig,
}, {})

local now = 0
local waiting: { thread } = {}
const present: { Support.Loaded } = {}
const saves: { [Support.Loaded]: Support.Loaded } = {}
const awarded: { { player: Support.Loaded, id: number } } = {}
const events = {
	playerDataReady = Support.signal(),
	towerWon = Support.signal(),
	rushWon = Support.signal(),
}
const playersService = {
	PlayerAdded = Support.signal(),
	PlayerRemoving = Support.signal(),
	GetPlayers = function()
		return present
	end,
}

const GoalBadges = Support.load("src/Server/Towers/GoalBadges.luau", {
	["@Shared/Accounts/EloProfile"] = Support.eloProfile,
	["@Shared/Accounts/AccountData"] = {
		read = function(player)
			return saves[player]
		end,
	},
	["@Shared/Accounts/AccountTypes"] = {},
	["@Shared/Teleport/Areas"] = Areas,
	["@Server/Towers/Badges"] = {
		award = function(player: unknown, id: number)
			table.insert(awarded, { player = player, id = id })
		end,
	},
	["@Shared/ConfigTypes"] = configTypes,
	["@Server/Events"] = events,
	["@Shared/Teleport/TeleportRequirements"] = Requirements,
	["@Config/Towers"] = TowersConfig,
}, { Players = playersService }, {
	os = {
		clock = function()
			return now
		end,
	},
	task = {
		spawn = function(callback, ...)
			const thread = coroutine.create(callback)
			assert(coroutine.resume(thread, ...))
		end,
		wait = function()
			table.insert(waiting, coroutine.running())
			coroutine.yield()
		end,
	},
})
GoalBadges.start()

const function tick(): ()
	const resuming = waiting
	waiting = {}
	for _, thread in resuming do
		assert(coroutine.resume(thread))
	end
end

const function given(player: Support.Loaded): { [number]: number }
	const counts: { [number]: number } = {}
	for _, entry in awarded do
		if entry.player == player then
			counts[entry.id] = (counts[entry.id] or 0) + 1
		end
	end
	return counts
end

const function join(name: string, save: Support.Loaded)
	const player = { Name = name, UserId = #name, GetAttribute = function() end }
	saves[player] = save
	table.insert(present, player)
	playersService.PlayerAdded:Fire(player)
	events.playerDataReady:Fire(player)
	return player
end

-- A new player has nothing, and gets nothing.
const alex = join("Alex", { completedTowers = {}, completedAjTowers = {}, elo = 0 })
assert(next(given(alex)) == nil, "a new player earns no goal badges")

-- Three towers: the count and the named pair, but not the goal that wants Elo too.
saves[alex].completedTowers = { easy, others[1], others[2] }
saves[alex].elo = 100
events.towerWon:Fire(alex, { tower = others[2] })
local alexHas = given(alex)
assert(alexHas[11] == 1, "three towers give the three-tower badge")
assert(alexHas[33] == 1, "beating both named towers gives that badge")
assert(alexHas[55] == nil, "a goal with two rules waits for both")
assert(alexHas[22] == nil, "no tower at Insane or harder")
assert(alexHas[91] == nil, "Normal wins do not count for an All Jumps goal")

-- Another win asks for nothing twice.
events.towerWon:Fire(alex, { tower = easy })
assert(given(alex)[11] == 1, "a badge already given this session is not asked for again")

-- Elo arrives with a later win, and a rush counts as a win to check on.
saves[alex].elo = 1200
events.rushWon:Fire(alex, { rush = "ETR" })
alexHas = given(alex)
assert(alexHas[44] == 1 and alexHas[55] == 1, "reaching the Elo gives both Elo goals")

-- All Jumps wins count for the All Jumps goal, and only there.
saves[alex].completedAjTowers = { easy, others[1] }
events.towerWon:Fire(alex, { tower = others[1], mode = "AllJumps" })
assert(given(alex)[91] == 1, "two All Jumps wins give the All Jumps goal")

-- Every tower in an Area, leaving the event tower out.
saves[alex].completedTowers = table.clone(ring1)
events.towerWon:Fire(alex, { tower = ring1[1] })
assert(given(alex)[81] == 1, "beating every Ring 1 tower but the event one gives the Area badge")
assert(given(alex)[82] == nil, "an Area that does not exist gives nothing")

-- Someone who qualified before the badge existed gets it as they join.
const blair = join("Blair", { completedTowers = { extreme }, completedAjTowers = {}, elo = 0 })
assert(given(blair)[22] == 1, "an Extreme tower counts for Insane or harder, on joining")
assert(given(blair)[81] == nil, "one tower is not the whole Area")

-- A badge with no ID, a misspelt difficulty or no goal at all is never given.
for _, someone in { alex, blair } do
	const has = given(someone)
	assert(has[0] == nil and has[66] == nil and has[77] == nil, "broken goals give nothing")
end

-- Three hours in one server, checked while they play.
now = 179 * 60
tick()
assert(given(alex)[101] == nil, "179 minutes is not three hours")
now = 181 * 60
tick()
assert(given(alex)[101] == 1 and given(blair)[101] == 1, "three hours in one sitting gives it")

-- Leaving starts the sitting again, and forgets the session's checks.
playersService.PlayerRemoving:Fire(blair)
table.remove(present, table.find(present, blair))
const returning = join("Blair", saves[blair])
assert(given(returning)[22] == 1, "a new session checks again")
now += 60
tick()
assert(given(returning)[101] == nil, "a new sitting starts from zero")

-- Area unlocks are unchanged by the rules being shared.
const world = Requirements.getWorlds()[1]
const area = world.areas[1]
assert(#Requirements.getProgress(alex, saves[alex], world, area) == 0, "an open Area has no rules")

print("PASS goal badges: counts, difficulties, towers, Areas, All Jumps, Elo, one sitting")

return nil
