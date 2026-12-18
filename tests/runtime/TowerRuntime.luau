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

test("a difficulty's decimal names the band the chart gives it", function()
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

	const chart = {
		{ from = 0, to = 0, name = "Baseline" },
		{ from = 1, to = 11, name = "Bottom" },
		{ from = 12, to = 22, name = "Bottom-Low" },
		{ from = 23, to = 33, name = "Low" },
		{ from = 34, to = 44, name = "Low-Mid" },
		{ from = 45, to = 55, name = "Mid" },
		{ from = 56, to = 66, name = "Mid-High" },
		{ from = 67, to = 77, name = "High" },
		{ from = 78, to = 88, name = "High-Peak" },
		{ from = 89, to = 99, name = "Peak" },
	}

	const function bandOf(value: number): string
		return (string.match(Difficulty.getRichText(value), ">([%a%-]+)</font>")) or "?"
	end

	for _, band in chart do
		for hundredths = band.from, band.to do
			const value = 9 + hundredths / 100
			const got = bandOf(value)
			if got ~= band.name then
				error(`{string.format("%.2f", value)} reads as {got}, not {band.name}`)
			end
		end
	end

	if bandOf(9.3) ~= "Low" then
		error(`9.3 reads as {bandOf(9.3)}, not Low`)
	end
	if bandOf(9.05) ~= "Bottom" then
		error(`9.05 reads as {bandOf(9.05)}, not Bottom`)
	end

	const function shownAs(value: number): string
		return (string.match(Difficulty.getRichText(value), "%[([^%]]+)%]")) or "?"
	end

	for _, value in { 9, 9.3, 9.05, 8.37, 9.375, 9.999, 1.5, 11.36 } do
		if shownAs(value) ~= tostring(value) then
			error(`{value} is shown as {shownAs(value)}, not as it was written`)
		end
	end

	if Difficulty.getName(9.999) ~= "Extreme" then
		error(`9.999 is rating {Difficulty.getName(9.999)}, not Extreme -- it carried`)
	end
	if bandOf(9.999) ~= "Peak" then
		error(`9.999 reads as {bandOf(9.999)}, not Peak`)
	end
end)

type Hit = {
	Position: Vector3,
	Size: Vector3,
	IsDescendantOf: (self: Hit, ancestor: unknown) -> boolean,
}

type TouchHarness = {
	calls: number,
	waits: number,
	failNext: boolean,
	onWait: (() -> ())?,
	lastHit: Hit?,
	touchFrom: (position: Vector3) -> (),
	releaseDebounce: () -> (),
}

const function makeTouchHarness(): TouchHarness
	const Vector3 = Support.engine.Vector3
	const hitSignal = Support.signal()
	const pending: { () -> () } = {}
	const character = {}
	const player = { Name = "Tester", UserId = 1, Character = character }
	local harness: TouchHarness
	const touch = Support.load("src/Shared/Towers/Touch.luau", {
		["@Shared/Accounts/PlayerCharacter"] = {
			getPlayerFromPart = function()
				return player
			end,
			isAlive = function(): boolean
				return true
			end,
		},
		["@Config/Project"] = { timings = { touchDebounce = 0.1 } },
	}, {}, {
		task = {
			delay = function(_seconds: number, callback: () -> ())
				table.insert(pending, callback)
			end,
			wait = function()
				harness.waits += 1
				const onWait = harness.onWait
				if onWait ~= nil then
					onWait()
				end
			end,
		},
	})
	const pad = {
		CFrame = Support.engine.CFrame.new(0, 0, 0),
		Size = Vector3.new(4, 1, 4),
		Touched = hitSignal,
	}
	const built: TouchHarness = {
		calls = 0,
		waits = 0,
		failNext = false,
		touchFrom = function(position: Vector3)
			const hit: Hit = {
				Position = position,
				Size = Vector3.new(1, 2, 1),
				IsDescendantOf = function(_self: Hit, ancestor: unknown): boolean
					return ancestor == character
				end,
			}
			harness.lastHit = hit
			hitSignal:Fire(hit)
		end,
		releaseDebounce = function()
			for _, callback in pending do
				callback()
			end
			table.clear(pending)
		end,
	}
	harness = built
	touch.registerPlayerTouch(pad, function()
		harness.calls += 1
		if harness.failNext then
			harness.failNext = false
			error("temporary handler failure")
		end
	end)
	return harness
end

test("touch callbacks recover after an exception", function()
	const harness = makeTouchHarness()
	const onPad = Support.engine.Vector3.new(0, 1.5, 0)
	harness.failNext = true
	harness.touchFrom(onPad)
	harness.releaseDebounce()
	harness.touchFrom(onPad)
	assert(harness.calls == 2, "a failed callback must not permanently disable a portal")
end)

test("a touch counts only from within reach of the part", function()
	const Vector3 = Support.engine.Vector3

	const onPad = makeTouchHarness()
	onPad.touchFrom(Vector3.new(0, 1.5, 0))
	assert(onPad.calls == 1 and onPad.waits == 0, "standing on the pad counts at once")

	const besideIt = makeTouchHarness()
	besideIt.touchFrom(Vector3.new(6, 0, 0))
	assert(besideIt.calls == 1, "a limb a few studs off the edge, as the server sees it, counts")

	const fromAfar = makeTouchHarness()
	fromAfar.touchFrom(Vector3.new(500, 0, 0))
	assert(fromAfar.calls == 0, "a touch from across the map is not a touch")
	assert(fromAfar.waits == 1, "and is looked at once more before it is dropped")

	const catchingUp = makeTouchHarness()
	catchingUp.onWait = function()
		const hit = assert(catchingUp.lastHit, "a touch was sent")
		hit.Position = Vector3.new(0, 1.5, 0)
	end
	catchingUp.touchFrom(Vector3.new(0, 40, 0))
	assert(catchingUp.calls == 1, "a fast landing the server sees late still counts")

	const notANumber = makeTouchHarness()
	notANumber.touchFrom(Vector3.new(0 / 0, 0, 0))
	assert(notANumber.calls == 0, "a touch from nowhere at all does not count")
end)

type FiredEvent = { name: string, args: { Support.Loaded } }

const function eventsStub(fired: { FiredEvent })
	const function signal(name: string)
		return {
			Fire = function(_self: unknown, ...: Support.Loaded)
				table.insert(fired, { name = name, args = { ... } })
			end,
		}
	end
	return { towerWon = signal("towerWon"), rushWon = signal("rushWon") }
end

const currentTowerTime = Support.load("src/Server/Accounts/SessionStore.luau", {
	["@Shared/Towers/TowerTypes"] = {},
}, {}).currentTowerTime

type RushSession = {
	player: { Name: string },
	currentTower: string,
	currentTowerRush: string,
	currentTowerRushIndex: number,
	currentTowerRushSplitTime: number,
	towerTimer: number,
	loadId: number,
	mode: string,
	boostItemUsed: boolean,
	boostItemNames: { [string]: string },
	modifiers: { string },
}

type RushWin = { name: string, time: number, boosted: boolean, allJumps: boolean }

type RushRecords = {
	loads: number,
	teleports: number,
	rushWins: { RushWin },
	events: { FiredEvent },
	personalBests: { string },
}

type Hook = (reset: () -> (), session: RushSession) -> ()

const function makeRushHarness(
	finalTower: boolean,
	onBadge: Hook?,
	onAnnouncement: Hook?,
	missingDefinition: boolean?
): (Support.Loaded, RushSession, RushRecords)
	const player = { Name = "Tester" }
	const session: RushSession = {
		player = player,
		currentTower = "First",
		currentTowerRush = "Rush",
		currentTowerRushIndex = 1,
		currentTowerRushSplitTime = 0,
		towerTimer = 30,
		loadId = 3,
		mode = "AllJumps",
		boostItemUsed = true,
		boostItemNames = { Coil = "Coil" },
		modifiers = {},
	}
	const records: RushRecords =
		{ loads = 0, teleports = 0, rushWins = {}, events = {}, personalBests = {} }
	const rush = { towers = if finalTower then { "First" } else { "First", "Second" } }
	const tower = { folder = { Name = "First" }, ajBadgeId = 1, badgeId = 1, towerPoints = 1 }
	const function reset()
		session.loadId += 1
		session.currentTowerRush = ""
		session.currentTowerRushIndex = 0
		session.currentTowerRushSplitTime = 0
		session.currentTower = ""
		session.mode = "Normal"
		session.boostItemUsed = false
	end
	const module = Support.load("src/Server/Towers/TowerRush.luau", {
		["@Shared/Formatting"] = Support.formatting,
		["@Shared/Modifiers/ModifierRules"] = Support.modifierRules(),
		["@Server/Announcements/AnnouncementsService"] = {
			winAnnouncement = function()
				if onAnnouncement ~= nil then
					onAnnouncement(reset, session)
				end
			end,
		},
		["@Server/Towers/Badges"] = {
			award = function()
				if onBadge ~= nil then
					onBadge(reset, session)
				end
			end,
			awardAsync = function()
				if onBadge ~= nil then
					onBadge(reset, session)
				end
				return true
			end,
		},
		["@ServerNetwork/BlinkServer"] = {
			UpdateTowerRush = { Fire = function() end },
			ClientNotification = { Fire = function() end },
		},
		["@Shared/ConfigTypes"] = {},
		["@Shared/Towers/TowerTypes"] = {},
		["@Shared/Towers/Difficulty"] = {
			getTower = function(): Support.Fakes?
				if missingDefinition == true then
					return nil
				end
				return { name = "Rush", difficulty = "Easy", badgeId = 0 }
			end,
			getName = function(value: unknown): unknown
				return value
			end,
		},
		["@Config/Messages"] = { towers = {} },
		["@Server/Accounts/PlayerState"] = {
			teleportToWinroomAsync = function()
				records.teleports += 1
			end,
			updatePlayerInfoStats = function() end,
		},
		["@Server/Accounts/Progress"] = {
			recordTowerWinAsync = function() end,
			incrementAllJumpsAsync = function() end,
			incrementTowersAsync = function() end,
			incrementRushAttemptAsync = function() end,
			recordRushWinAsync = function(
				_player: unknown,
				name: string,
				time: number,
				boosted: boolean,
				allJumps: boolean
			)
				table.insert(
					records.rushWins,
					{ name = name, time = time, boosted = boosted, allJumps = allJumps }
				)
			end,
		},
		["@Server/Accounts/SessionStore"] = {
			get = function()
				return session
			end,
			update = function(_player: unknown, patch: Support.Fakes)
				const fields = (session :: unknown) :: Support.Fakes
				for key, value in patch do
					fields[key] = value
				end
			end,
			currentTowerTime = currentTowerTime,
		},
		["@Server/Towers/TowerRegistry"] = {
			get = function()
				return tower
			end,
			loadForPlayerAsync = function()
				records.loads += 1
			end,
		},
		["@Config/Towers"] = { rushes = { Rush = rush } },
		["@Server/Towers/TowerTools"] = { giveTowerTools = function() end },
		["@Server/Events"] = eventsStub(records.events),
		["@Server/Towers/PersonalBests"] = {
			report = function(_player: unknown, name: string): boolean
				table.insert(records.personalBests, name)
				return true
			end,
		},
		["@Server/Leaderboards/LeaderboardsService"] = { recordBest = function() end },
	}, {})
	return module, session, records
end

test("a session reset where a badge is awarded cannot advance a cancelled rush", function()
	const rush, session, records = makeRushHarness(false, function(reset)
		reset()
	end)
	rush.advanceTowerRushAsync(session)
	assert(records.loads == 0, "old badge continuation loaded a tower after the run ended")
	assert(session.currentTowerRushIndex == 0, "old badge continuation changed the reset session")
end)

test("completed rush records the accepted run after announcement yields", function()
	const rush, session, records = makeRushHarness(true, nil, function(reset)
		reset()
	end)
	rush.advanceTowerRushAsync(session)
	assert(#records.rushWins == 1, "the accepted completion must still be saved")
	const win = records.rushWins[1]
	assert(
		win.allJumps and win.boosted,
		"a yield changed the saved completion mode or boost status"
	)
	assert(
		records.teleports == 0,
		"old announcement continuation moved the replacement run to the winroom"
	)
end)

test("uncancelled rush advances and final rush still reaches its winroom", function()
	const rush, session, records = makeRushHarness(false)
	rush.advanceTowerRushAsync(session)
	assert(
		records.loads == 1 and session.currentTowerRushIndex == 2,
		"a rush with towers left loads the next one"
	)
	const finalRush, finalSession, finalRecords = makeRushHarness(true)
	finalRush.advanceTowerRushAsync(finalSession)
	assert(
		finalRecords.teleports == 1 and #finalRecords.rushWins == 1,
		"the last tower saves the rush and sends the player to its winroom"
	)
	assert(
		table.concat(finalRecords.personalBests, ",") == "First,Rush",
		"the last tower's split and the whole rush are each compared with a best"
	)
	for _, event in finalRecords.events do
		assert(event.args[2].personalBest == true, `{event.name} says whether it set a best`)
	end
end)

test("an unknown rush definition cannot complete", function()
	const rush, session, records = makeRushHarness(true, nil, nil, true)
	rush.advanceTowerRushAsync(session)
	assert(
		#records.rushWins == 0 and records.teleports == 0,
		"a rush Config no longer describes is neither saved nor sent to a winroom"
	)
end)

type FakePad = {
	AddTag: (self: unknown, tag: string) -> (),
	Name: string,
	IsA: (self: unknown, class: string) -> boolean,
	SetAttribute: () -> (),
	isAlternate: boolean?,
}

test("rush minimum time uses the current tower split", function()
	local touchCallback: (player: unknown) -> () = function(_player: unknown) end
	local alternateCallback: (player: unknown) -> () = function(_player: unknown) end
	const ratingCalls: { { run: Support.Loaded, towerId: string } } = {}
	local resetDuringAnnouncement = false
	local kicks = 0
	local reports = 0
	local advances = 0
	local failAdvance = false
	const fired: { FiredEvent } = {}
	const notified: { string } = {}
	const ticketMultipliers: { number } = {}
	const modifiersConfig = table.clone(Support.modifiersConfig)
	modifiersConfig.list = table.clone(Support.modifiersConfig.list)
	table.insert(
		modifiersConfig.list,
		{ key = "Uncounted", name = "Uncounted", description = "", counts = false }
	)
	const session = {
		player = { Name = "Tester" },
		currentTower = "Second",
		currentTowerRush = "Rush",
		currentTowerRushSplitTime = 100,
		towerTimer = 101,
		mode = "Normal",
		currentCheckpoint = 1,
		touchEventBusy = false,
		isLoadingTower = false,
		boostItemUsed = false,
		modifiers = {},
		debugItemUsed = false,
	}
	const winRules = Support.load("src/Server/Towers/WinRules.luau", {
		["@Config/Messages"] = Support.messages,
		["@Config/Towers"] = { rushes = { NoBoostRush = { noBoosts = true } } },
		["@Shared/Modifiers/ModifierRules"] = Support.modifierRules(modifiersConfig),
		["@Shared/Towers/TowerTypes"] = {},
	}, {})
	assert(not winRules.winningDisabled(session), "a normal run starts with winning enabled")
	session.mode = "Practice"
	assert(winRules.winningDisabled(session), "practice disables winning")
	session.mode = "Normal"

	session.boostItemUsed = true
	assert(not winRules.winningDisabled(session), "a boost is allowed in an unrestricted run")
	session.currentTowerRush = "NoBoostRush"
	assert(winRules.winningDisabled(session), "boosting disables winning in a no-boost rush")
	session.currentTowerRush = "Rush"
	session.towerBansBoosts = true
	assert(winRules.winningDisabled(session), "boosting also disables winning in a no-boost tower")
	session.boostItemUsed = false
	assert(not winRules.winningDisabled(session), "the boost ban alone does not disable winning")
	session.towerBansBoosts = false

	session.modifiers = { "Uncounted" }
	assert(winRules.winningDisabled(session), "non-counting modifiers disable winning")
	session.modifiers = {}
	session.debugItemUsed = true
	assert(winRules.winningDisabled(session), "using a debug tool disables winning")
	session.debugItemUsed = false

	const winpad: FakePad = {
		AddTag = function(_, tag)
			assert(tag == Support.tags.winpad, "the client recognizes every registered winpad")
		end,
		Name = "WinPad",
		IsA = function(_self: unknown, class: string): boolean
			return class == "BasePart"
		end,
		SetAttribute = function() end,
	}
	const tower = {
		badgeId = 0,
		minimumTime = 10,
		checkpointCount = 1,
		name = "Second",
		difficulty = "Easy",
		endings = {},
		folder = {
			QueryDescendants = function(_self: unknown, selector: string)
				assert(selector == "BasePart#WinPad", "only winpad parts register")
				const alternate = table.clone(winpad)
				alternate.isAlternate = true
				return { winpad, alternate }
			end,
		},
	}
	const module = Support.load("src/Server/Towers/Winpads.luau", {
		["@Shared/Tags"] = Support.tags,
		["@Shared/Formatting"] = Support.formatting,
		["@Shared/Modifiers/ModifierRules"] = Support.modifierRules(modifiersConfig),
		["@Server/Announcements/AnnouncementsService"] = {
			winAnnouncement = function()
				assert(#ratingCalls > 0, "rating must be recorded before announcements can yield")
				if resetDuringAnnouncement then
					session.mode = "AllJumps"
					session.boostItemUsed = true
					session.debugItemUsed = true
				end
			end,
			antiCheatKick = function()
				kicks += 1
				return true
			end,
		},
		["@Server/Towers/AntiCheatLog"] = {
			enabled = function()
				return true
			end,
			reportAsync = function()
				reports += 1
			end,
		},
		["@Server/Towers/Attributes"] = {
			getString = function(instance: FakePad, name: string): string?
				if name == "EndingID" and instance.isAlternate == true then
					return "Alternate"
				end
				return nil
			end,
			getInt = function()
				return nil
			end,
			getBoolean = function()
				return nil
			end,
		},
		["@Server/Towers/Badges"] = {},
		["@Server/Accounts/PlayerState"] = { teleportToWinroomAsync = function() end },
		["@Server/Accounts/Progress"] = {
			recordTowerWinAsync = function() end,
			incrementTowersAsync = function() end,
		},
		["@Server/Accounts/EloAwards"] = {
			recordCompletion = function(run: Support.Fakes, towerId: string)
				table.insert(ratingCalls, { run = table.clone(run), towerId = towerId })
			end,
		},
		["@Shared/Instances"] = {
			waitForChildAsync = function()
				return {
					Clone = function()
						return {}
					end,
				}
			end,
		},
		["@Server/Accounts/SessionStore"] = {
			get = function()
				return session
			end,
			setTouchBusy = function(_player: unknown, value: boolean)
				session.touchEventBusy = value
			end,
			currentTowerTime = currentTowerTime,
		},
		["@Server/Shop/Tickets"] = {
			awardTickets = function(_player: unknown, _tower: unknown, multiplier: number)
				table.insert(ticketMultipliers, multiplier)
			end,
		},
		["@Shared/Towers/Touch"] = {
			registerPlayerTouch = function(part: FakePad, callback: (player: unknown) -> ())
				if part.isAlternate == true then
					alternateCallback = callback
				else
					touchCallback = callback
				end
			end,
		},
		["@Server/Towers/TowerRegistry"] = {
			forEach = function(callback: (string, unknown) -> ())
				callback("Second", tower)
			end,
		},
		["@Server/Towers/TowerRush"] = {
			advanceTowerRushAsync = function()
				if failAdvance then
					error("temporary completion failure")
				end
				advances += 1
			end,
		},
		["@Server/Towers/WinRules"] = winRules,
		["@Server/Towers/TowerTools"] = { giveTowerTools = function() end },
		["@Shared/Towers/TowerTypes"] = {},
		["@Server/Events"] = eventsStub(fired),
		["@ServerNetwork/BlinkServer"] = {
			ClientNotification = {
				Fire = function(_player: unknown, message: string)
					table.insert(notified, message)
				end,
			},
		},
		["@Server/Towers/PersonalBests"] = {
			report = function()
				return true
			end,
		},
		["@Server/Leaderboards/LeaderboardsService"] = { recordBest = function() end },
		["@Config/Messages"] = Support.messages,
	}, { ReplicatedStorage = {}, ServerStorage = {} }, {
		task = {
			wait = function() end,
			spawn = function(callback: (...unknown) -> (), ...: unknown)
				callback(...)
			end,
		},
	})
	module.start()
	touchCallback("Tester")
	assert(
		kicks == 1 and reports == 1 and advances == 0,
		"elapsed time from a previous tower bypassed the current minimum"
	)

	session.towerTimer = 110
	touchCallback("Tester")
	assert(
		kicks == 2 and reports == 2 and advances == 0,
		"the last checkpoint must be required, including when it is the only one"
	)
	assert(#ratingCalls == 0, "invalid wins must not award rating")

	session.currentCheckpoint = 2
	touchCallback("Tester")
	assert(
		kicks == 2 and reports == 2 and advances == 1,
		"a valid current-tower split must be accepted and must not be reported"
	)
	assert(
		#ratingCalls == 1 and ratingCalls[1].towerId == "Second",
		"rush must credit only its current tower"
	)
	failAdvance = true
	pcall(function()
		touchCallback("Tester")
	end)
	assert(not session.touchEventBusy, "completion failure must not lock all future tower touches")
	failAdvance = false
	const beforeAlternate = #ratingCalls
	alternateCallback("Tester")
	assert(#ratingCalls == beforeAlternate, "alternate rush ending must not award rating")
	session.currentTowerRush = ""
	alternateCallback("Tester")
	assert(#ratingCalls == beforeAlternate, "alternate normal ending must not award rating")
	resetDuringAnnouncement = true
	touchCallback("Tester")
	const accepted = ratingCalls[#ratingCalls]
	assert(
		accepted.run.mode == "Normal"
			and not accepted.run.boostItemUsed
			and not accepted.run.debugItemUsed,
		"rating eligibility changed after a completion yield"
	)
	assert(session.boostItemUsed, "test must exercise mutation during announcement")
	const win = fired[#fired]
	assert(
		win.name == "towerWon" and win.args[2].personalBest == true,
		"a win says whether it set the player's best"
	)

	resetDuringAnnouncement = false
	session.currentTowerRush = ""
	session.mode = "Normal"
	session.boostItemUsed = false
	session.debugItemUsed = true
	session.currentCheckpoint = 1
	session.towerTimer = 0
	const winsBefore = #fired
	touchCallback("Tester")
	assert(#fired == winsBefore, "a debug run must not count as a win")
	assert(
		notified[#notified] == Support.messages.towers.debugRun,
		"a debug run must say why it earned nothing"
	)
	assert(kicks == 2, "a debug run skips the checks rather than failing them")

	session.debugItemUsed = false
	session.currentCheckpoint = 2
	session.towerTimer = 110
	session.modifiers = { "SpinnyCamera", "NoStopping" }
	const before = #fired
	touchCallback("Tester")
	const won = fired[#fired]
	assert(#fired == before + 1 and won.name == "towerWon", "a win with modifiers is a win")
	assert(
		table.concat(won.args[2].modifiers, ",") == "SpinnyCamera,NoStopping",
		"and names the set it was won with"
	)
	assert(
		math.abs(ticketMultipliers[#ticketMultipliers] - 1.875) < 1e-9,
		"paid at the set's ticket multiplier"
	)

	session.modifiers = { "Uncounted" }
	touchCallback("Tester")
	assert(#fired == before + 1, "a win with a modifier that does not count is no win")
	assert(
		string.find(notified[#notified], "Uncounted", 1, true) ~= nil,
		"and says which modifier it was"
	)
	assert(kicks == 2, "an uncounted run still passes the checks")
end)

test("a client-object reset keeps the tower checkpoints reached", function()
	const SessionStore = Support.load("src/Server/Accounts/SessionStore.luau", {
		["@Shared/Towers/TowerTypes"] = {},
	}, {})
	const player = {}
	const session = {
		currentTower = "",
		currentCheckpoint = 0,
		towerTimer = 0,
		boostItemNames = {},
		boostItemUsed = false,
		modifiers = {},
		debugItemUsed = false,
		isLoadingTower = false,
		loadId = 0,
	}
	SessionStore.add(player, session)
	const function reach(times: number)
		for _ = 1, times do
			SessionStore.advanceCheckpoint(player)
		end
	end

	SessionStore.setTower(player, "Tower", true)
	assert(session.currentCheckpoint == 1, "a new run starts at the first checkpoint")
	reach(4)

	SessionStore.setTower(player, "Tower", false, true)
	assert(session.currentCheckpoint == 5, "Reset COs keeps the four reached")

	SessionStore.setTower(player, "Tower", false)
	assert(session.currentCheckpoint == 1, "a rush restarting its tower starts it over")

	reach(4)
	SessionStore.setTower(player, "Other", false, true)
	assert(session.currentCheckpoint == 1, "another tower's checkpoints are its own")
end)

test("the tower timer waits for the client to be ready", function()
	const SessionStore = Support.load("src/Server/Accounts/SessionStore.luau", {
		["@Shared/Towers/TowerTypes"] = {},
	}, {})
	const player = {}
	const session = {
		currentTower = "",
		currentCheckpoint = 0,
		towerTimer = 0,
		gameTimer = 0,
		boostItemNames = {},
		boostItemUsed = false,
		modifiers = {},
		debugItemUsed = false,
		isLoadingTower = false,
		awaitingReady = false,
		loadId = 0,
	}
	SessionStore.add(player, session)

	const loadId = SessionStore.setTower(player, "Tower", true) :: number
	SessionStore.incrementTimers(5)
	assert(session.towerTimer == 0, "five seconds of loading cost the run nothing")
	assert(session.gameTimer == 5, "the time in the game still counts")

	assert(not SessionStore.markReady(player, loadId - 1), "an older load's ready starts nothing")
	assert(SessionStore.markReady(player, loadId), "this load's ready starts the run")
	assert(not SessionStore.markReady(player, loadId), "and only once")
	SessionStore.incrementTimers(2)
	assert(session.towerTimer == 2, "the timer runs from then")

	const nextLoad = SessionStore.setTower(player, "Next", false) :: number
	SessionStore.incrementTimers(3)
	assert(session.towerTimer == 2, "the hand-off to the next tower is not timed")
	SessionStore.markReady(player, nextLoad)
	SessionStore.incrementTimers(1)
	assert(session.towerTimer == 3, "and the rush carries on from there")
end)

test("only a new personal best is announced", function()
	const players = {}
	const player: { Name: string, Parent: unknown } = { Name = "Tester", Parent = players }
	const sent: { { message: string, kind: string? } } = {}
	const red = Support.engine.Color3.fromRGB(255, 0, 0)
	const messages = table.clone(Support.messages) :: Support.Loaded
	messages.personalBests = table.clone(Support.messages.personalBests)
	const PersonalBests = Support.load("src/Server/Towers/PersonalBests.luau", {
		["@ServerNetwork/BlinkServer"] = {
			ClientNotification = {
				Fire = function(
					_player: unknown,
					message: string,
					_duration: number?,
					kind: string?
				)
					table.insert(sent, { message = message, kind = kind })
				end,
			},
		},
		["@Shared/Towers/Difficulty"] = {
			getTowerColors = function()
				return red
			end,
		},
		["@Shared/Formatting"] = Support.formatting,
		["@Config/Messages"] = messages,
		["@Shared/Towers/Time"] = Support.load("src/Shared/Towers/Time.luau", {}, {}),
	}, { Players = players })
	const run = `<font color="#{red:ToHex()}">ToA</font>`

	assert(PersonalBests.report(player, "ToA", false, 0, 75.5), "a first time is a best")
	assert(#sent == 0, "but is not announced: the win already said so")

	assert(PersonalBests.report(player, "ToA", false, 75.5, 70.25), "a faster time is a best")
	assert(
		sent[1].message == `New personal best on {run}: 1:10.25, 0:05.25 faster!`
			and sent[1].kind == "Award",
		"and is announced, saying by how much"
	)

	assert(
		not PersonalBests.report(player, "ToA", false, 70.25, 70.25),
		"a slower or boosted one is not"
	)
	assert(#sent == 1, "and says nothing")

	PersonalBests.report(player, "ToA", true, 99, 90)
	assert(
		string.find(sent[2].message, `{run} (All Jumps)`, 1, true) ~= nil,
		"All Jumps is its own best"
	)

	messages.personalBests.newBest = ""
	assert(PersonalBests.report(player, "ToA", false, 70.25, 60), "a best is still a best")
	assert(#sent == 2, "but a message set to nothing is not sent")
	messages.personalBests.newBest = Support.messages.personalBests.newBest

	player.Parent = nil
	PersonalBests.report(player, "ToA", false, 60, 50)
	assert(#sent == 2, "nor is anything sent to somebody who has left")

	player.Parent = players
	messages.personalBests = nil
	PersonalBests.report(player, "ToA", false, 50, 40)
	assert(#sent == 2, "and a Config from before personal bests sends nothing")
end)

test("the tower acronym shows its difficulty-colored details on hover", function()
	const difficultyColor = Support.engine.Color3.fromRGB(90, 130, 255)
	const outline = Support.engine.Color3.fromRGB(20, 30, 80)
	const label = {
		Text = "",
		Visible = false,
		TextColor3 = Support.engine.Color3.new(),
		TextStrokeColor3 = Support.engine.Color3.new(),
		MouseEnter = Support.signal(),
		MouseLeave = Support.signal(),
	}
	const hud = Support.load("src/Client/Towers/Hud/TowerHud.luau", {
		["@Shared/Towers/Difficulty"] = {
			getTower = function(acronym: string)
				return if acronym == "ETV6"
					then { name = "Example Tower", difficulty = 8.2 }
					else nil
			end,
			getName = function()
				return "Insane"
			end,
			getTowerColors = function()
				return difficultyColor
			end,
			shadeOf = function()
				return outline
			end,
		},
		["@Shared/Formatting"] = Support.formatting,
		["@Shared/Instances"] = {
			findLabel = function(_root: unknown, name: string)
				return if name == "TowerAcronym" then label else nil
			end,
			findGuiObject = function()
				return nil
			end,
			setOutlineColor = function(_target: unknown, color: Color3)
				label.TextStrokeColor3 = color
			end,
		},
		["@Config/Messages"] = Support.messages,
		["@Client/UI/Theme"] = {},
		["@Shared/Towers/Time"] = {},
		["@Packages/trove"] = { new = Support.trove },
	}, { TweenService = {} })
	const function text(): string
		return label.Text
	end

	hud.setup({})
	hud.setAcronym("ETV6")
	assert(label.Visible and text() == "ETV6", "the idle HUD shows the acronym")
	label.MouseEnter:Fire()
	assert(
		text() == "Example Tower - Insane (8.20)",
		"hover supplies the name and two-digit rating"
	)
	assert(
		label.TextColor3 == difficultyColor and label.TextStrokeColor3 == outline,
		"details use the difficulty colors"
	)
	label.MouseLeave:Fire()
	assert(text() == "ETV6", "leaving restores the acronym")
	label.MouseEnter:Fire()
	hud.setAcronym("")
	hud.setAcronym("Unknown")
	assert(text() == "Unknown", "leaving the tower clears its hover state")
	label.MouseEnter:Fire()
	assert(text() == "Unknown", "a missing catalog entry keeps its acronym")
	hud.destroy()
end)

for _, message in failures do
	print("FAIL " .. message)
end
assert(#failures == 0, `{#failures}/{count} tower runtime regressions failed`)
print(`PASS {count} tower runtime regressions`)

return nil
