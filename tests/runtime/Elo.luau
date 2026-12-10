const Support = require("./Support")

const Elo = Support.load("src/Shared/Accounts/Elo.luau", {}, {})
const shipped = Support.load("src/Config/Elo.luau", { ["@Shared/ConfigTypes"] = {} }, {})
const config = table.clone(shipped)
config.enabled = true
config.points = table.clone(shipped.points)
config.points.falloff = 1
const project = { allJumpsEnabled = true }
const DIFFICULTIES = 14

Elo.validate(config, DIFFICULTIES)

type Catalog = { [string]: { difficulty: number } }

type Profile = {
	eloTowers: { string },
	eloAjTowers: { string },
	eloModifierRuns: { [string]: string }?,
	elo: number?,
}

const function weigh(clears: { string }, weight: number?): { [string]: number }
	const map: { [string]: number } = {}
	for _, id in clears do
		map[id] = weight or 1
	end
	return map
end

const function calculate(clears: { string }, catalog: Catalog, weight: number?)
	return Elo.calculate(weigh(clears, weight), catalog, DIFFICULTIES, config.points)
end

const catalog: Catalog = {}
const ids: { string } = {}
for index = 1, 8 do
	const id = `Tower{index}`
	catalog[id] = { difficulty = 8 }
	table.insert(ids, id)
end
catalog.Harder = { difficulty = 9 }
catalog.Easy = { difficulty = 1 }

const function score(clears: { string }): number
	return calculate(clears, catalog).score
end

assert(Elo.pointsFor(1, config.points) == 10, "a difficulty 1 tower must be worth scale")
assert(
	math.abs(Elo.pointsFor(2, config.points) - 18) < 1e-9,
	"each tier must multiply by difficultyGrowth"
)

assert(score({}) == 0, "an empty profile has no Elo")
assert(
	score({ "Tower1" }) == math.round(Elo.pointsFor(8, config.points)),
	"one clear is its own points"
)
assert(score({ "Tower1", "Tower1" }) == score({ "Tower1" }), "a duplicate cannot farm Elo")
assert(
	score({ "Tower1", "Tower2" }) > score({ "Tower1" }),
	"every distinct clear counts, not just the best"
)

for gap = 1, 6 do
	const ratio = Elo.pointsFor(1 + gap, config.points) / Elo.pointsFor(1, config.points)
	assert(
		math.abs(ratio - config.points.difficultyGrowth ^ gap) < 1e-9,
		`a tower {gap} tiers harder must be worth growth^{gap} of the easier one`
	)
end

catalog.Catastrophic = { difficulty = 11 }
const hundredEasyTowers: { string } = {}
for index = 1, 100 do
	const id = `Easy{index}`
	catalog[id] = { difficulty = 1 }
	table.insert(hundredEasyTowers, id)
end
assert(
	score({ "Catastrophic" }) > score(hundredEasyTowers),
	"one difficulty 11 tower must outweigh 100 difficulty 1 towers, or grinding beats skill"
)

math.randomseed(20260910)
const pool = table.clone(ids)
table.insert(pool, "Harder")
table.insert(pool, "Easy")
for _ = 1, 200 do
	const clears: { string } = {}
	local previous = 0
	for _ = 1, math.random(1, #pool) do
		table.insert(clears, pool[math.random(1, #pool)])
		const current = score(clears)
		assert(current >= previous, "adding a clear lowered an Elo")
		previous = current
	end
end

for difficulty = 1, DIFFICULTIES - 1 do
	assert(
		Elo.pointsFor(difficulty + 1, config.points) >= Elo.pointsFor(difficulty, config.points),
		"a harder tower was worth less than an easier one"
	)
end

const broken = calculate({ "Missing", "Bad", "Tower1" }, {
	Bad = { difficulty = DIFFICULTIES + 2 },
	Tower1 = { difficulty = 8 },
})
assert(#broken.excluded == 2, "unknown and out-of-range towers must be excluded")
assert(
	broken.excluded[1] == "Bad" and broken.excluded[2] == "Missing",
	"excluded ids must be sorted"
)
assert(broken.score == score({ "Tower1" }), "an excluded tower must not change the score")

assert(calculate({ "Tower1" }, catalog, 0).score == 0, "a zero weight is worth nothing")
assert(
	calculate({ "Tower1" }, catalog, 0.5).score == math.round(Elo.pointsFor(8, config.points) * 0.5),
	"a weight applies before rounding"
)

const mixed = Elo.calculate({ Tower1 = 1, Harder = 0.25 }, catalog, DIFFICULTIES, config.points)
assert(
	mixed.score
		== math.round(Elo.pointsFor(8, config.points) + Elo.pointsFor(9, config.points) * 0.25),
	"each tower is worth its own weight, and the total rounds once"
)

const function refuses(mutate: (config: Support.Loaded) -> (), why: string)
	const invalid = table.clone(config)
	invalid.points = table.clone(config.points)
	mutate(invalid)
	assert(not (pcall(Elo.validate, invalid, DIFFICULTIES)), why)
end
refuses(function(c)
	c.points.difficultyGrowth = 0.9
end, "growth below 1 makes a harder tower worth less and must be refused")
refuses(function(c)
	c.points.scale = 0
end, "a scale of zero must be refused")
refuses(function(c)
	c.points.difficultyGrowth = 1000
end, "points past the exact integer range must be refused")
refuses(function(c)
	c.points.falloff = 1.1
end, "a falloff above 1 would let a new clear lower an Elo, and must be refused")
refuses(function(c)
	c.points.falloff = 0 / 0
end, "a NaN falloff must be refused")

assert(type(config.leaderstat.enabled) == "boolean", "the leaderstat needs an enabled switch")
assert(
	type(config.leaderstat.name) == "string" and config.leaderstat.name ~= "",
	"the leaderstat needs a name to show on the player list"
)

const EloProfile = Support.load("src/Shared/Accounts/EloProfile.luau", {
	["@Shared/Modifiers/ModifierRules"] = Support.modifierRules(),
	["@Config/Project"] = project,
	["@Shared/Accounts/Elo"] = Elo,
	["@Config/Elo"] = config,
	["@Config/Towers"] = {
		towers = catalog,
		difficulties = Support.blankDifficulties(DIFFICULTIES),
	},
	["@Shared/Towers/Difficulty"] = Support.ratings(1, DIFFICULTIES),
}, {})

local state: Profile = { eloTowers = { "Tower1" }, eloAjTowers = { "Harder" } }
EloProfile.initialize(state)
assert(
	state.elo
		== math.round(
			Elo.pointsFor(8, config.points)
				+ Elo.pointsFor(9, config.points) * config.allJumps.multiplier
		),
	"one Elo is the normal clears plus the All-jumps ones at their own weight"
)

const normalOnly: Profile = { eloTowers = { "Tower1" }, eloAjTowers = {} }
EloProfile.initialize(normalOnly)
const both: Profile = { eloTowers = { "Tower1" }, eloAjTowers = { "Tower1" } }
EloProfile.initialize(both)
assert(
	both.elo == normalOnly.elo,
	"a tower beaten in both modes must count once, at the better weight"
)
assert(normalOnly.elo == score({ "Tower1" }), "a normal clear is worth its full points")

const allJumpsOnly: Profile = { eloTowers = {}, eloAjTowers = { "Tower1" } }
EloProfile.initialize(allJumpsOnly)
assert(
	allJumpsOnly.elo == math.round(Elo.pointsFor(8, config.points) * config.allJumps.multiplier),
	"and one beaten only in All Jumps is worth exactly its mode's share"
)
assert(
	config.allJumps.multiplier < config.normal.multiplier,
	"the kit ships All Jumps worth less than a normal clear; a fangame may differ"
)

const stale: Profile = { eloTowers = { "Tower1" }, eloAjTowers = {}, elo = 999999 }
EloProfile.initialize(stale)
assert(stale.elo == score({ "Tower1" }), "a stale saved Elo must be recomputed")

const function profileWith(
	eloConfig: Support.Loaded?,
	projectConfig: Support.Fakes?
): Support.Loaded
	return Support.load("src/Shared/Accounts/EloProfile.luau", {
		["@Shared/Modifiers/ModifierRules"] = Support.modifierRules(),
		["@Config/Project"] = projectConfig or project,
		["@Shared/Accounts/Elo"] = Elo,
		["@Config/Elo"] = eloConfig or config,
		["@Config/Towers"] = {
			towers = catalog,
			difficulties = Support.blankDifficulties(DIFFICULTIES),
		},
		["@Shared/Towers/Difficulty"] = Support.ratings(1, DIFFICULTIES),
	}, {})
end

const offConfig = table.clone(config)
offConfig.allJumps = table.clone(config.allJumps)
offConfig.allJumps.enabled = false
const allJumpsOff: { [string]: Support.Loaded } = {
	["enabled = false"] = profileWith(offConfig, nil),
	["allJumpsEnabled = false"] = profileWith(nil, { allJumpsEnabled = false }),
}
for label, profile in allJumpsOff do
	const off: Profile = { eloTowers = { "Tower1" }, eloAjTowers = { "Harder" } }
	profile.initialize(off)
	assert(off.elo == score({ "Tower1" }), `All-jumps clears were rated with {label}`)
	assert(
		not profile.canCredit("AllJumps", false),
		`an All-jumps clear was creditable with {label}`
	)
end

const wholeOff = table.clone(config)
wholeOff.enabled = false
const disabled = profileWith(wholeOff, nil)
const kept: Profile = { eloTowers = { "Tower1" }, eloAjTowers = { "Harder" } }
disabled.initialize(kept)
assert(not disabled.isEnabled(), "Elo read as on with enabled = false")
assert(kept.elo == 0, "Elo was worked out while Elo is off")
assert(
	not disabled.canCredit("Normal", false) and not disabled.canCredit("AllJumps", false),
	"a clear was creditable while Elo is off"
)
assert(#kept.eloTowers == 1, "turning Elo off must keep the clears it would count")

local ready, failTransaction = true, false
const tree: Support.Fakes = {}
const function fields(): Support.Fakes
	return (state :: unknown) :: Support.Fakes
end
const function runs(): { [string]: string }
	return assert(state.eloModifierRuns, "the profile keeps its modifier runs")
end
const awarded: Profile = {
	eloTowers = {},
	eloAjTowers = {},
	eloModifierRuns = {},
	elo = 0,
}
state = awarded
for _, field in { "elo", "eloTowers", "eloAjTowers" } do
	tree[field] = {
		Get = function(): unknown
			return fields()[field]
		end,
		Set = function(value: unknown)
			fields()[field] = value
		end,
		Add = function(value: string): boolean
			const list = fields()[field] :: { string }
			if table.find(list, value) ~= nil then
				return false
			end
			table.insert(list, value)
			return true
		end,
	}
end
tree.eloModifierRuns = {
	Get = runs,
	Child = function(key: string)
		return {
			Get = function(): string?
				return runs()[key]
			end,
			Set = function(value: string)
				runs()[key] = value
			end,
		}
	end,
}

const EloAwards = Support.load("src/Server/Accounts/EloAwards.luau", {
	["@Shared/Accounts/AccountData"] = {
		Server = {
			GetState = function()
				return if ready then "Ready" else "Loading"
			end,
			Get = function()
				return tree
			end,
			Transaction = function(_player: unknown, callback: () -> ()): (boolean, string?)
				const snapshot: Profile = table.clone(state)
				snapshot.eloTowers = table.clone(state.eloTowers)
				snapshot.eloAjTowers = table.clone(state.eloAjTowers)
				snapshot.eloModifierRuns = table.clone(runs())
				callback()
				if failTransaction then
					state = snapshot
					return false, "simulated rollback"
				end
				return true, nil
			end,
		},
	},
	["@Shared/Accounts/Elo"] = Elo,
	["@Shared/Accounts/EloProfile"] = EloProfile,
	["@Shared/Modifiers/ModifierRules"] = Support.modifierRules(),
	["@Shared/Towers/TowerTypes"] = {},
	["@Config/Elo"] = config,
}, {})

const session = {
	player = { Name = "Tester" },
	mode = "Normal",
	boostItemUsed = false,
	debugItemUsed = false,
	currentTowerRush = "",
	modifiers = {},
}

assert(EloAwards.recordCompletion(session, "Tower1"), "a clean clear must count")
assert(state.elo == score({ "Tower1" }), "the award path and the rebuild must agree")
assert(not EloAwards.recordCompletion(session, "Tower1"), "the same tower must not count twice")

for _, flag in { "boostItemUsed", "debugItemUsed" } do
	session[flag] = true
	assert(not EloAwards.recordCompletion(session, "Tower2"), `a run with {flag} was rated`)
	session[flag] = false
end

session.mode = "Practice"
assert(not EloAwards.recordCompletion(session, "Tower2"), "practice must not count")
session.mode = "Normal"
assert(
	EloAwards.recordCompletion(session, "Tower2"),
	"a clean clear after an assisted one must count"
)

ready = false
assert(not EloAwards.recordCompletion(session, "Tower3"), "a loading profile must not be credited")
ready = true

failTransaction = true
const before = state.elo
assert(
	not EloAwards.recordCompletion(session, "Tower3"),
	"a failed transaction must not report success"
)
assert(state.elo == before, "a failed transaction must leave the Elo alone")
failTransaction = false

session.mode = "AllJumps"
assert(EloAwards.recordCompletion(session, "Harder"), "an All-jumps clear must count")
assert(
	state.elo
		== math.round(
			Elo.pointsFor(8, config.points) * 2
				+ Elo.pointsFor(9, config.points) * config.allJumps.multiplier
		),
	"and lands in the one Elo at its own weight, beside the normal clears"
)

session.mode = "Normal"
const plainElo = function()
	return EloProfile.calculate(state.eloTowers, state.eloAjTowers).score
end

session.modifiers = { "CosmicClone", "NoStopping" }
assert(EloAwards.recordCompletion(session, "Tower3"), "a clear with harder modifiers must count")
assert(table.find(state.eloTowers, "Tower3") ~= nil, "and counts as a plain clear too")
assert(
	runs()["Normal:Tower3"] == "NoStopping,CosmicClone",
	"the set is kept in Config order, so two players picking alike keep alike"
)
const harder = state.elo
assert(harder > plainElo(), "a harder set must make the tower worth more than a plain clear")
assert(
	harder
		== math.round(
			Elo.pointsFor(8, config.points) * (2 + 1.4)
				+ Elo.pointsFor(9, config.points) * config.allJumps.multiplier
		),
	"worth the set's weight: 1 and each modifier's Elo added"
)

session.modifiers = { "SpinnyCamera" }
assert(
	not EloAwards.recordCompletion(session, "Tower3"),
	"a lighter set than the one kept must not count again"
)
assert(runs()["Normal:Tower3"] == "NoStopping,CosmicClone", "and must not replace it")
assert(state.elo == harder, "nor change the Elo")

session.modifiers = { "LowGravity" }
assert(
	EloAwards.recordCompletion(session, "Tower1"),
	"an easier clear of a tower already beaten is still kept"
)
assert(state.elo == harder, "but must never lower what the plain clear was worth")
assert(EloAwards.recordCompletion(session, "Tower4"), "an easier clear of a new tower must count")
assert(table.find(state.eloTowers, "Tower4") == nil, "but not as a full clear")
assert(
	state.elo == math.round(harder + Elo.pointsFor(8, config.points) * 0.7),
	"it is worth the easier set's share"
)
assert(
	math.abs(EloProfile.towerWorth("Tower4", "Normal", 0.7) - Elo.pointsFor(8, config.points) * 0.7)
		< 1e-9,
	"what the menu says a tower is worth is what the award counted it for"
)
assert(
	EloProfile.towerWorth("Harder", "AllJumps", 1)
		== Elo.pointsFor(9, config.points) * config.allJumps.multiplier,
	"at its mode's multiplier"
)
assert(
	EloProfile.towerWorth("Unrated", "Normal", 2) == 0,
	"a tower Config does not rate is worth nothing"
)
session.modifiers = {}
assert(EloAwards.recordCompletion(session, "Tower4"), "a plain clear after it must count")
assert(
	state.elo == math.round(harder + Elo.pointsFor(8, config.points)),
	"and raise the tower to its full worth"
)

Elo.validate(shipped, DIFFICULTIES)
const falloff = shipped.points.falloff :: number
assert(falloff > 0 and falloff < 1, "the shipped Elo weighs towers hardest first")
const function weighted(clears: { string }): number
	return Elo.calculate(weigh(clears), catalog, DIFFICULTIES, shipped.points).score
end
const function worth(difficulty: number): number
	return Elo.pointsFor(difficulty, shipped.points)
end

assert(weighted({ "Harder" }) == math.round(worth(9)), "the hardest tower counts in full")
assert(
	weighted({ "Tower1", "Harder" }) == math.round(worth(9) + worth(8) * falloff),
	"the next hardest counts for falloff of it, whichever was beaten first"
)
assert(
	weighted({ "Harder", "Tower1", "Tower2" })
		== math.round(worth(9) + worth(8) * falloff + worth(8) * falloff ^ 2),
	"each tower after counts for falloff of the one before"
)
assert(
	weighted(hundredEasyTowers) < worth(1) / (1 - falloff),
	"no number of towers passes the ceiling of the hardest one"
)

const tiers = math.ceil(math.log(1 / (1 - falloff)) / math.log(shipped.points.difficultyGrowth))
const pile: { string } = {}
for index = 1, 300 do
	const id = `Pile{index}`
	catalog[id] = { difficulty = 11 - tiers }
	table.insert(pile, id)
end
assert(
	weighted({ "Catastrophic" }) > weighted(pile),
	`one Catastrophic must outrank 300 towers {tiers} tiers easier`
)

math.randomseed(20260927)
for _ = 1, 200 do
	const clears: { string } = {}
	local previous = 0
	for _ = 1, math.random(1, #pool) do
		table.insert(clears, pool[math.random(1, #pool)])
		const current = weighted(clears)
		assert(current >= previous, "a clear lowered a weighted Elo")
		previous = current
	end
end

const reference: Profile = { eloTowers = { "Tower1", "Easy" }, eloAjTowers = { "Harder" } }
profileWith(nil, nil).initialize(reference)
for _, first in { 0, -2 } do
	const lowered: Catalog = {}
	for id, tower in catalog do
		lowered[id] = { difficulty = tower.difficulty - (1 - first) }
	end
	const profile = Support.load("src/Shared/Accounts/EloProfile.luau", {
		["@Shared/Modifiers/ModifierRules"] = Support.modifierRules(),
		["@Config/Project"] = project,
		["@Shared/Accounts/Elo"] = Elo,
		["@Config/Elo"] = config,
		["@Config/Towers"] = {
			towers = lowered,
			difficulties = Support.blankDifficulties(DIFFICULTIES),
		},
		["@Shared/Towers/Difficulty"] = Support.ratings(first, DIFFICULTIES),
	}, {})
	const moved: Profile = { eloTowers = { "Tower1", "Easy" }, eloAjTowers = { "Harder" } }
	profile.initialize(moved)
	assert(moved.elo == reference.elo, `firstRating ${first} must not change an Elo`)
end

print("PASS Elo: curve, depth over breadth, one number from two modes, and awards")

return nil
