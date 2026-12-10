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
				{ id = "Ring1Sub", name = "Ring 1.5: The Landing", placeId = 2, sub = true },
				{ id = "Ring2", name = "Ring 2: Ascent", placeId = 3 },
				{ id = "RingHidden", name = "Unfinished", placeId = 0 },
				{ id = "RingOff", name = "Switched off", placeId = 5, disabled = true },
			},
		},
		{
			id = "World2",
			name = "World 2 (Zones)",
			areas = {
				{
					id = "Stray",
					name = "A subrealm with nothing above it",
					placeId = 6,
					sub = true,
				},
				{ id = "Zone1", name = "Zone 1", placeId = 7 },
				{ id = "Zone1Sub", name = "Zone 1.5", placeId = 8, sub = true },
				{ id = "Zone1Extra", name = "A second subrealm", placeId = 9, sub = true },
			},
		},
	},
}

const Areas = Support.load("src/Shared/Teleport/Areas.luau", {
	["@Shared/ConfigTypes"] = configTypes,
	["@Config/Worlds"] = WorldsConfig,
}, {})
const Difficulty = Support.load("src/Shared/Towers/Difficulty.luau", {
	["@Shared/ConfigTypes"] = configTypes,
	["@Shared/Towers/TowerTypes"] = {},
	["@Config/Towers"] = TowersConfig,
}, {
	Workspace = {
		FindFirstChild = function()
			return nil
		end,
	},
})
const function extendedCompletions(areas, difficulty, towers)
	return Support.load("src/Shared/Towers/ExtendedCompletions.luau", {
		["@Shared/Teleport/Areas"] = areas,
		["@Shared/Towers/Difficulty"] = difficulty,
		["@Config/Towers"] = towers,
	}, {})
end

const RingLayout = Support.load("src/Shared/RingSelect/RingLayout.luau", {
	["@Shared/Accounts/AccountTypes"] = {},
	["@Shared/Teleport/Areas"] = Areas,
	["@Shared/ConfigTypes"] = configTypes,
	["@Shared/Towers/Difficulty"] = Difficulty,
	["@Shared/Towers/ExtendedCompletions"] = extendedCompletions(Areas, Difficulty, TowersConfig),
}, {})

const function world(id: string)
	for _, entry in WorldsConfig.worlds do
		if entry.id == id then
			return entry
		end
	end
	error(`{id} is not a World in the fixture`)
end

const worldOne = RingLayout.cards(world("World1"))
assert(#worldOne == 2, `World 1 draws two rows, not {#worldOne}`)
assert(worldOne[1].area.id == "Ring1", "the first row is Ring1")
assert(worldOne[1].sub ~= nil and worldOne[1].sub.id == "Ring1Sub", "and carries its subrealm")
assert(worldOne[2].area.id == "Ring2", "the second row is Ring2")
assert(worldOne[2].sub == nil, "and has no subrealm, so its SubButton stays hidden")

for _, row in worldOne do
	assert(row.area.id ~= "RingHidden", "an Area with no placeId is not drawn")
	assert(row.area.id ~= "RingOff", "nor is a disabled one")
end

const worldTwo = RingLayout.cards(world("World2"))
assert(#worldTwo == 1, `World 2 draws one row, not {#worldTwo}`)
assert(worldTwo[1].area.id == "Zone1", "a subrealm with nothing above it is dropped, not promoted")
assert(
	worldTwo[1].sub ~= nil and worldTwo[1].sub.id == "Zone1Sub",
	"the first subrealm under an Area is the one drawn"
)

assert(RingLayout.selected(worldOne[1], false).id == "Ring1", "the main Area is the default")
assert(RingLayout.selected(worldOne[1], true).id == "Ring1Sub", "and down picks the subrealm")
assert(RingLayout.selected(worldOne[2], true).id == "Ring2", "a row with no subrealm stays put")

const ring1 = RingLayout.towers("Ring1")
assert(#ring1 > 0, "Ring 1 has towers, or the rest of this suite proves nothing")
for _, entry in ring1 do
	assert(
		not Difficulty.isRush(entry.acronym),
		`{entry.acronym} is a rush and should not be a bar`
	)
	assert(entry.tower.area == "Ring1", `{entry.acronym} is not a Ring 1 tower`)
end

local rushCount = 0
for acronym in TowersConfig.rushes do
	if TowersConfig.towers[acronym] ~= nil and TowersConfig.towers[acronym].area == "Ring1" then
		rushCount += 1
	end
end
assert(rushCount > 0, "Ring 1 ships at least one rush, or the exclusion above is untested")

for index = 2, #ring1 do
	const previous = ring1[index - 1]
	const current = ring1[index]
	assert(
		previous.tower.difficulty <= current.tower.difficulty,
		`{previous.acronym} and {current.acronym} are out of order`
	)
end

const tiedTowers = {
	difficulties = TowersConfig.difficulties,
	types = TowersConfig.types,
	defaultType = TowersConfig.defaultType,
	categories = TowersConfig.categories,
	subDifficulties = TowersConfig.subDifficulties,
	rushes = {},
	towers = {
		ZZZ = { name = "Last by name", difficulty = 3, area = "Ring1" },
		AAA = { name = "First by name", difficulty = 3, area = "Ring1" },
		MMM = { name = "Harder than both", difficulty = 4, area = "Ring1" },
	},
}
const tiedDifficulty = Support.load("src/Shared/Towers/Difficulty.luau", {
	["@Shared/ConfigTypes"] = configTypes,
	["@Shared/Towers/TowerTypes"] = {},
	["@Config/Towers"] = tiedTowers,
}, {
	Workspace = {
		FindFirstChild = function()
			return nil
		end,
	},
})
const tiedLayout = Support.load("src/Shared/RingSelect/RingLayout.luau", {
	["@Shared/Accounts/AccountTypes"] = {},
	["@Shared/Teleport/Areas"] = Areas,
	["@Shared/ConfigTypes"] = configTypes,
	["@Shared/Towers/Difficulty"] = tiedDifficulty,
	["@Shared/Towers/ExtendedCompletions"] = extendedCompletions(Areas, tiedDifficulty, tiedTowers),
}, {})

const tied = tiedLayout.towers("Ring1")
assert(#tied == 3, `the tie fixture has three towers, not {#tied}`)
assert(tied[1].acronym == "AAA", `a tie is broken by name, so AAA is first, not {tied[1].acronym}`)
assert(tied[2].acronym == "ZZZ", `then ZZZ, not {tied[2].acronym}`)
assert(tied[3].acronym == "MMM", "and the harder tower is still last")

const function data(completed: { string }, allJumps: { string }?)
	return {
		completedTowers = completed,
		completedAjTowers = allJumps or {},
		completedTowerRushes = {},
	} :: Support.Loaded
end

local beaten, total = RingLayout.areaProgress("Ring1", nil)
assert(beaten == 0 and total == #ring1, "no profile yet means none of them are beaten")

const first = ring1[1].acronym
const second = ring1[2].acronym
beaten, total = RingLayout.areaProgress("Ring1", data({ first }))
assert(beaten == 1 and total == #ring1, `one beaten out of {total}, not {beaten}`)

beaten = RingLayout.areaProgress("Ring1", data({}, { second }))
assert(beaten == 0, "an all-jumps clear must not count as beaten")
assert(RingLayout.isAllJumpsOnly(data({}, { second }), second), "but it is shown as all-jumps")
beaten = RingLayout.areaProgress("Ring1", data({ first }, { first }))
assert(beaten == 1, "and a tower beaten both ways counts once")
assert(
	not RingLayout.isAllJumpsOnly(data({ first }, { first }), first),
	"a normal win outranks an all-jumps one"
)

local rushAcronym: string? = nil
for acronym in TowersConfig.rushes do
	if TowersConfig.towers[acronym] ~= nil and TowersConfig.towers[acronym].area == "Ring1" then
		rushAcronym = acronym
		break
	end
end
assert(rushAcronym ~= nil, "Ring 1 must ship a rush for this case to mean anything")
beaten, total = RingLayout.areaProgress("Ring1", data({ rushAcronym :: string }))
assert(beaten == 0 and total == #ring1, "beating a rush moves neither number")

beaten, total = RingLayout.areaProgress("Ring2", data({ first }))
assert(beaten == 0 and total == 0, `Ring 2 has no towers, so it reads 0/0, not {beaten}/{total}`)

local totalBeaten, totalTowers = RingLayout.totalProgress(data({ first, "NOTATOWER" }))
assert(totalTowers == #ring1, "every shipped tower is in Ring 1, so the totals agree")
assert(totalBeaten == 1, `a tower the game does not ship is not counted, got {totalBeaten}`)

totalBeaten = RingLayout.totalProgress(nil)
assert(totalBeaten == 0, "and no profile means nothing beaten rather than an error")

do
	const eventAreas = Support.load("src/Shared/Teleport/Areas.luau", {
		["@Shared/ConfigTypes"] = configTypes,
		["@Config/Worlds"] = {
			hubPlaceId = 1,
			personalServers = WorldsConfig.personalServers,
			worlds = {
				{
					id = "World1",
					name = "World 1",
					areas = {
						{ id = "Ring1", name = "Ring 1", placeId = 1 },
						{ id = "Halloween", name = "Halloween", placeId = 2, extended = true },
					},
				},
			},
		},
	}, {})
	const eventTowers = {
		difficulties = TowersConfig.difficulties,
		types = TowersConfig.types,
		defaultType = TowersConfig.defaultType,
		categories = TowersConfig.categories,
		subDifficulties = TowersConfig.subDifficulties,
		rushes = { RUSH = { towers = { "ToA", "ToB" } } },
		towers = {
			ToA = { name = "A", difficulty = 2, area = "Ring1" },
			ToB = { name = "B", difficulty = 3, area = "Ring1" },
			ToE = { name = "An event tower", difficulty = 4, area = "Ring1", extended = true },
			ToH = { name = "Haunted", difficulty = 5, area = "Halloween" },
			ToP = { name = "Pumpkin", difficulty = 6, area = "Halloween", extended = true },
			RUSH = { name = "A rush", difficulty = 3, area = "Ring1" },
		},
	}
	const eventDifficulty = Support.load("src/Shared/Towers/Difficulty.luau", {
		["@Shared/ConfigTypes"] = configTypes,
		["@Shared/Towers/TowerTypes"] = {},
		["@Config/Towers"] = eventTowers,
	}, {
		Workspace = {
			FindFirstChild = function()
				return nil
			end,
		},
	})
	const Extended = extendedCompletions(eventAreas, eventDifficulty, eventTowers)
	const eventLayout = Support.load("src/Shared/RingSelect/RingLayout.luau", {
		["@Shared/Accounts/AccountTypes"] = {},
		["@Shared/Teleport/Areas"] = eventAreas,
		["@Shared/ConfigTypes"] = configTypes,
		["@Shared/Towers/Difficulty"] = eventDifficulty,
		["@Shared/Towers/ExtendedCompletions"] = Extended,
	}, {})

	assert(Extended.isExtended("RUSH"), "every rush is extended")
	assert(Extended.isExtended("ToE"), "so is a tower marked extended")
	assert(Extended.isExtended("ToH"), "and every tower of an extended Area")
	assert(not Extended.isExtended("ToA"), "an ordinary tower is not")
	assert(not Extended.isExtended("NOTATOWER"), "nor is one the catalogue does not list")
	assert(Extended.isExtendedArea("Halloween"), "Halloween is an extended Area")
	assert(not Extended.isExtendedArea("Ring1"), "Ring 1 is not")

	const ring = eventLayout.towers("Ring1")
	assert(#ring == 2, `Ring 1 has two normal towers, not {#ring}`)
	for _, entry in ring do
		assert(entry.acronym ~= "ToE", "an event tower is not a bar")
		assert(entry.acronym ~= "RUSH", "and neither is a rush")
	end

	const everything = data({ "ToA", "ToB", "ToE", "ToH", "ToP", "RUSH" })
	local eventBeaten, eventTotal = eventLayout.areaProgress("Ring1", everything)
	assert(
		eventBeaten == 2 and eventTotal == 2,
		`an event tower moves neither of Ring 1's numbers, got {eventBeaten}/{eventTotal}`
	)

	eventBeaten, eventTotal = eventLayout.areaProgress("Halloween", data({ "ToH" }))
	assert(
		eventBeaten == 1 and eventTotal == 2,
		`Halloween's own card reads 1/2, not {eventBeaten}/{eventTotal}`
	)

	eventBeaten, eventTotal = eventLayout.totalProgress(everything)
	assert(
		eventBeaten == 2 and eventTotal == 2,
		`the total leaves the extended Area out, got {eventBeaten}/{eventTotal}`
	)
end

print("PASS ring select: rows, subrealms and the counts under them")

type Look = { [string]: number? }

const PLACE_LOOK: Look = { ClockTime = 14, Brightness = 2, FogEnd = 100000 }

const function lightingFixture(
	areaSettings: { [string]: { [string]: number } }
): (typeof(require("@Client/RingSelect/RingLighting")), Look)
	const rings = Support.engine.Instance.new("Folder")
	rings.Name = "Rings"
	for areaId, attributes in areaSettings do
		const folder = Support.engine.Instance.new("Folder")
		folder.Name = areaId
		const settings = Support.engine.Instance.new("Folder")
		settings.Name = "Lighting"
		for property, value in attributes do
			settings:SetAttribute(property, value)
		end
		settings.Parent = folder
		folder.Parent = rings
	end

	const lighting = table.clone(PLACE_LOOK)

	const RingLighting = Support.load("src/Client/RingSelect/RingLighting.luau", {
		["@Config/RingSelect"] = {
			cameraFolder = "Rings",
			cameraPartName = "Camera",
			cameraTween = {},
		},
		["@Shared/Instances"] = Support.instances,
		["@Client/UI/WarnOnce"] = Support.load("src/Client/UI/WarnOnce.luau", {}, {}),
	}, {
		Lighting = lighting,
		Workspace = {
			FindFirstChild = function(_self: unknown, name: string): Folder?
				return if name == "Rings" then rings else nil
			end,
		},
		TweenService = {
			Create = function(
				_self: unknown,
				_instance: unknown,
				_info: unknown,
				goal: { [string]: number }
			)
				for property, value in goal do
					lighting[property] = value
				end
				return { Play = function() end, Cancel = function() end }
			end,
		},
	})
	return RingLighting, lighting
end

do
	const RingLighting, lighting = lightingFixture({
		Ring1 = { ClockTime = 2.5, Brightness = 0.5 },
		Ring2 = { FogEnd = 300 },
	})
	RingLighting.start()

	RingLighting.apply("Ring1")
	assert(lighting.ClockTime == 2.5, `Ring 1 asked for night, got {lighting.ClockTime}`)
	assert(lighting.Brightness == 0.5, "and its own brightness")
	assert(lighting.FogEnd == PLACE_LOOK.FogEnd, "and the place's fog, which it says nothing about")

	RingLighting.apply("Ring2")
	assert(lighting.FogEnd == 300, `Ring 2 asked for close fog, got {lighting.FogEnd}`)
	assert(
		lighting.ClockTime == PLACE_LOOK.ClockTime,
		`Ring 1's night followed Ring 2 in: ClockTime is {lighting.ClockTime}`
	)
	assert(lighting.Brightness == PLACE_LOOK.Brightness, "and so did its brightness")

	RingLighting.apply("Ring1")
	RingLighting.apply("RingWithNoFolder")
	for property, value in PLACE_LOOK do
		assert(
			lighting[property] == value,
			`a ring with no Lighting folder kept {property} = {lighting[property]}`
		)
	end

	RingLighting.apply("Ring1")
	RingLighting.destroy()
	for property, value in PLACE_LOOK do
		assert(lighting[property] == value, `destroy left {property} = {lighting[property]}`)
	end
end

do
	const RingLighting, lighting = lightingFixture({ Ring1 = { Fogg = 5, ClockTime = 3 } })
	RingLighting.start()
	RingLighting.apply("Ring1")
	assert(lighting.Fogg == nil, "a misspelt property is not written")
	assert(lighting.ClockTime == 3, "and the rest of the ring's lighting still lands")
end

print("PASS ring select lighting: what each ring asks for, and what it gives back")

const UDim2 = Support.engine.UDim2
const AreaProgress = Support.load("src/Client/RingSelect/AreaProgress.luau", {
	["@Shared/Accounts/AccountTypes"] = {},
	["@Client/Towers/Completions/Catalog"] = {},
	["@Shared/Towers/Difficulty"] = {},
	["@Shared/RingSelect/RingLayout"] = {},
	["@Config/RingSelect"] = { detailedProgress = false },
	["@Config/Visuals"] = {},
	["@Client/RingSelect/RingHighlight"] = {},
	["@Client/RingSelect/RingSelectUI"] = {},
	["@Shared/Instances"] = {},
	["@Client/UI/Rainbow"] = {},
	["@Packages/trove"] = { new = Support.trove },
}, {}, { UDim2 = UDim2 })

const TEMPLATE_WIDTH = 0.101734698
const AVAILABLE = 1 - 0.003
const EPSILON = 1e-9
const UDIM_EPSILON = 1e-6

const function rowWidth(width: number, count: number, gap: number): number
	return width * count + gap * (count - 1)
end

assert(
	AreaProgress.fitBarWidth(TEMPLATE_WIDTH, 3, 0, AVAILABLE) == TEMPLATE_WIDTH,
	"a ring the template has room for keeps the template's width"
)
assert(
	AreaProgress.fitBarWidth(TEMPLATE_WIDTH, 0, 0, AVAILABLE) == TEMPLATE_WIDTH,
	"and a ring with no towers is not a division by zero"
)

for _, count in { 10, 15, 40, 120 } do
	for _, gap in { 0, 0.004 } do
		const width = AreaProgress.fitBarWidth(TEMPLATE_WIDTH, count, gap, AVAILABLE)
		assert(width > 0, `{count} towers still get a bar each`)
		assert(width <= TEMPLATE_WIDTH, `{count} towers never widen past the template`)
		assert(
			rowWidth(width, count, gap) <= AVAILABLE + EPSILON,
			`{count} towers with a gap of {gap} fit the row: {rowWidth(width, count, gap)}`
		)
	end
end
assert(
	AreaProgress.fitBarWidth(TEMPLATE_WIDTH, 15, 0, AVAILABLE) < TEMPLATE_WIDTH,
	"fifteen is more than the template has room for, so the bars narrow"
)

assert(
	AreaProgress.fitBarWidth(TEMPLATE_WIDTH, 50, 0.1, AVAILABLE) == 0,
	"a row with no room left is zero wide, not negative"
)

const LABEL_SIZE = UDim2.new(1.99538326, 0, 0.661143005, 0)
const LABEL_POSITION = UDim2.new(-0.317042351, 0, -0.677671611, 0)

const same, samePosition = AreaProgress.widenLabel(LABEL_SIZE, LABEL_POSITION, 1)
assert(
	same == LABEL_SIZE and samePosition == LABEL_POSITION,
	"a bar at full width leaves the label alone"
)

for _, count in { 15, 40 } do
	const width = AreaProgress.fitBarWidth(TEMPLATE_WIDTH, count, 0, AVAILABLE)
	const stretch = TEMPLATE_WIDTH / width
	const size, position = AreaProgress.widenLabel(LABEL_SIZE, LABEL_POSITION, stretch)

	const drawn = size.X.Scale * width
	const designed = LABEL_SIZE.X.Scale * TEMPLATE_WIDTH
	assert(
		math.abs(drawn - designed) < UDIM_EPSILON,
		`{count} towers: the label is {drawn} wide, not {designed}`
	)

	const function centreOffset(labelSize: number, labelPosition: number, barWidth: number): number
		return (labelPosition + labelSize / 2 - 0.5) * barWidth
	end
	const drawnCentre = centreOffset(size.X.Scale, position.X.Scale, width)
	const designedCentre = centreOffset(LABEL_SIZE.X.Scale, LABEL_POSITION.X.Scale, TEMPLATE_WIDTH)
	assert(
		math.abs(drawnCentre - designedCentre) < UDIM_EPSILON,
		`{count} towers: the label moved, {drawnCentre} from centre rather than {designedCentre}`
	)

	assert(
		size.Y == LABEL_SIZE.Y and position.Y == LABEL_POSITION.Y,
		"and its height and height above the bar are untouched"
	)
end

print("PASS ring select bars: a crowded ring fits its row, and its labels stay readable")

const function picker(sequence: { number })
	local index = 0
	return {
		NextInteger = function(_self, low: number, high: number): number
			index += 1
			const value = sequence[(index - 1) % #sequence + 1]
			assert(
				value >= low and value <= high,
				"the fixture only draws inside the range asked for"
			)
			return value
		end,
	}
end

const LoadingDots = Support.load("src/Client/UI/LoadingDots.luau", {
	["@Shared/Formatting"] = Support.formatting,
	["@Config/Visuals"] = { timing = {} },
}, {})

local RingLoading: typeof(require("@Client/RingSelect/RingLoading"))
do
	local show: () -> () = function()
		error("the hub did not schedule the loading screen")
	end
	local fades = 0
	RingLoading = Support.load("src/Client/RingSelect/RingLoading.luau", {
		["@Shared/Formatting"] = Support.formatting,
		["@Client/UI/LoadingDots"] = LoadingDots,
		["@Shared/Instances"] = Support.instances,
		["@Config/Messages"] = Support.messages,
		["@Config/RingSelect"] = { loadingScreen = { minimumTime = 0 } },
		["@Client/RingSelect/RingTransition"] = {
			coverAsync = function()
				fades += 1
			end,
			revealAsync = function() end,
		},
		["@Client/Teleport/TeleportScreen"] = {
			line = function()
				return "Teleporting"
			end,
			carry = function() end,
			drop = function() end,
		},
		["@Packages/signal"] = { new = Support.signal },
	}, {}, {
		Random = {
			new = function()
				return picker({ 1 })
			end,
		},
		task = {
			delay = function(_seconds: number, callback: () -> ())
				show = callback
			end,
		},
	}) :: typeof(require("@Client/RingSelect/RingLoading"))
	const gui = Support.engine.Instance.new("ScreenGui")
	const frame = Support.engine.Instance.new("Frame")
	frame.Name = "LoadingScreen"
	frame.Parent = gui

	RingLoading.show(gui)
	assert(RingLoading.isBusy() and not frame.Visible, "quick hub joins wait without a cover")
	RingLoading.finishAsync()
	show()
	assert(
		not frame.Visible and not RingLoading.isBusy() and fades == 0,
		"a ready hub opens immediately"
	)

	RingLoading.show(gui)
	show()
	assert(frame.Visible, "a slow hub join shows the screen")
	RingLoading.showTeleport("Area")
	RingLoading.finishAsync()
	assert(
		frame.Visible and RingLoading.isBusy(),
		"data finishing must preserve the teleport screen"
	)
	RingLoading.teleportFailedAsync()
	assert(not frame.Visible and not RingLoading.isBusy(), "a failed teleport releases a ready hub")
end

assert(RingLoading.nextTip(0, nil, picker({ 1 })) == nil, "no tips means nothing to show")
assert(RingLoading.nextTip(1, 1, picker({ 1 })) == 1, "one tip is always that tip")

for current = 1, 5 do
	const reached: { [number]: boolean } = {}
	for draw = 1, 4 do
		const next = RingLoading.nextTip(5, current, picker({ draw }))
		assert(next ~= current, `tip {current} came round twice in a row`)
		assert(
			next ~= nil and next >= 1 and next <= 5,
			`tip {tostring(next)} is not one of the five`
		)
		reached[next :: number] = true
	end
	for other = 1, 5 do
		if other ~= current then
			assert(reached[other], `from tip {current}, tip {other} can never come up`)
		end
	end
end

const function visibleDots(text: string): number
	const drawn = string.match(text, "^[^<]*") :: string
	const _, count = string.gsub(drawn, "%.", "")
	return count
end
const function allDots(text: string): number
	const _, count = string.gsub(string.gsub(text, "<[^>]*>", ""), "%.", "")
	return count
end

for shown = 0, 3 do
	const text = LoadingDots.dotted("Loading data", shown)
	assert(visibleDots(text) == shown, `step {shown} draws {visibleDots(text)} dots`)
	assert(
		allDots(text) == 3,
		`step {shown} holds {allDots(text)} dots, so the line would change size`
	)
end

assert(
	string.find(LoadingDots.dotted("Loading <3", 1), "Loading &lt;3", 1, true) ~= nil,
	"a < in the loading line is escaped rather than read as a tag"
)

assert(allDots(LoadingDots.full("Teleporting")) == 3, "a still copy keeps every dot")
assert(visibleDots(LoadingDots.full("Teleporting")) == 3, "and draws them all")

print("PASS loading screens: tips never repeat, and the dots never resize the line")

return nil
