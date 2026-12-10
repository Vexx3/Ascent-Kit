const Support = require("./Support")

const failures: { string } = {}
local count = 0
const function test(name: string, callback: () -> ())
	count += 1
	const success, message = pcall(callback)
	if not success then
		table.insert(failures, name .. ": " .. tostring(message))
	end
end

const configTypes = {}
const TowersConfig = Support.load(
	"src/Config/Towers.luau",
	{ ["@Shared/ConfigTypes"] = configTypes },
	{}
)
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
const ChatConfig = Support.load(
	"src/Config/Chat.luau",
	{ ["@Shared/ConfigTypes"] = configTypes },
	{}
)
const Time = Support.load("src/Shared/Towers/Time.luau", {}, {})

type Named = { Name: string }

type Harness = {
	module: Support.Loaded,
	config: Support.Loaded,
	chats: { { message: string, color: unknown, fancy: boolean? } },
	posts: { { secret: string, content: string } },
	runEnded: typeof(Support.signal()),
	closeServer: () -> (),
	shutdownPending: boolean,
	quiet: { [string]: boolean },
	loading: { [string]: boolean },
}

const function load(registryTowers: Support.Fakes?, entries: Support.Fakes?): Harness
	const config = table.clone(ChatConfig.farMessages)
	config.actions = table.clone(config.actions)
	local harness: Harness
	const runEnded = Support.signal()
	local bindToClose: (() -> ())? = nil
	const difficulty = table.clone(Difficulty)
	difficulty.getTower = function(acronym: string)
		return if entries ~= nil and entries[acronym] ~= nil
			then entries[acronym]
			else Difficulty.getTower(acronym)
	end
	const module = Support.load("src/Server/Towers/FarMessages.luau", {
		["@Shared/Accounts/AccountData"] = {
			Server = {
				GetState = function(player: Named): string
					return if harness.loading[player.Name] then "Loading" else "Ready"
				end,
				Get = function(player: Named)
					return {
						settings = {
							disableProgress = {
								Get = function()
									return harness.quiet[player.Name] == true
								end,
							},
						},
					}
				end,
			},
		},
		["@ServerNetwork/BlinkServer"] = {
			GameAnnouncement = {
				FireAll = function(message: string, color: unknown, fancy: boolean?)
					table.insert(harness.chats, { message = message, color = color, fancy = fancy })
				end,
			},
		},
		["@Config/Chat"] = { farMessages = config },
		["@Shared/ConfigTypes"] = configTypes,
		["@Shared/Towers/Difficulty"] = difficulty,
		["@Server/Events"] = { runEnded = runEnded },
		["@Shared/Formatting"] = Support.formatting,
		["@Config/Messages"] = Support.messages,
		["@Config/Project"] = { useDisplayName = false },
		["@Server/Shutdown/ShutdownService"] = {
			pending = function()
				return harness.shutdownPending
			end,
		},
		["@Shared/Towers/Time"] = Time,
		["@Server/Towers/TowerRegistry"] = {
			get = function(acronym: string): unknown
				return if registryTowers ~= nil then registryTowers[acronym] else nil
			end,
			forEach = function(callback: (string, unknown) -> ())
				if registryTowers == nil then
					return
				end
				for acronym, tower in registryTowers do
					callback(acronym, tower)
				end
			end,
		},
		["@Config/Towers"] = TowersConfig,
		["@Shared/Towers/TowerTypes"] = {},
		["@Server/Announcements/Webhook"] = {
			postAsync = function(secret: string, payload: { content: string }): boolean
				table.insert(harness.posts, { secret = secret, content = payload.content })
				return true
			end,
		},
	}, {}, {
		game = {
			BindToClose = function(_self: unknown, callback: () -> ())
				bindToClose = callback
			end,
		},
	})
	harness = {
		module = module,
		config = config,
		chats = {},
		posts = {},
		runEnded = runEnded,
		closeServer = function()
			const close = bindToClose
			assert(close ~= nil, "the module must hear the server closing")
			close()
		end,
		shutdownPending = false,
		quiet = {},
		loading = {},
	}
	return harness
end

const function tower(
	total: number,
	marks: { [number]: string }?,
	minimumTime: number?
): Support.Fakes
	const checkpoints: { Support.Fakes } = {}
	for index = 1, total do
		checkpoints[index] = {
			GetAttribute = function(_self: unknown, name: string): string?
				return if name == "FarMessage" and marks ~= nil then marks[index] else nil
			end,
		}
	end
	return { checkpoints = checkpoints, checkpointCount = total, minimumTime = minimumTime or 0 }
end

const function entry(difficulty: number, fields: Support.Fakes?): Support.Fakes
	const found: Support.Fakes =
		{ name = "Tower of Testing", difficulty = difficulty, area = "Ring1" }
	if fields ~= nil then
		for key, value in fields do
			found[key] = value
		end
	end
	return found
end

const function run(passed: number, total: number, fields: Support.Fakes?): Support.Fakes
	const found: Support.Fakes = {
		tower = "ToT",
		reason = "died",
		time = 83.45,
		mode = "Normal",
		checkpoints = passed,
		checkpointCount = total,
		boosted = false,
	}
	if fields ~= nil then
		for key, value in fields do
			found[key] = value
		end
	end
	return found
end

const CATASTROPHIC = 11.5
const HORRIFIC = 12.2

const function farWord(
	harness: Harness,
	ranRun: Support.Fakes,
	ranTower: Support.Fakes,
	ranEntry: Support.Fakes
): string?
	const values = harness.module.compose(harness.config, ranRun, ranTower, ranEntry, "kiel")
	return if values ~= nil then values.Far else nil
end

test("a share of the checkpoints reaches each level", function()
	const h = load()
	const tenCheckpoints = tower(10)
	assert(farWord(h, run(6, 10), tenCheckpoints, entry(HORRIFIC)) == nil, "60% is not far")
	assert(farWord(h, run(7, 10), tenCheckpoints, entry(HORRIFIC)) == "far", "70% is far")
	assert(farWord(h, run(8, 10), tenCheckpoints, entry(HORRIFIC)) == "far", "and stays far")
	assert(farWord(h, run(9, 10), tenCheckpoints, entry(HORRIFIC)) == "VERY far", "90% is VERY far")
	assert(
		farWord(h, run(10, 10), tenCheckpoints, entry(CATASTROPHIC)) == "far",
		"Catastrophic has no VERY far"
	)
	assert(farWord(h, run(0, 0), tower(0), entry(HORRIFIC)) == nil, "no checkpoints, no far")
end)

test("every placeholder is filled, and both shipped messages use only those", function()
	const h = load()
	const values = h.module.compose(h.config, run(9, 10), tower(10), entry(HORRIFIC), "kiel")
	assert(values ~= nil, "a run 90% up a Horrific tower is far")
	const emoji = Difficulty.getInfo("Horrific").emoji or ""
	const filled = Support.formatting.fill(
		"{Player} {Action} {Far} in {Tower} ({TowerName}, {Difficulty} {DifficultyEmoji}) after {Time}: {Progress}, {Checkpoint}",
		values
	)
	assert(
		filled
			== `kiel died VERY far in ToT (Tower of Testing, Horrific {emoji}) after 1:23.45: 90%, 9/10`,
		filled
	)
	for _, template in { h.config.chatMessage, h.config.discordMessage } do
		const shipped = Support.formatting.fill(template, values)
		assert(string.find(shipped, "{", 1, true) == nil, `a placeholder nothing fills: {shipped}`)
	end
end)

test("a tower's set beats its type's, which beats its difficulty's", function()
	const h = load()
	const tenCheckpoints = tower(10)
	assert(
		farWord(h, run(7, 10), tenCheckpoints, entry(HORRIFIC, { type = "Citadel" }))
			== "pretty far",
		"a Horrific citadel uses the Citadel set"
	)
	assert(
		farWord(h, run(10, 10), tenCheckpoints, entry(2.5, { type = "Citadel" })) == nil,
		"but an easy citadel posts nothing: a type's set only replaces a difficulty's"
	)
	assert(
		farWord(
			h,
			run(2, 10),
			tenCheckpoints,
			entry(HORRIFIC, { type = "Citadel", farMessages = "Impossibly Long" })
		) == "slightly far",
		"a tower's own set beats its type's"
	)
	assert(
		farWord(h, run(10, 10), tenCheckpoints, entry(5, { farMessages = "Catastrophic" })) == "far",
		"and posts even below every difficulty listed"
	)
	assert(
		farWord(h, run(10, 10), tenCheckpoints, entry(HORRIFIC, { farMessages = "None" })) == nil,
		'"None" turns a tower off'
	)
	assert(
		farWord(h, run(10, 10), tenCheckpoints, entry(10.5)) == nil,
		"Terrifying is below every difficulty listed"
	)
end)

test("marked checkpoints replace the shares", function()
	const h = load()
	const marked = tower(10, { [3] = "far", [5] = "VERY far" })
	assert(farWord(h, run(2, 10), marked, entry(HORRIFIC)) == nil, "before the first mark")
	assert(farWord(h, run(3, 10), marked, entry(HORRIFIC)) == "far", "passing a mark reaches it")
	assert(farWord(h, run(6, 10), marked, entry(HORRIFIC)) == "VERY far", "the furthest mark wins")
	const onlyVeryFar = tower(10, { [8] = "VERY far" })
	assert(
		farWord(h, run(7, 10), onlyVeryFar, entry(HORRIFIC)) == nil,
		"a level nobody marked is never reached, whatever the share"
	)
end)

test("only the runs and endings Config asks for post", function()
	const h = load()
	const tenCheckpoints = tower(10)
	assert(
		farWord(h, run(9, 10, { reason = "practice" }), tenCheckpoints, entry(HORRIFIC))
			== "VERY far",
		"switching to Practice is an ending"
	)
	const switched = h.module.compose(
		h.config,
		run(9, 10, { reason = "allJumps" }),
		tenCheckpoints,
		entry(HORRIFIC),
		"kiel"
	)
	assert(
		switched ~= nil and switched.Action == "all-jumped",
		"switching a Normal run to All Jumps is all-jumped"
	)
	assert(
		farWord(h, run(9, 10, { reason = "normal" }), tenCheckpoints, entry(HORRIFIC)) == nil,
		'a blank action word ("") sends nothing'
	)
	assert(
		farWord(h, run(9, 10, { mode = "Practice" }), tenCheckpoints, entry(HORRIFIC)) == nil,
		"a Practice run never posts"
	)
	assert(
		farWord(h, run(9, 10, { mode = "AllJumps" }), tenCheckpoints, entry(HORRIFIC)) == nil,
		"an All Jumps run posts only when asked"
	)
	h.config.allJumpsRuns = true
	assert(
		farWord(h, run(9, 10, { mode = "AllJumps" }), tenCheckpoints, entry(HORRIFIC)) == "VERY far",
		"and then does"
	)
	h.config.boostedRuns = false
	assert(
		farWord(h, run(9, 10, { boosted = true }), tenCheckpoints, entry(HORRIFIC)) == nil,
		"a boosted run posts only while boostedRuns is on"
	)
end)

test("a run faster than the minimum time allows posts nothing", function()
	const h = load()
	const timed = tower(10, nil, 100)
	assert(
		farWord(h, run(7, 10, { time = 50 }), timed, entry(HORRIFIC)) == nil,
		"70% of a 100s tower in 50s is not a climb"
	)
	assert(farWord(h, run(7, 10, { time = 80 }), timed, entry(HORRIFIC)) == "far", "80s is")
end)

test("the shipped Config holds together, and a broken one is named", function()
	const h = load()
	const problems = h.module.problems(h.config)
	assert(
		#problems == 0,
		`the shipped far messages have problems: {table.concat(problems, " | ")}`
	)

	h.config.byDifficulty = table.clone(h.config.byDifficulty)
	h.config.byDifficulty.Hardest = "Missing"
	h.config.sets = table.clone(h.config.sets)
	h.config.sets.Broken =
		{ { word = "far", at = 0.9 }, { word = "", at = 0.5 }, { word = "x", at = 1.5 } }
	const text = table.concat(h.module.problems(h.config), "\n")
	assert(string.find(text, '"Hardest", which is not a difficulty', 1, true) ~= nil, text)
	assert(string.find(text, 'names the set "Missing"', 1, true) ~= nil, text)
	assert(string.find(text, "has a level with no word", 1, true) ~= nil, text)
	assert(string.find(text, '"" is at 0.5', 1, true) ~= nil, "a level below the one before")
	assert(string.find(text, '"x" is at 1.5', 1, true) ~= nil, "a level past the top")
end)

test("far runs are said in chat, and on Discord once asked, but not as a server closes", function()
	const h = load(
		{ ToT = tower(10), FaI = tower(10) },
		{ ToT = entry(HORRIFIC), FaI = entry(HORRIFIC, { name = "Fire & Ice" }) }
	)
	h.module.start()
	const function ended(name: string, ranRun: Support.Loaded)
		h.runEnded:Fire({ Name = name, DisplayName = name }, ranRun)
	end

	ended("kiel", run(10, 10))
	assert(#h.chats == 1 and #h.posts == 0, "in chat by default, and on Discord once asked")
	const horrific = Difficulty.getInfo("Horrific")
	const chat = h.chats[1]
	assert(chat.message == "[SERVER]: kiel died VERY far in ToT after 1:23.45", chat.message)
	assert((chat.color :: Color3):ToHex() == horrific.color:ToHex(), "in the difficulty's colour")
	assert(horrific.fancyFont, "Horrific wins use the fancy font")
	assert(chat.fancy == false, "but a far line keeps the plain one: it is progress, not a win")
	ended("kiel", run(10, 10))
	assert(#h.chats == 2, "the next far run is said too: only the minimum time paces them")
	ended("guest", run(3, 10))
	assert(#h.chats == 2, "a run that never got far says nothing")

	h.shutdownPending = true
	ended("guest", run(10, 10, { reason = "quit" }))
	assert(#h.chats == 2, "a quit during a shutdown says nothing")
	h.shutdownPending = false
	h.closeServer()
	ended("guest", run(10, 10, { reason = "quit" }))
	assert(#h.chats == 2, "nor does one while the server closes")

	h.config.discord = true
	ended("guest", run(10, 10))
	assert(#h.chats == 3 and #h.posts == 1, "though a death does, in both once Discord is on")
	assert(h.posts[1].secret == "FAR_WEBHOOK", "to the far webhook")
	assert(
		string.find(h.posts[1].content, "**guest** died VERY far", 1, true) ~= nil,
		h.posts[1].content
	)

	h.config.chatMessage = "{Player} {Action} {Far} in {TowerName}"
	h.config.discordMessage = "{TowerName}"
	ended("third", run(10, 10, { tower = "FaI" }))
	assert(
		h.chats[4].message == "[SERVER]: third died VERY far in Fire &amp; Ice",
		"chat is rich text, so what fills it is escaped: " .. h.chats[4].message
	)
	assert(h.posts[2].content == "Fire & Ice", "and Discord's is not: " .. h.posts[2].content)

	h.config.chat = false
	ended("fourth", run(10, 10))
	assert(#h.chats == 4 and #h.posts == 3, "each half turns off on its own")
	h.config.discord = false
	ended("fifth", run(10, 10))
	assert(#h.chats == 4 and #h.posts == 3, "and with both off nothing is said")
end)

test("a player with Disable Progress Message on has no far messages", function()
	const h = load({ ToT = tower(10) }, { ToT = entry(HORRIFIC) })
	h.config.discord = true
	h.module.start()
	const function ended(name: string)
		h.runEnded:Fire({ Name = name, DisplayName = name }, run(10, 10))
	end

	h.quiet.kiel = true
	ended("kiel")
	assert(#h.chats == 0 and #h.posts == 0, "not in chat, and not on Discord")
	h.loading.guest = true
	ended("guest")
	assert(#h.chats == 0 and #h.posts == 0, "and a save not loaded yet is taken as asking")
	ended("other")
	assert(#h.chats == 1 and #h.posts == 1, "while everyone else's still go out")
end)

for _, message in failures do
	print("FAIL " .. message)
end
assert(#failures == 0, `{#failures}/{count} far message regressions failed`)
print(`PASS {count} far message regressions`)

return nil
