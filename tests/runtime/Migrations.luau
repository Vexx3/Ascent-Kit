const Support = require("./Support")

const DIFFICULTIES = 14
const catalog = {
	ToH = { name = "Tower of Hell", difficulty = 3 },
	CoLS = { name = "Citadel of Laser Storms", difficulty = 8 },
	ToNC = { name = "Tower of Near Certainty", difficulty = 5.5 },
	Gone = { name = "Tower That Left", difficulty = 2 },
}
const towersConfig = { towers = catalog }
const Migrations = Support.load("src/Shared/Accounts/Migrations.luau", {
	["@Shared/Formatting"] = Support.formatting,
	["@Config/Towers"] = towersConfig,
	["@Config/Project"] = { timings = { maximumQuickResetDelay = 3 } },
	["@Config/Settings"] = { quickResetDelay = 1 },
}, {})
const migrate = Migrations.steps[2]
assert(Migrations.steps[5] == nil, "the kit ships three migrations")

const eloConfig = Support.load("src/Config/Elo.luau", { ["@Shared/ConfigTypes"] = {} }, {})
eloConfig.enabled = true
const Elo = Support.load("src/Shared/Accounts/Elo.luau", {}, {})
const EloProfile = Support.load("src/Shared/Accounts/EloProfile.luau", {
	["@Shared/Modifiers/ModifierRules"] = Support.modifierRules(),
	["@Config/Project"] = { allJumpsEnabled = true },
	["@Shared/Accounts/Elo"] = Elo,
	["@Config/Elo"] = eloConfig,
	["@Shared/Towers/Difficulty"] = Support.ratings(1, DIFFICULTIES),
	["@Config/Towers"] = {
		towers = catalog,
		difficulties = Support.blankDifficulties(DIFFICULTIES),
	},
}, {})

const function finishLoad(data: { [string]: Support.Loaded }): ()
	data.eloTowers = data.eloTowers or {}
	data.eloAjTowers = data.eloAjTowers or {}
	EloProfile.initialize(data)
end

const function oldKitProfile(): { [string]: Support.Loaded }
	return {
		Towers = 37,
		CompletedTowers = {
			["Tower of Hell"] = { Rating = 3, Title = "Medium" },
			["Citadel of Laser Storms"] = { Rating = 8, Title = "Insane" },
			["Tower of Near Certainty"] = { Rating = 5, Title = "Challenging" },
		},
		Inventory = {},
		Settings = { QuickResetTime = 5, InvisiblePlayers = "Off", ResetonDeath = false },
	}
end

const profile = oldKitProfile()
migrate(profile)

assert(profile.towers == 37, "the tower score carries across")
assert(#profile.completedTowers == 3, "every completion carries across")
assert(
	profile.completedTowers[1] == "CoLS"
		and profile.completedTowers[2] == "ToH"
		and profile.completedTowers[3] == "ToNC",
	"completions arrive sorted, which is the shape a SetOf holds"
)

assert(profile.Towers == nil, "the old score key goes")
assert(profile.CompletedTowers == nil, "the old completion key goes")
assert(profile.Inventory == nil, "an inventory against a shop this kit lacks goes")
assert(profile.Settings == nil, "old settings go; they do not mean the same thing here")

assert(#profile.eloTowers == 3, "the credited set is seeded from the completions")
assert(profile.eloHistoryImported == true, "and the profile records that it was credited")
finishLoad(profile)
assert(profile.elo > 0, "a migrated player arrives with the Elo they earned")
assert(
	profile.elo == EloProfile.calculate({ "ToH", "CoLS", "ToNC" }, {}).score,
	"and it is worth exactly what those three towers are worth as normal clears"
)
assert(#profile.eloAjTowers == 0, "the old kit recorded no All Jumps clears to credit")

const byName = oldKitProfile()
migrate(byName)
assert(
	table.concat(byName.completedTowers, ",") == "CoLS,ToH,ToNC",
	"a full tower name imports as that tower's acronym"
)

const byAcronym = oldKitProfile()
byAcronym.CompletedTowers = {
	ToH = { Rating = 3, Title = "Medium" },
	CoLS = { Rating = 8, Title = "Insane" },
}
migrate(byAcronym)
assert(
	table.concat(byAcronym.completedTowers, ",") == "CoLS,ToH",
	"an acronym key is taken as an acronym"
)

const messy = oldKitProfile()
messy.CompletedTowers = { ["  tower OF hell  "] = { Rating = 3, Title = "Medium" } }
migrate(messy)
assert(messy.completedTowers[1] == "ToH", "a name is matched trimmed and case-insensitively")

const doubled = oldKitProfile()
doubled.CompletedTowers = {
	ToH = { Rating = 3, Title = "Medium" },
	["Tower of Hell"] = { Rating = 3, Title = "Medium" },
}
migrate(doubled)
assert(#doubled.completedTowers == 1, "a name and its acronym are one tower")

const stranger = oldKitProfile()
stranger.CompletedTowers = { ["Tower of Something Else"] = { Rating = 1, Title = "Easy" } }
migrate(stranger)
assert(
	stranger.completedTowers[1] == "Tower of Something Else",
	"an unknown key survives, because dropping it is the one thing nothing can undo"
)

const withMissing = oldKitProfile()
withMissing.CompletedTowers.Removed = "Nil"
migrate(withMissing)
finishLoad(withMissing)
assert(#withMissing.completedTowers == 4, "an unlisted tower is still a completion")
assert(withMissing.elo == profile.elo, "but it is worth nothing until it is listed")

const fresh: { [string]: Support.Loaded } = {}
migrate(fresh)
assert(fresh.towers == nil and fresh.completedTowers == nil, "a new profile is left alone")
assert(fresh.eloTowers == nil, "and is not credited an Elo it did not earn")
assert(fresh.eloHistoryImported == nil, "a profile that was never imported does not say it was")

const before = #profile.completedTowers
migrate(profile)
assert(#profile.completedTowers == before, "a second run changes nothing")
assert(profile.towers == 37, "and does not move the score")

const reimport: { [string]: Support.Loaded } = {
	Settings = {},
	CompletedTowers = { ToH = "Easy", Boosted = "Insane" },
	completedTowers = { "Boosted", "ToH" },
	eloTowers = { "ToH" },
	eloHistoryImported = true,
}
migrate(reimport)
assert(#reimport.eloTowers == 1, "an already-imported profile is not credited again")
assert(reimport.CompletedTowers ~= nil, "and is left entirely alone")

const damaged: { [string]: Support.Loaded } = {
	Towers = -5.7,
	CompletedTowers = { [1] = "NotAKey", ToH = "Easy", [""] = "Empty" },
	Settings = "not a table",
}
migrate(damaged)
assert(damaged.towers == 0, "a negative score clamps rather than saving a negative")
assert(#damaged.completedTowers == 1 and damaged.completedTowers[1] == "ToH", "junk keys drop")

const noCompletions: { [string]: Support.Loaded } = { Settings = {} }
migrate(noCompletions)
assert(noCompletions.eloTowers == nil, "nothing to credit means nothing is written")

const stale = {
	completedTowers = { "Tower of Hell", "CoLS" },
	eloTowers = { "Tower of Hell", "CoLS" },
}
Migrations.repairTowerKeys(stale)
assert(
	table.concat(stale.completedTowers, ",") == "CoLS,ToH",
	"a name left in a loaded profile is translated on the next load"
)
assert(
	table.concat(stale.eloTowers, ",") == "CoLS,ToH",
	"and the credited set with it, or the Elo stays unpriced"
)

const doubledOnLoad = {
	completedTowers = { "Tower of Hell", "ToH" },
}
Migrations.repairTowerKeys(doubledOnLoad)
assert(
	#doubledOnLoad.completedTowers == 1,
	"a name and its acronym in one set collapse to one completion"
)

const clean = { completedTowers = { "CoLS", "ToH" } }
const sameList = clean.completedTowers
Migrations.repairTowerKeys(clean)
assert(clean.completedTowers == sameList, "a profile needing nothing is not rewritten")

const unknown = { completedTowers = { "Tower of Something Else", "ToH" } }
Migrations.repairTowerKeys(unknown)
assert(#unknown.completedTowers == 2, "an unknown name survives the repair too")

const saved: { [string]: Support.Loaded } = {
	_Scribe = { receipts = { "kept" } },
	completedTowers = { "Tower of Hell" },
	eloTowers = { "Tower of Hell" },
	eloAjTowers = {},
}
const view = table.clone(saved)
view._Scribe = nil
Migrations.repairTowerKeys(view)
EloProfile.initialize(view)
for key, value in view do
	saved[key] = value
end
assert(
	table.concat(saved.completedTowers, ",") == "ToH",
	"a repair made inside the hook reaches the saved profile"
)
assert(saved._Scribe.receipts[1] == "kept", "and Scribe's own root is left as it was")

const rename = Migrations.steps[3]
const turnedOn: { [string]: Support.Loaded } =
	{ settings = { resetOnDeath = true, hideTimer = true } }
rename(turnedOn)
assert(turnedOn.settings.restartOnDeath == true, "a saved choice carries across under the new name")
assert(turnedOn.settings.resetOnDeath == nil, "and the old name goes")
assert(turnedOn.settings.hideTimer == true, "every other setting is left alone")

const turnedOff: { [string]: Support.Loaded } = { settings = { resetOnDeath = false } }
rename(turnedOff)
assert(turnedOff.settings.restartOnDeath == false, "off stays off")

const both: { [string]: Support.Loaded } =
	{ settings = { resetOnDeath = true, restartOnDeath = false } }
rename(both)
assert(
	both.settings.restartOnDeath == false and both.settings.resetOnDeath == nil,
	"a value already under the new name wins, and the old one still goes"
)

for _, shape: { [string]: Support.Loaded } in
	{ {}, { settings = "not a table" }, { settings = {} } }
do
	rename(shape)
	assert(
		type(shape.settings) ~= "table" or shape.settings.restartOnDeath == nil,
		"nothing is invented"
	)
end

const restartMode = Migrations.steps[4]
const wasOff: { [string]: Support.Loaded } = { settings = { quickResetDelay = 3.5 } }
restartMode(wasOff)
assert(wasOff.settings.restartMode == "Off", "a delay past the longest hold was Off")
assert(wasOff.settings.quickResetDelay == 1, "and the delay goes back to Config's")
const held: { [string]: Support.Loaded } = { settings = { quickResetDelay = 2 } }
restartMode(held)
assert(
	held.settings.restartMode == nil and held.settings.quickResetDelay == 2,
	"a real hold is kept"
)
for _, shape: { [string]: Support.Loaded } in
	{ {}, { settings = "not a table" }, { settings = {} } }
do
	restartMode(shape)
end

print(
	"PASS migrations: an old-kit profile arrives with its towers, score and Elo, and a renamed setting keeps its value"
)

return nil
