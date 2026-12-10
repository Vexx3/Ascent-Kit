const Support = require("./Support")

const Rules = Support.modifierRules()

do
	assert(
		table.concat(Rules.normalize({ "LowFOV", "SpinnyCamera", "LowFOV", "Nope" }), ",")
			== "SpinnyCamera,LowFOV",
		"a set drops repeats and unknown keys and sorts into Config order"
	)
	assert(
		Rules.encode({ "Darkness", "BlurryVision" }) == "BlurryVision,Darkness",
		"so two players picking alike write the same set"
	)
	assert(
		table.concat(Rules.decode("Darkness,,Nope,BlurryVision"), ",") == "BlurryVision,Darkness",
		"and reading one back is as forgiving as writing it"
	)
	assert(#Rules.decode(nil) == 0 and #Rules.decode("") == 0, "no set is an empty one")

	assert(Rules.ticketMultiplier({}) == 1, "no modifiers pays a normal win")
	assert(Rules.eloWeight({}) == 1, "and is worth a plain clear")
	assert(
		math.abs(Rules.ticketMultiplier({ "SpinnyCamera", "NoStopping" }) - 1.875) < 1e-9,
		"a set's tickets multiply together"
	)
	assert(
		Rules.ticketMultiplier({ "NoStopping", "CosmicClone", "InvertedMovement", "SpinnyCamera" })
			== 3,
		"inside Config's ceiling"
	)
	assert(math.abs(Rules.eloWeight({ "NoStopping", "CosmicClone" }) - 1.4) < 1e-9, "Elo adds up")
	assert(Rules.ticketMultiplier({ "LowGravity" }) == 0.5, "an easier modifier pays less")
	assert(math.abs(Rules.eloWeight({ "LowGravity" }) - 0.7) < 1e-9, "and is worth less")

	assert(
		Rules.refusedIn({ "SpinnyCamera", "NoStopping" }, "AllJumps") == "NoStopping",
		"Legit only"
	)
	assert(Rules.refusedIn({ "NoStopping" }, "Normal") == nil, "is fine in Legit")
	assert(
		table.concat(Rules.keepAllowed({ "SpinnyCamera", "NoStopping" }, "AllJumps"), ",")
			== "SpinnyCamera",
		"a run carried on in All Jumps keeps only what All Jumps allows"
	)
	assert(not Rules.awardsBadges({ "SpinnyCamera", "LowGravity" }), "Low Gravity gives no badge")
	assert(Rules.blocksSavedRuns({ "SpinnyCamera", "LowGravity" }) == "LowGravity", "nor a save")
	assert(Rules.counts({ "LowGravity" }), "but its win still counts")
	assert(
		table.concat(Rules.names({ "SpinnyCamera", "FirstPerson" }), ", ")
			== "Spinny Camera, Locked in First Person",
		"messages list names, not keys"
	)
	assert(Rules.enabled(), "the kit ships them on")
	for _, modifier in Support.modifiersConfig.list do
		assert(
			table.find(Rules.EFFECTS, modifier.effect) ~= nil,
			`{modifier.key} names an effect the kit has`
		)
	end
end

const custom: typeof(Support.modifiersConfig) = {
	enabled = true,
	tickets = { min = 0.5, max = 2 },
	elo = { min = 0.25, max = 1.5 },
	list = {
		{ key = "Hard", name = "Hard", description = "", effect = "Blur", tickets = 4, elo = 2 },
		{ key = "Easy", name = "Easy", description = "", tickets = 0.1, elo = -5, counts = false },
		{ key = "Mine", name = "Mine", description = "" },
		{ key = "Hard", name = "Hard again", description = "" },
		{ key = "Bad,Key", name = "Bad", description = "" },
		{ key = "", name = "Empty", description = "" },
	},
}
const CustomRules = Support.modifierRules(custom)
do
	assert(CustomRules.ticketMultiplier({ "Hard" }) == 2, "the tickets ceiling holds")
	assert(CustomRules.ticketMultiplier({ "Easy" }) == 0.5, "and the floor")
	assert(CustomRules.eloWeight({ "Hard" }) == 1.5, "the Elo ceiling holds")
	assert(CustomRules.eloWeight({ "Easy" }) == 0.25, "and the floor")
	assert(
		not CustomRules.counts({ "Hard", "Easy" }),
		"one modifier that does not count spoils the set"
	)
	assert(CustomRules.counts({ "Mine" }), "a modifier that says nothing counts")
	assert(CustomRules.ticketMultiplier({ "Mine" }) == 1, "and pays a normal win")
	assert(#CustomRules.list() == 3, "a repeated key, or one that cannot be sent, is never offered")
	const kept = CustomRules.get("Hard")
	assert(kept ~= nil and kept.name == "Hard", "the first of a repeated key is the one kept")
	assert(CustomRules.get("Bad,Key") == nil, "a key with a comma would split when written down")

	const off = table.clone(custom)
	off.enabled = false
	assert(not Support.modifierRules(off).enabled(), "a game can switch them off")
end

type Session = {
	mode: string,
	modifiers: { string },
	isLoadingTower: boolean,
	touchEventBusy: boolean,
	awaitingReady: boolean,
}

do
	local handler = nil
	const sessions: { [unknown]: Session } = {}
	const began: { { mode: string, reason: string } } = {}
	const loads: { string } = {}
	const here = { ETV5 = {}, ETV6 = {}, Secret = {}, Excluded = {} }
	const excluding = table.clone(Support.modifiersConfig)
	excluding.excludedTowers = { "Excluded" }
	const ServiceRules = Support.modifierRules(
		excluding,
		{ "ETV5", "ETV6", "ETR", "SplitRush", "Elsewhere", "Excluded" }
	)

	const Service = Support.load("src/Server/Modifiers/ModifiersService.luau", {
		["@ServerNetwork/BlinkServer"] = {
			StartModifierRun = {
				On = function(callback)
					handler = callback
				end,
			},
		},
		["@Server/Cooldown"] = Support.cooldown,
		["@Shared/Modifiers/ModifierRules"] = ServiceRules,
		["@Server/Accounts/PlayerLifecycle"] = {
			beginRunAsync = function(player: unknown, mode: string, reason: string)
				table.insert(began, { mode = mode, reason = reason })
				sessions[player].mode = mode
				sessions[player].modifiers = {}
				return true
			end,
		},
		["@Server/Accounts/SessionStore"] = {
			get = function(player)
				return sessions[player]
			end,
			update = function(player: unknown, patch: Support.Fakes)
				const session = (sessions[player] :: unknown) :: Support.Fakes
				for key, value in patch do
					session[key] = value
				end
			end,
		},
		["@Server/Towers/TowerRegistry"] = {
			get = function(acronym)
				return here[acronym]
			end,
			loadForPlayerAsync = function(_player, acronym)
				table.insert(loads, acronym)
				return true
			end,
		},
		["@Server/Towers/TowerRush"] = {
			loadTowerRushAsync = function(_session, rush)
				table.insert(loads, `rush {rush}`)
			end,
		},
		["@Shared/Towers/TowerTypes"] = {},
		["@Config/Towers"] = {
			rushes = {
				ETR = { towers = { "ETV5", "ETV6" } },
				SplitRush = { towers = { "ETV6", "Elsewhere" } },
			},
		},
	}, {})
	Service.start()
	assert(handler ~= nil, "the service answers StartModifierRun")

	const player = { Name = "Climber" }
	sessions[player] = {
		mode = "Normal",
		modifiers = {},
		isLoadingTower = false,
		touchEventBusy = false,
		awaitingReady = false,
	}
	const function start(target, allJumps, modifiers)
		return handler(player, { target = target, allJumps = allJumps, modifiers = modifiers })
	end

	assert(start("ETV6", false, { "Nope" }) == "UnknownModifier", "an unknown key is refused")
	assert(
		start("ETV6", false, {}) == "NoModifiers",
		"a run with none is a normal run, which the menu does not start"
	)
	assert(
		start("ETV6", true, { "NoStopping" }) == "NotAllowedInMode",
		"a Legit-only modifier is refused in All Jumps"
	)
	assert(
		start("Elsewhere", false, { "SpinnyCamera" }) == "NotHere",
		"a tower in another place is refused"
	)
	assert(
		start("SplitRush", false, { "SpinnyCamera" }) == "NotHere",
		"and so is a rush with a tower in another place"
	)
	assert(
		start("Secret", false, { "SpinnyCamera" }) == "NotHere",
		"a tower here that no portal leads to is not offered"
	)
	assert(start("Excluded", false, { "SpinnyCamera" }) == "NotHere", "nor one Config leaves out")
	sessions[player].isLoadingTower = true
	assert(start("ETV6", false, { "SpinnyCamera" }) == "Busy", "a player mid-load is refused")
	sessions[player].isLoadingTower = false
	assert(#began == 0 and #loads == 0, "a refused start ends no run and loads nothing")

	assert(
		start("ETV6", false, { "LowFOV", "SpinnyCamera", "LowFOV" }) == "Started",
		"a good request starts"
	)
	assert(began[1].mode == "Normal" and began[1].reason == "exited", "ending the run it replaces")
	assert(
		table.concat(sessions[player].modifiers, ",") == "SpinnyCamera,LowFOV",
		"with the set as the rules write it, after the old run cleared its own"
	)
	assert(loads[1] == "ETV6", "and loads the tower")

	assert(start("ETR", true, { "SpinnyCamera" }) == "Started", "a rush starts too")
	assert(began[2].mode == "AllJumps", "in the mode asked for")
	assert(loads[2] == "rush ETR", "from its first tower")
end

do
	const runStarted = Support.signal()
	const modifiersChanged = Support.signal()
	const targetChanged = Support.signal()
	local loadTower: (load: unknown) -> () = function(_load: unknown) end
	local unloadTower: () -> () = function() end
	local attribute = ""
	local watching: string? = nil
	const log = {}

	const Events = {
		modifierStarted = Support.signal(),
		modifierEnded = Support.signal(),
	}
	Events.modifierStarted:Connect(function(key, modifier)
		table.insert(log, `started {key} {modifier.name}`)
	end)
	Events.modifierEnded:Connect(function(key)
		table.insert(log, `ended {key}`)
	end)

	const function effect(name)
		return function(settings)
			table.insert(log, `effect {name} {settings.size or ""}`)
			return function()
				table.insert(log, `stop {name}`)
			end
		end
	end
	const Controller = Support.load("src/Client/Modifiers/ModifiersController.luau", {
		["@SharedNetwork/BlinkClient"] = {
			LoadTower = {
				On = function(callback)
					loadTower = callback
					return function() end
				end,
			},
			UnloadTower = {
				On = function(callback)
					unloadTower = callback
					return function() end
				end,
			},
		},
		["@Client/Modifiers/Effects/CameraEffects"] = {},
		["@Client/Modifiers/Effects/CosmicClone"] = {},
		["@Client/Modifiers/Effects/MovementEffects"] = {},
		["@Client/Modifiers/Effects/NoStopping"] = {},
		["@Client/Modifiers/Effects/ScreenEffects"] = { blur = effect("Blur") },
		["@Shared/ConfigTypes"] = {},
		["@Client/Events"] = Events,
		["@Shared/Modifiers/ModifierRules"] = CustomRules,
		["@Shared/PlayerAttributes"] = {
			modifiers = function()
				return attribute
			end,
			changed = function()
				return modifiersChanged
			end,
		},
		["@Client/Towers/RunController"] = { runStarted = runStarted },
		["@Client/Towers/Spectate"] = {
			isWatchingOther = function()
				return watching == "other"
			end,
			targetChanged = targetChanged,
		},
		["@Packages/trove"] = { new = Support.trove },
	}, { Players = { LocalPlayer = {} } })
	Controller.start()
	custom.list[1].settings = { size = 7 }

	attribute = "Hard,Mine"
	modifiersChanged:Fire()
	assert(#log == 0, "nothing runs before the attempt starts")

	runStarted:Fire("ETV6")
	assert(
		table.concat(log, "|") == "effect Blur 7|started Hard Hard|started Mine Mine",
		`each modifier starts with the attempt, its effect given its settings: {table.concat(
			log,
			"|"
		)}`
	)
	table.clear(log)

	loadTower({})
	assert(
		table.find(log, "stop Blur") ~= nil
			and table.find(log, "ended Hard") ~= nil
			and table.find(log, "ended Mine") ~= nil,
		"a restart ends every one, the game's own included"
	)
	table.clear(log)
	runStarted:Fire("ETV6")
	assert(#log == 3, "and the next attempt starts them afresh")
	table.clear(log)

	watching = "self"
	targetChanged:Fire()
	assert(#log == 0, "watching yourself keeps them: it is your own run on screen")
	watching = "other"
	targetChanged:Fire()
	assert(#log == 3 and table.find(log, "stop Blur") ~= nil, "watching someone else pauses them")
	table.clear(log)
	watching = nil
	targetChanged:Fire()
	assert(#log == 3, "and stopping brings them back")
	table.clear(log)

	attribute = "Mine"
	modifiersChanged:Fire()
	assert(
		table.concat(log, "|") == "stop Blur|ended Hard",
		"a set that changes stops only what left it"
	)
	table.clear(log)

	unloadTower()
	assert(table.concat(log, "|") == "ended Mine", "leaving the tower ends the rest")
	table.clear(log)
	runStarted:Fire("ETV6")
	unloadTower()
	attribute = ""
	modifiersChanged:Fire()
	assert(#log == 2, "and a run with none starts nothing after")
end

do
	const folders = {
		Doubled = {
			GetAttribute = function(_, name)
				return if name == "TicketMultiplier" then 2 else nil
			end,
		},
	}
	const TowerTickets = Support.load("src/Shared/Shop/TowerTickets.luau", {
		["@Shared/ConfigTypes"] = {},
		["@Shared/Towers/Difficulty"] = {
			getTower = function(acronym)
				return ({
					Plain = { difficulty = 3 },
					Doubled = { difficulty = 3 },
					Typed = { difficulty = 3, type = "Mini" },
					Unpaid = { difficulty = 9 },
				})[acronym]
			end,
			getName = function(rating)
				return if rating == 3 then "Hard" else "Horrific"
			end,
			getTowerType = function(tower)
				return if tower ~= nil and tower.type == "Mini"
					then { ticketMultiplier = 0.5 }
					else nil
			end,
		},
		["@Config/Economy"] = {
			tickets = {
				rewards = { Hard = 10, Horrific = 0 },
				perTower = { Listed = { multiplier = 3 } },
			},
		},
		["@Shared/Shop/EconomyFeatures"] = {
			gamePassActive = function(pass)
				return pass.id ~= 0
			end,
		},
		["@Config/GamePasses"] = {
			VIP = { id = 1, kind = "VIP", ticketMultiplier = 2 },
			Unsold = { id = 0, kind = "VIP", ticketMultiplier = 5 },
			Tool = { id = 2, kind = "Tool" },
		},
	}, {})

	assert(TowerTickets.baseReward("Plain", nil) == 10, "a tower pays its difficulty's reward")
	assert(
		TowerTickets.baseReward("Doubled", folders.Doubled) == 20,
		"times its folder's own multiplier"
	)
	assert(TowerTickets.baseReward("Typed", nil) == 5, "and its tower type's")
	assert(
		TowerTickets.baseReward("Unpaid", nil) == 0,
		"a difficulty that pays nothing pays nothing"
	)
	const function ownsAll()
		return true
	end
	assert(TowerTickets.passMultiplier(ownsAll) == 2, "only a VIP pass on sale multiplies tickets")
	assert(TowerTickets.reward(10, 2, 1.25) == 25, "a payout is base, passes and modifiers")
	assert(TowerTickets.reward(5, 1, 0.5) == 2, "rounded down, as paid")
	assert(TowerTickets.reward(10, 1, -1) == 0, "and never below nothing")
end

print("PASS Modifiers: what a set pays, which starts are refused, when effects run")

return nil
