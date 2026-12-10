const Support = require("./Support")

const configTypes = {}
const TowersConfig = Support.load(
	"src/Config/Towers.luau",
	{ ["@Shared/ConfigTypes"] = configTypes },
	{}
)

const WorldsConfig = {
	hubPlaceId = 1,
	personalServers = { codeLength = 16, ownerLeaveGracePeriod = 600 },
	worlds = {
		{
			id = "World1",
			name = "World 1 (Rings)",
			areas = {
				{ id = "Ring1", name = "Ring 1: Limbo", placeId = 1 },
				{
					id = "Ring1Sub",
					name = "Ring 1.5: The Landing",
					placeId = 2,
					sub = true,
					requirements = { towerCompletions = 1 },
				},
				{
					id = "Ring2",
					name = "Ring 2: Ascent",
					placeId = 3,
					requirements = { towerCompletions = 6, difficulties = { Medium = 1 } },
				},
				{
					id = "Ring2Sub",
					name = "Ring 2.5: The Spire",
					placeId = 4,
					sub = true,
					requirements = { difficulties = { Difficult = 3, Insane = 1 } },
				},
			},
		},
		{
			id = "World2",
			name = "World 2 (Zones)",
			areas = {
				{
					id = "Zone1",
					name = "Zone 1: The Divide",
					placeId = 5,
					requirements = { towerCompletions = 3, scope = "All" },
				},
				{
					id = "Zone1Sub",
					name = "Zone 1.5: Forgotten Ridge",
					placeId = 6,
					sub = true,
					requirements = { requiredTowers = { "ETV5", "ETV6" } },
				},
				{
					id = "Zone2",
					name = "Zone 2: The Abyss",
					placeId = 7,
					requirements = {
						requiredTowers = { "ToDA" },
						towerCompletions = 8,
						difficulties = { Remorseless = 2, Insane = 1 },
						scope = "All",
					},
				},
			},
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

const function player(badges: { number }?)
	const owned: { [string]: boolean } = {}
	for _, id in badges or {} do
		owned[`OwnsBadge_{id}`] = true
	end
	return {
		GetAttribute = function(_self: unknown, name: string): boolean?
			return owned[name]
		end,
	} :: Support.Loaded
end

const nobody = player()

const function areaById(id: string)
	for _, world in Requirements.getWorlds() do
		for _, area in world.areas do
			if area.id == id then
				return world, area
			end
		end
	end
	return nil, nil
end

const function lock(id: string, completed: { string }): string?
	const world, area = areaById(id)
	if area == nil then
		error(`{id} is not an Area the teleport menu would draw`)
	end
	return Requirements.getLockReason(
		nobody,
		{ completedTowers = completed } :: Support.Loaded,
		world,
		area
	)
end

for _, id in { "Ring1", "Ring1Sub", "Ring2", "Ring2Sub", "Zone1", "Zone1Sub", "Zone2" } do
	const _, area = areaById(id)
	assert(area ~= nil, `{id} must reach the teleport menu`)
end

const expectedSubs: { [string]: string } =
	{ Ring1Sub = "Ring1", Ring2Sub = "Ring2", Zone1Sub = "Zone1" }
for _, world in Requirements.getWorlds() do
	local previous: string? = nil
	for _, area in world.areas do
		const parent = expectedSubs[area.id]
		if parent ~= nil then
			assert(area.sub == true, `{area.id} must be marked sub to use the SubPlace card`)
			assert(previous == parent, `{area.id} must be listed directly under {parent}`)
		else
			assert(area.sub ~= true, `{area.id} is a full Area and must not be marked sub`)
		end
		previous = area.id
	end
end

assert(lock("Ring1", {}) == nil, "the first Area is never locked")

assert(lock("Ring1Sub", {}) ~= nil, "Ring1Sub is locked on a fresh profile")
assert(lock("Ring1Sub", { "ToNI" }) == nil, "and opens on the first tower beaten")

const six = { "ETV5", "ToNI", "ToU", "ToFH", "ToCK", "ToAS" }
assert(lock("Ring2", {}) ~= nil, "Ring2 is locked on a fresh profile")
assert(lock("Ring2", { "ToNI" }) ~= nil, "and by one tower")
assert(lock("Ring2", six) == nil, "and opens on six, one of which is Medium or harder")

const world1 = areaById("Ring1")
const insaneBar = {
	id = "TestArea",
	name = "Test Area",
	placeId = 1,
	requirements = { towerCompletions = 1, difficulties = { Insane = 1 } },
}
const harsh = Requirements.getLockReason(
	nobody,
	{ completedTowers = six } :: Support.Loaded,
	world1,
	insaneBar
)
assert(harsh ~= nil, "six towers below Insane do not meet an Insane requirement")
assert(string.find(harsh :: string, "Insane%+") ~= nil, "and the reason says harder counts too")

const three = { "ToNI", "ToU", "ToFH" }
assert(lock("Zone1", {}) ~= nil, "Zone1 is locked on a fresh profile")
assert(lock("Zone1", { "ToNI", "ToU" }) ~= nil, "and by two towers")
assert(lock("Zone1", three) == nil, "and opens on three from any World")

const world2 = areaById("Zone1")
const scopeless = {
	id = "ScopeTrap",
	name = "Scope Trap",
	placeId = 1,
	requirements = { towerCompletions = 3 },
}
assert(
	Requirements.getLockReason(
		nobody,
		{ completedTowers = three } :: Support.Loaded,
		world2,
		scopeless
	) ~= nil,
	"the same rule without scope counts nothing, because World 2 has no towers of its own"
)

assert(lock("Ring2Sub", {}) ~= nil, "Ring2Sub is locked on a fresh profile")

const threeBelowInsane = { "ToFH", "ToCK", "ToAS" }
const shortOfInsane = lock("Ring2Sub", threeBelowInsane)
assert(shortOfInsane ~= nil, "three Difficult+ alone do not open it")
assert(
	string.find(shortOfInsane :: string, "Insane%+ Tower") ~= nil,
	"and the refusal names the tier still missing rather than the one already met"
)

const shortOfCount = lock("Ring2Sub", { "ToFH", "ETV6" })
assert(shortOfCount ~= nil, "an Insane clear alone does not open it either")
assert(
	string.find(shortOfCount :: string, "Difficult%+ Tower") ~= nil,
	"and the refusal names the Difficult line"
)

assert(lock("Ring2Sub", { "ToFH", "ToCK", "ETV6" }) == nil, "harder clears count toward both")

assert(lock("Zone1Sub", {}) ~= nil, "Zone1Sub is locked on a fresh profile")
const named = lock("Zone1Sub", { "ETV5" })
assert(named ~= nil, "one of the two named towers is not enough")
assert(string.find(named :: string, "ETV6") ~= nil, "and the reason names the one still missing")
assert(lock("Zone1Sub", { "ETV5", "ETV6" }) == nil, "both named towers open it")

const abyssFirst = lock("Zone2", {})
assert(abyssFirst ~= nil, "Zone2 is locked on a fresh profile")
assert(
	string.find(abyssFirst :: string, "ToDA") ~= nil,
	"the named tower is asked for first, before the count or any difficulty"
)

const abyssCount = lock("Zone2", { "ToDA" })
assert(abyssCount ~= nil, "the named tower alone does not open it")
assert(
	string.find(abyssCount :: string, "Beat 8 Towers") ~= nil,
	"and the count is what it asks for next"
)

const eight = { "ToDA", "ETV5", "ToNI", "ToU", "ToIH", "ToFH", "ToFaI", "ToCK" }
const abyssTier = lock("Zone2", eight)
assert(abyssTier ~= nil, "eight easy completions do not open it")
assert(
	string.find(abyssTier :: string, "Remorseless%+") ~= nil,
	"and the easier of the two difficulty lines is the one reported"
)

const abyssFull = { "ToDA", "ToAS", "ETV5", "ToNI", "ToU", "ToIH", "ToFH", "ToFaI", "ToCK" }
assert(lock("Zone2", abyssFull) == nil, "the full set opens it")

const function progress(id: string, completed: { string })
	const world, area = areaById(id)
	return Requirements.getProgress(
		nobody,
		{ completedTowers = completed } :: Support.Loaded,
		world,
		area
	)
end

const abyssLines = progress("Zone2", eight)
const abyssTexts: { string } = {}
for _, line in abyssLines do
	table.insert(abyssTexts, `{line.text}={line.met}`)
end
assert(
	table.concat(abyssTexts, " | ")
		== "Beat ToDA (1/1)=true | Beat 8 Towers (8/8)=true | Beat 2 Remorseless+ Towers (1/2)=false | Beat 1 Insane+ Tower (1/1)=true",
	`every rule of Zone 2 in order, got "{table.concat(abyssTexts, " | ")}"`
)
assert(
	progress("Zone2", abyssFull)[2].text == "Beat 8 Towers (8/8)",
	"nine towers against eight still read as eight of eight"
)

const remorseless = TowersConfig.difficulties[7]
assert(remorseless.name == "Remorseless", "the fixture reads the seventh tier as Remorseless")
assert(
	abyssLines[3].richText
		== `Beat 2 <font color="#{remorseless.color:ToHex()}">Remorseless</font>+ Towers (1/2)`,
	`the difficulty is drawn in its own colour, got "{abyssLines[3].richText}"`
)
assert(
	string.find(abyssLines[3].text, "<font", 1, true) == nil,
	"and the plain line has no tags for a label that is not RichText"
)
assert(#progress("Ring1", {}) == 0, "an Area with no requirements has no lines")

const zoneWorld, zoneArea = areaById("Zone2")
const abyssLock =
	Requirements.getLock(nobody, { completedTowers = eight } :: Support.Loaded, zoneWorld, zoneArea)
assert(abyssLock ~= nil and not abyssLock.met, "Zone 2 is still locked on eight towers")
assert(abyssLock.text == lock("Zone2", eight), "the lock and the plain refusal name the same rule")
assert(
	string.find(abyssLock.richText, "<font", 1, true) ~= nil,
	"and the notification's version colours the difficulty"
)
assert(
	lock("Ring1", {}) == nil
		and Requirements.getLock(
				nobody,
				{ completedTowers = {} } :: Support.Loaded,
				areaById("Ring1")
			)
			== nil,
	"an open Area has no lock"
)

assert(lock("Ring2", { "NotATower", "AlsoNot" }) ~= nil, "unlisted acronyms count for nothing")

const badgeGate = {
	id = "BadgeArea",
	name = "Badge Area",
	placeId = 1,
	requirements = {
		requiredBadges = { { id = 111, name = "Ring 1 Champion" }, { id = 222 } },
	},
}
const function badgeLock(owned: { number }, completed: { string }?): string?
	return Requirements.getLockReason(
		player(owned),
		{ completedTowers = completed or {} } :: Support.Loaded,
		world1,
		badgeGate
	)
end

const noBadges = badgeLock({})
assert(noBadges ~= nil, "an Area behind a badge is locked without it")
assert(
	string.find(noBadges :: string, "Ring 1 Champion") ~= nil,
	"and the refusal names the badge rather than its id"
)

const halfway = badgeLock({ 111 })
assert(halfway ~= nil, "one of the two badges is not enough")
assert(
	string.find(halfway :: string, "222") ~= nil,
	"and a badge with no name falls back to its id, which is better than saying nothing"
)

assert(badgeLock({ 111, 222 }) == nil, "both badges open it")

assert(badgeLock({}, six) ~= nil, "towers do not stand in for a badge")

const both =
	Requirements.getLockReason(nobody, { completedTowers = {} } :: Support.Loaded, world1, {
		id = "BadgeAndCount",
		name = "Badge And Count",
		placeId = 1,
		requirements = {
			requiredBadges = { { id = 333, name = "The Badge" } },
			towerCompletions = 5,
		},
	})
assert(both ~= nil, "an Area asking for both is locked")
assert(string.find(both :: string, "The Badge") ~= nil, "and the badge is what it asks for first")

assert(
	Requirements.badgeAttribute(111) == "OwnsBadge_111",
	"the attribute name is spelled the same at both ends"
)
assert(
	#Requirements.badgeIds() == 0,
	"the Worlds above gate nothing behind a badge, so the server looks nothing up"
)

const function saved(elo: number, completed: { string }?)
	return { completedTowers = completed or {}, elo = elo }
end

const function eloLock(requirements: Support.Loaded, data: Support.Loaded): string?
	return Requirements.getLockReason(nobody, data, world2, {
		id = "EloArea",
		name = "Elo Area",
		placeId = 1,
		requirements = requirements,
	})
end

const short = eloLock({ elo = 500 }, saved(499))
assert(short ~= nil, "an Area behind an Elo is locked below it")
assert(
	string.find(short :: string, "499/500") ~= nil,
	"and the refusal says how far off it is, since it has nothing to name"
)
assert(eloLock({ elo = 500 }, saved(500)) == nil, "exactly the number opens it")
assert(
	eloLock({ elo = 1 }, saved(10)) == nil,
	"and a World holding no towers of its own is not the trap it is for a count"
)

const countFirst = eloLock({ towerCompletions = 1, elo = 500, scope = "All" }, saved(0))
assert(countFirst ~= nil, "an Area asking for both is locked")
assert(
	string.find(countFirst :: string, "Beat 1 Tower ") ~= nil,
	"and the count is what it asks for first"
)

const BadgeWorlds = {
	hubPlaceId = 1,
	personalServers = { codeLength = 16, ownerLeaveGracePeriod = 600 },
	worlds = {
		{
			id = "World1",
			name = "World 1",
			areas = {
				{
					id = "A",
					name = "A",
					placeId = 1,
					requirements = { requiredBadges = { { id = 900 } } },
				},
				{
					id = "B",
					name = "B",
					placeId = 2,
					sub = true,
					requirements = { requiredBadges = { { id = 900 }, { id = 0 }, { id = 901 } } },
				},
				{ id = "C", name = "C", placeId = 3 },
			},
		},
	},
}
const BadgeRequirements = Support.load("src/Shared/Teleport/TeleportRequirements.luau", {
	["@Shared/Accounts/EloProfile"] = Support.eloProfile,
	["@Shared/Towers/Difficulty"] = Support.difficulty(TowersConfig),
	["@Shared/Formatting"] = Support.formatting,
	["@Config/Messages"] = Support.messages,
	["@Config/Project"] = { towerWord = "Tower", towerWordPlural = "Towers" },
	["@Shared/Accounts/AccountTypes"] = {},
	["@Shared/Teleport/Areas"] = Support.load("src/Shared/Teleport/Areas.luau", {
		["@Shared/ConfigTypes"] = configTypes,
		["@Config/Worlds"] = BadgeWorlds,
	}, {}),
	["@Shared/ConfigTypes"] = configTypes,
	["@Config/Towers"] = TowersConfig,
	["@Config/Worlds"] = BadgeWorlds,
}, {})

const batched = BadgeRequirements.badgeIds()
table.sort(batched)
assert(
	table.concat(batched, ",") == "900,901",
	`the batched lookup must be every badge once and no placeholder, got "{table.concat(
		batched,
		","
	)}"`
)

local subWorld, subArea = nil, nil
for _, world in BadgeRequirements.getWorlds() do
	for _, area in world.areas do
		if area.id == "B" then
			subWorld, subArea = world, area
		end
	end
end
assert(subArea ~= nil and subArea.sub == true, "the fixture subrealm must reach the menu as one")

const subLocked = BadgeRequirements.getLockReason(
	player({ 900 }),
	{ completedTowers = {} } :: Support.Loaded,
	subWorld,
	subArea
)
assert(subLocked ~= nil, "a subrealm behind a badge is locked without it")
assert(
	string.find(subLocked :: string, "901") ~= nil,
	"and it is the badge only the subrealm asks for"
)

assert(
	BadgeRequirements.getLockReason(
		player({ 900, 901 }),
		{ completedTowers = {} } :: Support.Loaded,
		subWorld,
		subArea
	) == nil,
	"and owning both opens it"
)

const ShippedWorlds = Support.load(
	"src/Config/Worlds.luau",
	{ ["@Shared/ConfigTypes"] = configTypes },
	{}
)
-- Exercise the sample locks as they appear after a creator sets Place IDs.
for _, world in ShippedWorlds.worlds do
	for _, area in world.areas do
		if area.placeId == 0 then
			area.placeId = 123456789
		end
	end
end
const ShippedAreas = Support.load("src/Shared/Teleport/Areas.luau", {
	["@Shared/ConfigTypes"] = configTypes,
	["@Config/Worlds"] = ShippedWorlds,
}, {})
const shippedWarnings: { string } = {}
const ShippedRequirements = Support.load("src/Shared/Teleport/TeleportRequirements.luau", {
	["@Shared/Accounts/EloProfile"] = Support.eloProfile,
	["@Shared/Towers/Difficulty"] = Support.difficulty(TowersConfig),
	["@Shared/Formatting"] = Support.formatting,
	["@Config/Messages"] = Support.messages,
	["@Config/Project"] = { towerWord = "Tower", towerWordPlural = "Towers" },
	["@Shared/Accounts/AccountTypes"] = {},
	["@Shared/Teleport/Areas"] = ShippedAreas,
	["@Shared/ConfigTypes"] = configTypes,
	["@Config/Towers"] = TowersConfig,
	["@Config/Worlds"] = ShippedWorlds,
}, {}, {
	warn = function(...)
		const parts = {}
		for index = 1, select("#", ...) do
			table.insert(parts, tostring((select(index, ...))))
		end
		table.insert(shippedWarnings, table.concat(parts, " "))
	end,
})

local shippedCount = 0
for _, world in ShippedWorlds.worlds do
	shippedCount += #world.areas
end
assert(shippedCount > 0, "the shipped config must name at least one Area")

local drawnCount = 0
for _, world in ShippedRequirements.getWorlds() do
	drawnCount += #world.areas
end
assert(drawnCount == shippedCount, "every Area the shipped config names must reach the menu")

const shippedAreaIds: { [string]: boolean } = {}
for _, area in ShippedAreas.list() do
	shippedAreaIds[area.id] = true
end
for acronym, tower in TowersConfig.towers do
	assert(shippedAreaIds[tower.area], `{acronym} names an Area Config > Worlds does not have`)
end

const everyTower: { string } = {}
local everyElo = 0
for acronym, tower in TowersConfig.towers do
	if TowersConfig.rushes[acronym] == nil then
		table.insert(everyTower, acronym)
		everyElo += 10 * 1.8 ^ (tower.difficulty - 1)
	end
end

const anybody = player()
const completionist = {
	completedTowers = everyTower,
	completedAjTowers = {},
	elo = everyElo,
} :: Support.Loaded
const beginner = { completedTowers = {}, completedAjTowers = {}, elo = 0 } :: Support.Loaded

local lockedAtStart = 0
for _, world in ShippedRequirements.getWorlds() do
	for _, area in world.areas do
		const reason = ShippedRequirements.getLockReason(anybody, completionist, world, area)
		assert(
			reason == nil,
			`{world.id} > {area.id} stays locked after beating everything: {reason}`
		)
		if ShippedRequirements.getLockReason(anybody, beginner, world, area) ~= nil then
			lockedAtStart += 1
		end
	end
end

assert(
	lockedAtStart > 0,
	"the shipped Areas are meant to show unlock rules, and none of them locks a new player"
)
assert(
	#shippedWarnings == 0,
	`Config > Worlds names something Config > Towers does not have: {table.concat(
		shippedWarnings,
		" | "
	)}`
)

const ShippedDifficulty = Support.difficulty(TowersConfig)
for _, by in { 1, 3 } do
	const lowered = table.clone(TowersConfig)
	lowered.firstRating = 1 - by
	lowered.towers = {}
	for acronym, tower in TowersConfig.towers do
		const copy = table.clone(tower)
		copy.difficulty -= by
		lowered.towers[acronym] = copy
	end
	lowered.categories = {}
	for _, category in TowersConfig.categories do
		const copy = table.clone(category)
		copy.from -= by
		copy.to -= by
		table.insert(lowered.categories, copy)
	end

	const LoweredDifficulty = Support.difficulty(lowered)
	const first, last = LoweredDifficulty.ratingRange()
	assert(
		first == 1 - by and last == #TowersConfig.difficulties - by,
		"the range starts at firstRating"
	)
	for acronym, tower in TowersConfig.towers do
		const moved = lowered.towers[acronym].difficulty
		assert(
			LoweredDifficulty.getName(moved) == ShippedDifficulty.getName(tower.difficulty),
			`{acronym} at {moved} must keep its difficulty with firstRating {1 - by}`
		)
		const rating = math.floor(moved)
		const movedCategory = LoweredDifficulty.getCategory(rating)
		const shippedCategory = ShippedDifficulty.getCategory(rating + by)
		assert(
			(if movedCategory ~= nil then movedCategory.name else nil)
				== (if shippedCategory ~= nil then shippedCategory.name else nil),
			`{acronym}'s category must move with the chart`
		)
	end
	assert(
		LoweredDifficulty.getCategory(LoweredDifficulty.getInfo("nothing").rating) == nil,
		"an unknown difficulty sits below every category"
	)

	const LoweredRequirements = Support.load("src/Shared/Teleport/TeleportRequirements.luau", {
		["@Shared/Accounts/EloProfile"] = Support.eloProfile,
		["@Shared/Towers/Difficulty"] = LoweredDifficulty,
		["@Shared/Accounts/AccountTypes"] = {},
		["@Shared/Formatting"] = Support.formatting,
		["@Config/Messages"] = Support.messages,
		["@Config/Project"] = { towerWord = "Tower", towerWordPlural = "Towers" },
		["@Shared/Teleport/Areas"] = Areas,
		["@Shared/ConfigTypes"] = configTypes,
		["@Config/Towers"] = lowered,
		["@Config/Worlds"] = WorldsConfig,
	}, {})
	const world, area = areaById("Zone2")
	for _, completed in { {}, eight, abyssFull } do
		const data = { completedTowers = completed } :: Support.Loaded
		const shipped = Requirements.getProgress(nobody, data, world, area)
		const moved = LoweredRequirements.getProgress(nobody, data, world, area)
		assert(#moved == #shipped, "the same number of lines")
		for index, line in shipped do
			assert(
				moved[index].text == line.text and moved[index].met == line.met,
				`line {index} must read "{line.text}" with firstRating {1 - by}, got "{moved[index].text}"`
			)
		end
	end
end

do
	local nameRequests = 0
	local fail = false
	const friends = Support.load("src/Client/Teleport/OnlineFriends.luau", {
		["@Shared/ConfigTypes"] = {},
		["@Shared/Teleport/TeleportRequirements"] = Requirements,
	}, {
		Players = {
			LocalPlayer = {
				GetFriendsInUniverseAsync = function()
					if fail then
						error("Friends unavailable")
					end
					return {
						{ User = { Id = 41 }, PlaceId = "3", GameId = "another-server" },
						{ User = { Id = 42 }, PlaceId = 3, GameId = "this-server" },
						{ User = { Id = 43 }, PlaceId = "999", GameId = "unknown-area" },
						{ User = { Id = 44 }, PlaceId = "3", GameId = "" },
					}
				end,
			},
		},
		UserService = {
			GetUserInfosByUserIdsAsync = function(_self: unknown, ids: { number })
				nameRequests += 1
				assert(
					#ids == 2 and ids[1] == 41 and ids[2] == 42,
					"only reachable places need names"
				)
				return {
					{ Id = 42, DisplayName = "", Username = "Friend42" },
					{ Id = 41, DisplayName = "Friend", Username = "Friend41" },
				}
			end,
		},
	}) :: typeof(require("@Client/Teleport/OnlineFriends"))

	const found = assert(friends.loadAsync(), "the in-experience list loads")
	assert(
		#found == 2
			and found[1].jobId == "another-server"
			and found[1].displayName == "Friend"
			and found[2].displayName == "Friend42",
		"read both place ID formats and match batched names by ID"
	)
	friends.loadAsync()
	assert(nameRequests == 1, "refreshing locations does not refetch known names")
	fail = true
	assert(friends.loadAsync() == nil, "a failed list refresh is distinct from an empty list")
end

print("PASS teleports: locks, friend lookup and display names")

return nil
