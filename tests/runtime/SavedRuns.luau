const Support = require("./Support")

const CFrame = Support.engine.CFrame
const Vector3 = Support.engine.Vector3

type Signal = typeof(Support.signal())

type FakePlayer = { Name: string, UserId: number, Parent: unknown }

type Checkpoint = {
	towerName: string,
	CharacterCFrame: CFrame,
	CameraCFrame: CFrame,
	LinearVelocity: Vector3,
	AngularVelocity: Vector3,
	HumanoidState: string,
	objects: string?,
}

type Session = {
	player: FakePlayer,
	mode: string,
	currentTower: string,
	currentCheckpoint: number,
	towerTimer: number,
	currentTowerRush: string,
	currentTowerRushIndex: number,
	currentTowerRushSplitTime: number,
	boostItemUsed: boolean,
	boostItemNames: { [string]: string },
	modifiers: { string },
	debugItemUsed: boolean,
	isLoadingTower: boolean,
	touchEventBusy: boolean,
	awaitingReady: boolean,
	loadId: number,
}

-- What the service saves, restores and is asked for crosses the loaded module,
-- so the suite reads those as it finds them.
type State = {
	runs: { [number]: Support.Loaded },
	states: { [number]: Support.Loaded },
	wins: number,
	owned: { [string]: boolean? },
	stack: { Checkpoint },
	notices: { string },
	restored: Support.Loaded,
	restoreFired: Support.Loaded,
	loads: { { tower: string, request: Support.Loaded } },
	teleports: { number },
	enters: boolean,
	handlers: { [string]: Support.Loaded },
	leaveWriters: { (player: FakePlayer, session: Session) -> () },
	here: { [string]: boolean? },
	anchors: { [string]: CFrame? },
	boxes: { [string]: { Vector3 }? },
	towerCheckpoints: { [string]: { Vector3 }? },
	checkpointCount: number,
	reachable: (position: Vector3) -> boolean,
	buried: (position: Vector3) -> boolean,
	begun: number,
	prompts: { number },
	filterFails: boolean,
	failWrites: boolean,
	filterHook: (() -> ())?,
	clock: number,
	loop: (() -> ())?,
	ticking: boolean,
	lagFreeRemoved: { [string]: boolean? },
	player: FakePlayer,
	session: Session,
	accessor: Support.Loaded,
	events: { runEnded: Signal, towerWon: Signal, rushWon: Signal, playerDataReady: Signal },
	service: Support.Loaded,
	tick: () -> (),
}

const TOWERS = {
	towers = {
		ETV6 = { name = "Example Tower", difficulty = 1, area = "Ring1" },
		FAR = { name = "Far Tower", difficulty = 1, area = "Ring2" },
		ETR = { name = "Example Rush", difficulty = 1, area = "Ring1" },
	},
	rushes = {
		ETR = { towers = { "ETV5", "ETV6" } },
	},
}

const PASSES = {
	SaveSlots = { id = 42, kind = "SaveSlots" },
	Unsold = { id = 0, kind = "SaveSlots" },
}

const function project(overrides: Support.Fakes?): Support.Fakes
	const savedRuns: Support.Fakes = {
		enabled = true,
		slots = { {}, {}, { allJumps = 10 }, { gamePass = "SaveSlots" }, { gamePass = "Unsold" } },
		autoSaveInterval = 1,
		maxCheckpoints = 3,
		cooldown = 0,
		clearOnWin = true,
	}
	if overrides ~= nil then
		for key, value in overrides do
			savedRuns[key] = value
		end
	end
	const config: Support.Fakes = { allJumpsEnabled = true, savedRuns = savedRuns }
	return config
end

const function slotsModule(projectConfig: Support.Fakes, messages: Support.Loaded?): Support.Loaded
	return Support.load("src/Shared/SavedRuns/SavedRunSlots.luau", {
		["@Shared/ConfigTypes"] = {},
		["@Shared/Towers/Difficulty"] = {
			getTower = function(acronym: string): unknown
				return (TOWERS.towers :: Support.Fakes)[acronym]
			end,
		},
		["@Shared/Shop/EconomyFeatures"] = Support.economyFeatures,
		["@Config/GamePasses"] = PASSES,
		["@Config/Messages"] = messages or Support.messages,
		["@Config/Project"] = projectConfig,
	}, {})
end

do
	const Slots = slotsModule(project())
	const function owns(name: string)
		return function(passName: string)
			return passName == name
		end
	end
	assert(Slots.count() == 5, "every slot Config lists is counted")
	assert(Slots.isOffered(4), "a slot behind a pass on sale is offered")
	assert(not Slots.isOffered(5), "a slot behind a pass with no ID is not")
	assert(not Slots.isOffered(6), "nor is one past the end")
	assert(Slots.lock(1, 0, owns("")) == nil, "a free slot is everyone's")
	assert(Slots.lock(3, 9, owns("")).wins == 10, "a wins slot says how many it needs")
	assert(Slots.lock(3, 10, owns("")) == nil, "and opens at that many")
	const passLock = Slots.lock(4, 0, owns(""))
	assert(passLock.pass == "SaveSlots" and passLock.passId == 42, "a pass slot names its pass")
	assert(Slots.lock(4, 0, owns("SaveSlots")) == nil, "and opens to its owners")
	assert(Slots.lock(5, 99, owns("Unsold")) ~= nil, "a slot nobody is offered is locked to all")
	assert(#Slots.passIds() == 1 and Slots.passIds()[1] == 42, "only passes on sale are watched")

	assert(Slots.cleanName("  two\n  lines \t ") == "two lines", "a name is one tidy line")
	assert(Slots.cleanName("   ") == nil, "an empty name is none")
	assert(Slots.cleanName("\255\254") == nil, "a name that is not text is none")
	const long = string.rep("é", 30)
	const cut = Slots.cleanName(long) :: string
	assert(utf8.len(cut) == Slots.NAME_LENGTH, "a long name is cut by characters, not bytes")

	const tight = slotsModule(project({ maxCheckpoints = 9999, autoSaveInterval = 0 }))
	assert(
		tight.maxCheckpoints() == tight.MAX_CHECKPOINTS,
		"checkpoints are held to what a save keeps"
	)
	assert(
		tight.autoSaveInterval() == tight.MIN_AUTOSAVE_INTERVAL,
		"autosave never runs faster than the floor"
	)

	const noAllJumps = project()
	noAllJumps.allJumpsEnabled = false
	assert(slotsModule(noAllJumps).config() == nil, "no All Jumps, no saved runs")
	const noWords = table.clone(Support.messages) :: Support.Loaded
	noWords.savedRuns = nil
	assert(slotsModule(project(), noWords).config() == nil, "no words for the menu, no saved runs")
	assert(
		slotsModule({ allJumpsEnabled = true }).config() == nil,
		"a Config from 1.2.0 has them off"
	)
end

const function map(store: { [number]: Support.Loaded })
	return {
		Child = function(key: number)
			return {
				Get = function(): Support.Loaded
					return store[key]
				end,
				Set = function(new: Support.Loaded)
					store[key] = new
				end,
			}
		end,
		Remove = function(key: number)
			store[key] = nil
		end,
	}
end

const function value<T>(initial: T)
	local current = initial
	return {
		Get = function(): T
			return current
		end,
		Set = function(new: T)
			current = new
		end,
	}
end

const function fixture(): State
	local state: State
	const runs: { [number]: Support.Loaded } = {}
	const states: { [number]: Support.Loaded } = {}
	const player: FakePlayer = { Name = "Climber", UserId = 1, Parent = nil }
	const session: Session = {
		player = player,
		mode = "AllJumps",
		currentTower = "ETV6",
		currentCheckpoint = 4,
		towerTimer = 95.5,
		currentTowerRush = "",
		currentTowerRushIndex = 0,
		currentTowerRushSplitTime = 0,
		boostItemUsed = false,
		boostItemNames = {},
		modifiers = {},
		debugItemUsed = false,
		isLoadingTower = false,
		touchEventBusy = false,
		awaitingReady = false,
		loadId = 7,
	}
	const accessor = {
		allJumps = {
			Get = function(): number
				return state.wins
			end,
		},
		savedRuns = map(runs),
		savedRunStates = map(states),
		settings = { autoSaveSlot = value(1), autoSaveRuns = value(true) },
	}
	const events = {
		runEnded = Support.signal(),
		towerWon = Support.signal(),
		rushWon = Support.signal(),
		playerDataReady = Support.signal(),
	}
	const built: State = {
		runs = runs,
		states = states,
		wins = 0,
		owned = {},
		stack = {},
		notices = {},
		restored = nil,
		restoreFired = nil,
		loads = {},
		teleports = {},
		enters = true,
		handlers = {},
		leaveWriters = {},
		here = { ETV5 = true, ETV6 = true, LOOSE = true },
		anchors = {},
		boxes = {},
		towerCheckpoints = {},
		checkpointCount = 10,
		reachable = function(_position: Vector3): boolean
			return true
		end,
		buried = function(_position: Vector3): boolean
			return false
		end,
		begun = 0,
		prompts = {},
		filterFails = false,
		failWrites = false,
		clock = 0,
		loop = nil,
		ticking = false,
		lagFreeRemoved = {},
		player = player,
		session = session,
		accessor = accessor,
		events = events,
		service = nil,
		tick = function() end,
	}
	state = built

	const function on(name: string)
		return {
			On = function(handler: Support.Loaded)
				state.handlers[name] = handler
			end,
		}
	end
	local guid = 0
	const Players = {
		GetPlayers = function()
			return { player }
		end,
		PlayerRemoving = Support.signal(),
	}
	player.Parent = Players

	const registry = {
		get = function(acronym: string): Support.Fakes?
			if state.here[acronym] ~= true then
				return nil
			end
			const checkpoints: { { Position: Vector3 } } = {}
			const positions = state.towerCheckpoints[acronym]
			if positions ~= nil then
				for _, position in positions do
					table.insert(checkpoints, { Position = position })
				end
			end
			return {
				name = acronym,
				spawnLocation = { CFrame = state.anchors[acronym] or CFrame.identity },
				checkpoints = checkpoints,
				checkpointCount = if state.towerCheckpoints[acronym] ~= nil
					then #checkpoints
					else state.checkpointCount,
				folder = {
					GetChildren = function()
						return {}
					end,
				},
			}
		end,
		box = function(acronym: string): (Vector3?, Vector3?)
			const found = state.boxes[acronym]
			if found == nil then
				return nil, nil
			end
			return found[1], found[2]
		end,
		isWithinReach = function(_acronym: string, position: Vector3): boolean
			return state.reachable(position)
		end,
		loadForPlayerAsync = function(
			_player: unknown,
			tower: string,
			request: Support.Loaded
		): boolean
			table.insert(state.loads, { tower = tower, request = request })
			state.session.currentTower = tower
			state.session.towerTimer = 0
			state.session.currentCheckpoint = 1
			state.session.loadId += 1
			return true
		end,
	}
	const placement = Support.load("src/Server/SavedRuns/SavedRunPlacement.luau", {
		["@Shared/Accounts/AccountTypes"] = {},
		["@Server/Towers/AllJumps"] = {},
		["@Server/Towers/TowerRegistry"] = registry,
		["@Shared/Towers/TowerTypes"] = {},
		["@Config/Towers"] = TOWERS,
	}, {
		Workspace = {
			GetPartBoundsInBox = function(_self: unknown, cframe: CFrame): { unknown }
				return if state.buried(cframe.Position) then { {} } else {}
			end,
		},
	}, {
		OverlapParams = {
			new = function()
				return {}
			end,
		},
	})

	state.service = Support.load("src/Server/SavedRuns/SavedRunsService.luau", {
		["@Shared/Accounts/AccountData"] = {
			Server = {
				GetState = function()
					return "Ready"
				end,
				Get = function()
					return accessor
				end,
				Owns = function(_player: unknown, name: string): boolean
					return state.owned[name] == true
				end,
				Transaction = function(_player: unknown, fn: () -> ()): (boolean, unknown)
					if state.failWrites then
						return false, "save unavailable"
					end
					return pcall(fn)
				end,
			},
		},
		["@Shared/Accounts/AccountTypes"] = {},
		["@Server/Towers/AllJumps"] = {
			checkpoints = function()
				return table.clone(state.stack)
			end,
			restoreCheckpoints = function(
				_player: unknown,
				tower: string,
				checkpoints: Support.Loaded,
				objects: string?
			)
				state.restored = { tower = tower, checkpoints = checkpoints, objects = objects }
			end,
			teleportToCheckpoint = function() end,
		},
		["@Shared/Teleport/Areas"] = {
			list = function()
				return {
					{ id = "Ring1", worldId = "World", name = "Ring 1", placeId = 1 },
					{ id = "Ring2", worldId = "World", name = "Ring 2", placeId = 2 },
				}
			end,
		},
		["@ServerNetwork/BlinkServer"] = {
			SavedRunSave = on("save"),
			SavedRunLoad = on("load"),
			SavedRunDelete = on("delete"),
			SavedRunEdit = on("edit"),
			SavedRunOverwriteAnswer = on("overwriteAnswer"),
			SavedRunOverwritePrompt = {
				Fire = function(_player: unknown, slot: number)
					table.insert(state.prompts, slot)
				end,
			},
			ClientNotification = {
				Fire = function(_player: unknown, message: string)
					table.insert(state.notices, message)
				end,
			},
			SavedRunRestore = {
				Fire = function(_player: unknown, restore: Support.Loaded)
					state.restoreFired = restore
				end,
			},
			UpdateTowerRush = { Fire = function() end },
		},
		["@Shared/ClientInput"] = Support.clientInput,
		["@Server/Cooldown"] = Support.cooldown,
		["@Server/Events"] = events,
		["@Shared/Formatting"] = Support.formatting,
		["@Config/Messages"] = Support.messages,
		["@Shared/Modifiers/ModifierRules"] = Support.modifierRules(),
		["@Server/Accounts/PlayerLifecycle"] = {
			beginRunAsync = function()
				state.begun += 1
				return true
			end,
			onLeave = function(write: (FakePlayer, Session) -> ())
				table.insert(state.leaveWriters, write)
			end,
		},
		["@Server/Accounts/PlayerState"] = { updatePlayerInfoStats = function() end },
		["@Server/SavedRuns/SavedRunPlacement"] = placement,
		["@Shared/SavedRuns/SavedRunSlots"] = slotsModule(project()),
		["@Server/Accounts/SessionStore"] = {
			get = function()
				return state.session
			end,
			update = function(_player: unknown, patch: Support.Fakes)
				const fields = (state.session :: unknown) :: Support.Fakes
				for key, new in patch do
					fields[key] = new
				end
				return true
			end,
		},
		["@Shared/Teleport/TeleportRequirements"] = {
			findArea = function(worldId: string, areaId: string)
				return { id = worldId }, { id = areaId }
			end,
		},
		["@Server/Teleport/PersonalServers/LagFreeService"] = {
			removed = function(name: string): boolean
				return state.lagFreeRemoved[name] == true
			end,
		},
		["@Server/Teleport/TeleportService"] = {
			canEnter = function()
				return state.enters
			end,
			teleportAsync = function(_player: unknown, placeId: number)
				table.insert(state.teleports, placeId)
			end,
		},
		["@Server/Towers/TowerRegistry"] = registry,
		["@Shared/Towers/TowerTypes"] = {},
		["@Config/Towers"] = TOWERS,
	}, {
		HttpService = {
			GenerateGUID = function()
				guid += 1
				return `run-{guid}`
			end,
		},
		Players = Players,
		TextService = {
			FilterStringAsync = function(_self: unknown, text: string)
				const hook = state.filterHook
				if hook ~= nil then
					hook()
				end
				if state.filterFails then
					error("the filter is down")
				end
				return {
					GetNonChatStringForUserAsync = function()
						return (string.gsub(text, "badword", "#######"))
					end,
				}
			end,
		},
	}, {
		task = {
			spawn = function(callback: () -> (), ...: unknown)
				if select("#", ...) == 0 then
					state.loop = callback
				end
			end,
			defer = function(callback: (...unknown) -> (), ...: unknown)
				callback(...)
			end,
			wait = function()
				if state.ticking then
					coroutine.yield()
				end
			end,
		},
		os = {
			clock = function()
				return state.clock
			end,
			time = os.time,
		},
		Instance = {
			new = function()
				return { SetTeleportData = function() end }
			end,
		},
	})
	state.service.start()
	local ticker: thread? = nil
	const function loopThread(): thread
		const existing = ticker
		if existing ~= nil then
			return existing
		end
		const started = coroutine.create(assert(state.loop, "the service starts its autosave loop"))
		ticker = started
		state.ticking = true
		coroutine.resume(started)
		state.ticking = false
		return started
	end
	state.tick = function()
		state.clock += 1000
		const running = loopThread()
		state.ticking = true
		coroutine.resume(running)
		state.ticking = false
	end
	return state
end

const function checkpoint(x: number, objects: string?): Checkpoint
	return {
		towerName = "ETV6",
		CharacterCFrame = CFrame.new(x, 10, 0),
		CameraCFrame = CFrame.new(x, 20, 0),
		LinearVelocity = Vector3.new(0, 0, 0),
		AngularVelocity = Vector3.new(0, 0, 0),
		HumanoidState = "Running",
		objects = objects,
	}
end

do
	const run = fixture()
	const save = run.handlers.save
	run.session.mode = "Normal"
	assert(save(run.player, 1) == "NotAllJumps", "only All Jumps runs are saved")
	run.session.mode = "AllJumps"
	assert(
		save(run.player, 1) == "NoCheckpoint",
		"a run with no checkpoint has nothing to carry on"
	)
	run.session.awaitingReady = true
	run.stack = { checkpoint(1) }
	assert(save(run.player, 1) == "Busy", "nothing is saved while the tower loads")
	run.session.awaitingReady = false
	assert(save(run.player, 3) == "Locked", "a slot not yet earned is refused")
	assert(save(run.player, 5) == "Locked", "and one nobody is offered")
	assert(
		save(run.player, 0) == "Locked" and save(run.player, 99) == "Locked",
		"and one that is not a slot"
	)

	run.stack =
		{ checkpoint(1), checkpoint(2), checkpoint(3), checkpoint(4), checkpoint(5, "objects") }
	run.session.boostItemUsed = true
	assert(save(run.player, 1) == "Saved", "a run in All Jumps with a checkpoint saves")
	const summary, state = run.runs[1], run.states[1]
	assert(
		summary.tower == "ETV6" and summary.time == 95.5 and summary.boosted,
		"the time and boosts are the server's"
	)
	assert(summary.name == "Example Tower", "a slot is named for its tower")
	assert(
		state.towerCheckpoint == 4,
		"the tower checkpoint reached is kept, so a win still checks"
	)
	assert(
		#state.checkpoints == 3 and summary.checkpoints == 3,
		"past the cap, the oldest checkpoints go"
	)
	assert(state.checkpoints[1].character.Position.X == 3, "and the newest stay")
	assert(state.objects == "objects", "the last checkpoint's client objects go with it")
	assert(run.accessor.settings.autoSaveSlot.Get() == 1, "autosave follows the last save")

	assert(save(run.player, 2) == "Saved", "the same run saves to a second slot")
	assert(run.runs[2].name == "Example Tower (2)", "under a name of its own")
	assert(run.runs[1].runId == run.runs[2].runId, "as the same run")
	assert(run.accessor.settings.autoSaveSlot.Get() == 2, "and autosave moves with it")
end

do
	const run = fixture()
	run.stack = { checkpoint(1) }
	run.handlers.save(run.player, 1)
	const edit = run.handlers.edit
	assert(
		edit(run.player, { slot = 1, name = "  my\tfavourite  " }) == "Edited",
		"a slot can be renamed"
	)
	assert(run.runs[1].name == "my favourite", "to a tidied name")
	edit(run.player, { slot = 1, name = "my badword run" })
	assert(
		run.runs[1].name == "my ####### run",
		"and a filtered one: Roblox's filter has the last word"
	)
	run.filterFails = true
	assert(
		edit(run.player, { slot = 1, name = "anything" }) == "Unavailable",
		"a name the filter cannot be asked about is refused"
	)
	assert(run.runs[1].name == "my ####### run", "and the slot keeps the name it had")
	run.filterFails = false
	edit(run.player, { slot = 1, name = "" })
	assert(run.runs[1].name == "Example Tower", "a cleared name goes back to the tower's")
	edit(run.player, { slot = 1, locked = true })
	assert(run.runs[1].locked, "and it can be locked")
	assert(run.handlers.save(run.player, 1) == "SlotLocked", "a locked slot is not saved over")
	assert(run.handlers.delete(run.player, 1) == "SlotLocked", "nor deleted")
	assert(
		edit(run.player, { slot = 2, locked = true }) == "Empty",
		"an empty slot has nothing to edit"
	)
	edit(run.player, { slot = 1, locked = false })
	assert(run.handlers.delete(run.player, 1) == "Deleted", "unlocked, it deletes")
	assert(run.runs[1] == nil and run.states[1] == nil, "both halves of it")
end

do
	const run = fixture()
	run.stack = { checkpoint(1) }
	run.handlers.save(run.player, 1)
	run.filterHook = function()
		coroutine.yield()
	end
	const edit = coroutine.create(function()
		return run.handlers.edit(run.player, { slot = 1, name = "Old run", locked = true })
	end)
	assert(coroutine.resume(edit), "renaming waits for text filtering")
	assert(coroutine.status(edit) == "suspended", "the name has not finished filtering")
	run.events.runEnded:Fire(run.player, { reason = "restarted" })
	run.handlers.save(run.player, 1)
	const replacement = run.runs[1]
	assert(coroutine.resume(edit), "the old name finishes filtering")
	assert(run.runs[1] == replacement, "a delayed edit cannot rename or lock a replacement run")
end

do
	const run = fixture()
	run.stack = { checkpoint(1) }
	run.handlers.save(run.player, 1)
	run.filterHook = function()
		coroutine.yield()
	end
	const edit = coroutine.create(function()
		return run.handlers.edit(run.player, { slot = 1, name = "Current run" })
	end)
	assert(coroutine.resume(edit), "renaming can overlap an autosave of the same run")
	run.session.towerTimer = 150
	run.handlers.save(run.player, 1)
	assert(coroutine.resume(edit), "the same run's new name finishes filtering")
	assert(
		run.runs[1].name == "Current run" and run.runs[1].time == 150,
		"a rename preserves newer progress saved for the same run"
	)
end

do
	const run = fixture()
	run.stack = { checkpoint(1) }
	const leave = run.leaveWriters[1]
	run.accessor.settings.autoSaveSlot.Set(2)
	leave(run.player, run.session)
	assert(
		run.runs[2] ~= nil and run.runs[1] == nil,
		"autosave starts in the slot the player picked"
	)

	run.session.towerTimer = 120
	leave(run.player, run.session)
	assert(run.runs[2].time == 120 and run.runs[1] == nil, "and keeps to it")

	run.runs[2].locked = true
	leave(run.player, run.session)
	assert(
		run.runs[1] ~= nil and run.runs[2].time == 120,
		"a locked slot keeps its copy, and the run moves on"
	)

	run.events.runEnded:Fire(run.player, { reason = "restarted" })
	run.runs[1].locked = false
	leave(run.player, run.session)
	leave(run.player, run.session)
	assert(
		run.runs[1].runId ~= "" and run.runs[1].time == 120,
		"another run's slot is never written over"
	)
	assert(#run.notices == 1, "a full autosave says so once a run")
end

do
	const run = fixture()
	run.stack = { checkpoint(1) }
	const answer = run.handlers.overwriteAnswer
	run.handlers.save(run.player, 1)
	run.events.runEnded:Fire(run.player, { reason = "restarted" })
	run.handlers.save(run.player, 2)
	run.events.runEnded:Fire(run.player, { reason = "restarted" })
	const held = run.runs[2].runId

	run.tick()
	assert(#run.prompts == 1 and run.prompts[1] == 2, "it asks about the slot the player picked")
	run.tick()
	assert(#run.prompts == 1, "and only once a run")
	answer(run.player, false)
	run.tick()
	assert(run.runs[2].runId == held and #run.prompts == 1, "No leaves the slot and asks no more")
	answer(run.player, true)
	assert(run.runs[2].runId == held, "a second answer to one question does nothing")

	run.events.runEnded:Fire(run.player, { reason = "restarted" })
	run.tick()
	assert(#run.prompts == 2, "a new run is asked again")
	answer(run.player, true)
	assert(run.runs[2].runId ~= held, "Yes saves this run over the slot")
	run.tick()
	assert(#run.prompts == 2, "and Auto Save carries on there without asking")
end

do
	const run = fixture()
	run.stack = { checkpoint(1) }
	run.handlers.save(run.player, 1)
	run.events.runEnded:Fire(run.player, { reason = "restarted" })
	run.handlers.save(run.player, 2)
	run.events.runEnded:Fire(run.player, { reason = "restarted" })
	const held = run.runs[2].runId
	run.tick()
	assert(#run.prompts == 1, "a full autosave asks before replacing the selected slot")
	run.session.awaitingReady = true
	run.handlers.overwriteAnswer(run.player, true)
	assert(run.runs[2].runId == held, "a busy run cannot overwrite a slot yet")
	run.session.awaitingReady = false
	run.tick()
	assert(#run.prompts == 2, "a busy answer does not permanently suppress autosave prompts")
	run.handlers.overwriteAnswer(run.player, true)
	assert(run.runs[2].runId ~= held, "the ready run can be saved after confirming again")

	run.events.runEnded:Fire(run.player, { reason = "restarted" })
	run.tick()
	const prompts = #run.prompts
	run.failWrites = true
	run.handlers.overwriteAnswer(run.player, true)
	run.failWrites = false
	run.tick()
	assert(#run.prompts == prompts + 1, "a failed save also allows another overwrite prompt")
	run.runs[2].runId = "replacement"
	run.handlers.overwriteAnswer(run.player, true)
	assert(
		run.runs[2].runId == "replacement",
		"confirmation belongs to the run occupying the slot when asked"
	)
	run.tick()
	assert(#run.prompts == prompts + 2, "the replacement run needs fresh consent")
	run.events.runEnded:Fire(run.player, { reason = "restarted" })
	run.tick()
	assert(#run.prompts == prompts + 2, "a new run waits for the outstanding dialog")
	run.handlers.overwriteAnswer(run.player, true)
	assert(run.runs[2].runId == "replacement", "an old dialog cannot authorize a new run")
	run.tick()
	assert(#run.prompts == prompts + 3, "the new run gets its own dialog")
	run.handlers.delete(run.player, 1)
	run.tick()
	run.handlers.overwriteAnswer(run.player, true)
	assert(
		run.runs[1] ~= nil and run.runs[2].runId == "replacement",
		"using a free slot makes the old overwrite unnecessary"
	)
end

do
	const run = fixture()
	run.stack = { checkpoint(1) }
	run.handlers.save(run.player, 1)
	run.events.towerWon:Fire(run.player, { mode = "AllJumps", tower = "ETV6" })
	assert(run.runs[1] == nil, "a won run's slot empties")

	run.events.runEnded:Fire(run.player, { reason = "restarted" })
	run.handlers.save(run.player, 1)
	run.runs[1].locked = true
	run.events.towerWon:Fire(run.player, { mode = "AllJumps", tower = "ETV6" })
	assert(run.runs[1] == nil, "a locked one empties too: the lock guards against mistakes")

	run.events.runEnded:Fire(run.player, { reason = "restarted" })
	run.handlers.save(run.player, 2)
	const first = run.runs[2].runId
	run.events.runEnded:Fire(run.player, { reason = "savedRun" })
	run.handlers.save(run.player, 2)
	assert(run.runs[2].runId == first, "leaving for a saved run is not a new run")
	run.events.runEnded:Fire(run.player, { reason = "died" })
	run.handlers.save(run.player, 2)
	assert(run.runs[2].runId ~= first, "any other end of a run starts a new one")
end

do
	const run = fixture()
	const load = run.handlers.load
	assert(load(run.player, 1) == "Empty", "an empty slot loads nothing")

	run.runs[1] = {
		name = "Rushing",
		tower = "ETR",
		rushIndex = 2,
		rushCount = 2,
		time = 50,
		checkpoints = 1,
		boosted = true,
		locked = false,
		savedAt = 0,
		runId = "saved-run",
	}
	run.states[1] = {
		towerName = "ETV6",
		anchor = CFrame.identity,
		base = Vector3.zero,
		size = Vector3.zero,
		layout = {},
		towerCheckpoint = 3,
		rushSplit = 20,
		boostItemNames = { Coil = "Speed Coil" },
		debug = false,
		checkpoints = {
			{
				character = CFrame.new(5, 10, 0),
				camera = CFrame.new(5, 20, 0),
				velocity = Vector3.new(0, 0, 0),
				spin = Vector3.new(0, 0, 0),
				state = "Running",
			},
		},
		objects = "tower state",
	}
	run.session.mode = "Normal"
	assert(load(run.player, 1) == "Loaded", "a run in this place loads here")
	const loaded = run.loads[1]
	assert(
		loaded.tower == "ETV6" and loaded.request.newAttempt == false,
		"at the tower its rush reached"
	)
	assert(loaded.request.onStart ~= nil, "and the player is put at its checkpoint once it starts")
	const session = run.session
	assert(
		session.towerTimer == 50 and session.currentCheckpoint == 3,
		"its time and tower checkpoint come back"
	)
	assert(session.currentTowerRush == "ETR" and session.currentTowerRushIndex == 2, "and its rush")
	assert(
		session.currentTowerRushSplitTime == 20 and session.boostItemUsed,
		"with its split and boosts"
	)
	assert(
		run.restored.tower == "ETV6" and run.restored.objects == "tower state",
		"the stack comes back"
	)
	assert(run.restoreFired.loadId == session.loadId, "and the client is told for this load")
	assert(run.accessor.settings.autoSaveSlot.Get() == 1, "autosave follows the load")

	run.runs[2] = table.clone(run.runs[1])
	run.runs[2].tower = "FAR"
	run.runs[2].rushCount = 0
	run.states[2] = run.states[1]
	assert(load(run.player, 2) == "Teleporting", "a run in another place sends the player there")
	assert(run.teleports[1] == 2, "to that place")
	run.enters = false
	assert(load(run.player, 2) == "AreaLocked", "unless its Area is locked to them")

	run.runs[2].tower = "GONE"
	assert(load(run.player, 2) == "Missing", "a tower the game no longer has is said")

	run.runs[3] = table.clone(run.runs[2])
	run.runs[3].tower = "LOOSE"
	run.states[3] = table.clone(run.states[1])
	run.states[3].towerName = "LOOSE"
	assert(load(run.player, 3) == "Loaded", "a tower Config does not list still carries on")

	run.lagFreeRemoved.LOOSE = true
	assert(load(run.player, 3) == "NotInThisServer", "a tower a lag free server took out is said")
	assert(#run.teleports == 1, "and nobody is sent anywhere")
end

do
	const run = fixture()
	const load = run.handlers.load
	const before = CFrame.new(0, 0, 0)
	run.anchors.ETV6 = before
	run.stack = { checkpoint(5) }
	run.handlers.save(run.player, 1)
	assert(run.states[1].towerName == "ETV6", "a save keeps its tower")
	assert(run.states[1].anchor == before, "and where its spawn stood")

	const after = CFrame.new(300, 50, 0) * CFrame.Angles(0, math.rad(90), 0)
	run.anchors.ETV6 = after
	run.states[1].checkpoints[1].velocity = Vector3.new(0, 0, -10)
	assert(load(run.player, 1) == "Loaded", "a run in a moved tower carries on")
	const placed = run.restoreFired.checkpoints[1]
	const expected = after * CFrame.new(5, 10, 0)
	assert(
		(placed.CharacterCFrame.Position - expected.Position).Magnitude < 1e-3,
		"its checkpoint is where it was in the tower, not in the world"
	)
	assert(
		(placed.LinearVelocity - after:VectorToWorldSpace(Vector3.new(0, 0, -10))).Magnitude < 1e-3,
		"and still moving the way it was, turned with the tower"
	)

	run.session.currentTower = "ETV5"
	const begun = run.begun
	run.reachable = function()
		return false
	end
	assert(load(run.player, 1) == "TowerChanged", "a run with nowhere to stand is refused")
	assert(run.begun == begun and run.session.currentTower == "ETV5", "before ending the run on")
	run.reachable = function(position)
		return position.Z < 100
	end
	run.states[1].checkpoints[2] = table.clone(run.states[1].checkpoints[1])
	run.states[1].objects = "newest checkpoint objects"
	run.states[1].checkpoints[1] = table.clone(run.states[1].checkpoints[1])
	run.states[1].checkpoints[1].character = CFrame.new(-500, 10, 0)
	assert(load(run.player, 1) == "Loaded", "one that can still be reached carries on")
	assert(#run.restoreFired.checkpoints == 1, "from the checkpoints left standing")
	assert(
		run.restored.objects == run.states[1].objects
			and run.restoreFired.objects == run.states[1].objects,
		"discarding an older checkpoint preserves the newest checkpoint's objects on both sides"
	)
	const saved = run.states[1].checkpoints
	saved[1], saved[2] = saved[2], saved[1]
	assert(
		load(run.player, 1) == "Loaded",
		"an older reachable checkpoint can still resume the run"
	)
	assert(
		run.restored.objects == nil and run.restoreFired.objects == nil,
		"falling back to an older checkpoint discards the unreachable checkpoint's objects on both sides"
	)

	run.checkpointCount = 2
	run.states[1].towerCheckpoint = 9
	load(run.player, 1)
	assert(run.session.currentCheckpoint == 3, "the tower checkpoint stays inside the tower")

	const rush = TOWERS.rushes.ETR
	const order = rush.towers
	run.runs[2] = {
		name = "Rushing",
		tower = "ETR",
		rushIndex = 2,
		rushCount = 2,
		time = 50,
		checkpoints = 1,
		boosted = false,
		locked = false,
		savedAt = 0,
		runId = "rush-run",
	}
	run.states[2] = table.clone(run.states[1])
	run.states[2].towerName = "ETV6"
	rush.towers = { "ETV6", "ETV5" }
	run.reachable = function()
		return true
	end
	assert(load(run.player, 2) == "Loaded", "a reordered rush carries on")
	run.lagFreeRemoved.ETR = true
	assert(
		load(run.player, 2) == "NotInThisServer",
		"a rush a lag free server cut short is refused, though its tower is here"
	)
	run.lagFreeRemoved.ETR = nil
	assert(
		run.loads[#run.loads].tower == "ETV6" and run.session.currentTowerRushIndex == 1,
		"at its tower, wherever the rush now lists it"
	)
	rush.towers = { "ETV5" }
	assert(load(run.player, 2) == "Missing", "and a rush without that tower any more is said")
	rush.towers = order
end

do
	const run = fixture()
	const load = run.handlers.load
	const box = { Vector3.new(-20, 0, -20), Vector3.new(20, 200, 20) }
	run.boxes.ETV6 = box
	run.anchors.ETV6 = CFrame.new(0, 1, 0)
	run.towerCheckpoints.ETV6 =
		{ Vector3.new(0, 10, 0), Vector3.new(0, 30, 0), Vector3.new(0, 50, 0) }
	run.stack = {
		{
			towerName = "ETV6",
			CharacterCFrame = CFrame.new(5, 40, 0),
			CameraCFrame = CFrame.new(),
			LinearVelocity = Vector3.zero,
			AngularVelocity = Vector3.zero,
			HumanoidState = "Running",
		},
	}
	run.session.currentCheckpoint = 3
	run.handlers.save(run.player, 1)
	assert(#run.states[1].layout == 3, "a save keeps where the tower's own checkpoints stood")

	run.anchors.ETV6 = CFrame.new(10, 1, 0)
	assert(load(run.player, 1) == "Loaded", "a tower whose spawn moved carries on")
	local placed = run.restoreFired.checkpoints[1].CharacterCFrame.Position
	assert(
		(placed - Vector3.new(5, 40, 0)).Magnitude < 1e-3,
		"where it was, since the tower itself did not move"
	)
	assert(run.session.currentCheckpoint == 3, "and its tower checkpoint is kept")

	run.towerCheckpoints.ETV6 = {
		Vector3.new(0, 10, 0),
		Vector3.new(0, 20, 0),
		Vector3.new(0, 30, 0),
		Vector3.new(0, 50, 0),
	}
	load(run.player, 1)
	assert(
		run.session.currentCheckpoint == 4,
		"a run whose tower checkpoints were rebuilt goes on to the next one above it"
	)
	run.towerCheckpoints.ETV6 = { Vector3.new(30, 60, 0), Vector3.new(30, 80, 0) }
	load(run.player, 1)
	assert(run.session.currentCheckpoint == 1, "and none it has not climbed past")

	run.boxes.ETV6 = { Vector3.new(-40, 0, -40), Vector3.new(40, 300, 40) }
	run.buried = function(position)
		return position.Y > 35
	end
	assert(
		load(run.player, 1) == "TowerChanged",
		"a checkpoint now inside a wall of a rebuilt tower is not carried on"
	)
	run.boxes.ETV6 = { box[1] + Vector3.new(300, 0, 0), box[2] + Vector3.new(300, 0, 0) }
	run.anchors.ETV6 = CFrame.new(300, 1, 0)
	run.towerCheckpoints.ETV6 =
		{ Vector3.new(300, 10, 0), Vector3.new(300, 30, 0), Vector3.new(300, 50, 0) }
	assert(load(run.player, 1) == "Loaded", "a tower moved whole is not checked for walls")
	placed = run.restoreFired.checkpoints[1].CharacterCFrame.Position
	assert((placed - Vector3.new(305, 40, 0)).Magnitude < 1e-3, "and the run moves with it")
	assert(run.session.currentCheckpoint == 3, "keeping its tower checkpoint")
end

print("PASS saved runs: slots, saving, autosave, locks, wins, loading here and elsewhere")

return nil
