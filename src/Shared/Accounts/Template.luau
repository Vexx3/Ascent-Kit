const RingSelectConfig = require("@Config/RingSelect")
const SavedRunSlots = require("@Shared/SavedRuns/SavedRunSlots")
const Schema = require("@Shared/Settings/Schema")
const Scribe = require("@Packages/scribe")
const SettingsConfig = require("@Config/Settings")

const function towerStat()
	return {
		attempts = Scribe.Int(0, { Min = 0 }),
		wins = Scribe.Int(0, { Min = 0 }),
		allJumpsWins = Scribe.Int(0, { Min = 0 }),
		totalTimeSpent = Scribe.Number(0, { Min = 0 }),
		bestWinTime = Scribe.Number(0, { Min = 0 }),
		bestAjWinTime = Scribe.Number(0, { Min = 0 }),
	}
end

-- Caps on the custom-setting maps. Scribe does not apply them to a whole-table
-- write, so SettingsService checks the declarations; these bound the profile.
const CUSTOM_LIMITS: Scribe.DictOpts = { MaxKeys = 64, MaxKeyLength = 64 }
const CUSTOM_DATA_LIMITS: Scribe.DictOpts = { MaxKeys = 200, MaxKeyLength = 64 }
const SAVED_BOOST_LIMITS: Scribe.DictOpts = { MaxKeys = 32, MaxKeyLength = 64 }
const SAVED_RUN_LIMITS: Scribe.DictOpts = { MaxKeys = SavedRunSlots.MAX_SLOTS }
const SAVED_OBJECTS_LENGTH = 4096

const function savedRun()
	return {
		name = Scribe.String("", { MaxLength = 64 }),
		tower = Scribe.String("", { MaxLength = 64 }),
		rushIndex = Scribe.Int(0, { Min = 0 }),
		rushCount = Scribe.Int(0, { Min = 0 }),
		time = Scribe.Number(0, { Min = 0 }),
		checkpoints = Scribe.Int(0, { Min = 0 }),
		boosted = false,
		locked = false,
		savedAt = Scribe.Int(0, { Min = 0 }),
		runId = Scribe.String("", { MaxLength = 64 }),
		modifiers = Scribe.String("", { MaxLength = 1024 }),
	}
end

const function savedRunState()
	return {
		towerName = Scribe.String("", { MaxLength = 64 }),
		anchor = Scribe.CFrame(CFrame.identity, { Precision = "exact" }),
		base = Scribe.Vector3(Vector3.zero),
		size = Scribe.Vector3(Vector3.zero),
		layout = Scribe.ArrayOf(Scribe.Vector3(Vector3.zero), { MaxItems = 256 }),
		towerCheckpoint = Scribe.Int(1, { Min = 0 }),
		rushSplit = Scribe.Number(0, { Min = 0 }),
		boostItemNames = Scribe.DictOf(Scribe.String(""), SAVED_BOOST_LIMITS),
		debug = false,
		checkpoints = Scribe.ArrayOf({
			character = Scribe.CFrame(CFrame.identity, { Precision = "exact" }),
			camera = Scribe.CFrame(CFrame.identity),
			velocity = Scribe.Vector3(Vector3.zero),
			spin = Scribe.Vector3(Vector3.zero),
			state = Scribe.String("", { MaxLength = 32 }),
		}, { MaxItems = SavedRunSlots.MAX_CHECKPOINTS, Evict = "Front" }),
		objects = Scribe.String("", { MaxLength = SAVED_OBJECTS_LENGTH }),
	}
end

const Template = {
	towers = Scribe.Int(0, { Min = 0 }),
	allJumps = Scribe.Int(0, { Min = 0 }),
	elo = Scribe.Int(0, { Min = 0 }),
	-- Server-only: saved, never sent to a client. The flag is set only by the
	-- migration, and means the profile came from the old kit and was credited.
	eloHistoryImported = Scribe.ServerOnly(false),
	eloTowers = Scribe.ServerOnly(Scribe.SetOf(Scribe.String(""))),
	eloAjTowers = Scribe.ServerOnly(Scribe.SetOf(Scribe.String(""))),
	eloModifierRuns = Scribe.ServerOnly(
		Scribe.DictOf(
			Scribe.String("", { MaxLength = 1024 }),
			{ MaxKeys = 4096, MaxKeyLength = 80 }
		)
	),
	completedTowers = Scribe.SetOf(Scribe.String("")),
	completedAjTowers = Scribe.SetOf(Scribe.String("")),
	towerStats = Scribe.DictOf(towerStat()),
	completedTowerRushes = Scribe.SetOf(Scribe.String("")),
	towerRushStats = Scribe.DictOf(towerStat()),
	boardTimes = Scribe.ServerOnly(
		Scribe.DictOf(Scribe.Number(0, { Min = 0 }), { MaxKeys = 4096, MaxKeyLength = 50 })
	),

	backpackSlots = Scribe.DictOf(Scribe.Int(1, { Min = 1, Max = 200 })),

	backpackFilters = {
		groups = Scribe.SetOf(Scribe.String("")),
		disabled = Scribe.SetOf(Scribe.String("")),
		excepted = Scribe.SetOf(Scribe.String("")),
	},

	uiLayout = {
		x = Scribe.DictOf(Scribe.Number(0.5, { Min = 0, Max = 1 })),
		y = Scribe.DictOf(Scribe.Number(0.5, { Min = 0, Max = 1 })),
		scale = Scribe.DictOf(Scribe.Number(1, { Min = 0.5, Max = 2 })),
	},

	custom = {
		numbers = Scribe.DictOf(Scribe.Number(0), CUSTOM_DATA_LIMITS),
		strings = Scribe.DictOf(Scribe.String(""), CUSTOM_DATA_LIMITS),
		flags = Scribe.DictOf(false, CUSTOM_DATA_LIMITS),
	},

	savedRuns = Scribe.MapOf("integer", savedRun(), SAVED_RUN_LIMITS),
	savedRunStates = Scribe.ServerOnly(Scribe.MapOf("integer", savedRunState(), SAVED_RUN_LIMITS)),

	tickets = Scribe.Int(0, { Min = 0 }),
	claimedGamePassRewards = Scribe.ServerOnly(Scribe.SetOf(Scribe.String(""))),
	ownedShopItems = Scribe.SetOf(Scribe.String("")),
	dismissedWarnings = Scribe.SetOf(Scribe.String("")),
	ownedCosmetics = {
		Trails = Scribe.SetOf(Scribe.String("")),
		Auras = Scribe.SetOf(Scribe.String("")),
	},
	equippedCosmetics = {
		Trail = Scribe.Optional(Scribe.String("")),
		Aura = Scribe.Optional(Scribe.String("")),
	},

	settings = {
		restartMode = Scribe.Enum(SettingsConfig.restartMode or "Hold", Schema.restartModes),
		quickResetDelay = Scribe.Number(SettingsConfig.quickResetDelay, {
			Min = Schema.quickResetDelaySaved.min,
			Max = Schema.quickResetDelaySaved.max,
		}),
		-- Compared rather than copied: a Config from before the rename has no
		-- restartOnDeath, and a field missing here fails every settings save.
		-- Migration step 3 carries what players saved as resetOnDeath across.
		restartOnDeath = SettingsConfig.restartOnDeath == true,
		highFPSPhysicsFix = SettingsConfig.highFPSPhysicsFix,
		alignmentButtons = SettingsConfig.alignmentButtons,
		emoteButtons = SettingsConfig.emoteButtons,
		towerLoadingBehavior = Scribe.Enum(
			SettingsConfig.towerLoadingBehavior,
			Schema.towerLoadingBehaviors
		),
		fpsDisplay = SettingsConfig.fpsDisplay,
		pingDisplay = SettingsConfig.pingDisplay == true,
		statsLabels = SettingsConfig.statsLabels ~= false,
		hideTimer = SettingsConfig.hideTimer,
		hideUI = SettingsConfig.hideUI == true,
		flipIndication = SettingsConfig.flipIndication ~= false,
		extendedCompletions = SettingsConfig.extendedCompletions == true,
		disableProgress = SettingsConfig.disableProgress == true,
		hideDisabledItems = SettingsConfig.hideDisabledItems,
		invisiblePlayers = Scribe.Enum(
			SettingsConfig.invisiblePlayers,
			Schema.invisiblePlayerModes
		),
		mobileDPad = Scribe.Enum(SettingsConfig.mobileDPad, Schema.mobileDPadModes),
		hideCosmetics = Scribe.Enum(SettingsConfig.hideCosmetics, Schema.hideCosmeticsModes),
		keyDisplayLimit = Scribe.Int(SettingsConfig.keyDisplayLimit, {
			Min = Schema.keyDisplayLimit.min,
			Max = Schema.keyDisplayLimit.max,
		}),
		hideBubbleChat = SettingsConfig.hideBubbleChat,
		alignmentDot = SettingsConfig.alignmentDot,
		transparentAccessories = SettingsConfig.transparentAccessories,
		audioVisualizer = Scribe.Enum(SettingsConfig.audioVisualizer, Schema.audioVisualizerModes),
		reduceMotion = SettingsConfig.reduceMotion == true,
		confirmActions = SettingsConfig.confirmActions ~= false,
		uiScale = Scribe.Number(SettingsConfig.uiScale or 1, {
			Min = Schema.uiScale.min,
			Max = Schema.uiScale.max,
		}),
		musicVolume = Scribe.Number(SettingsConfig.musicVolume, {
			Min = Schema.musicVolume.min,
			Max = Schema.musicVolume.max,
		}),
		fpsCap = Scribe.Enum(SettingsConfig.fpsCap, Schema.fpsCaps),
		fpsCapSkipped = Scribe.SetOf(Scribe.String("")),
		showSpectatorCount = SettingsConfig.showSpectatorCount == true,
		keyOverlay = SettingsConfig.keyOverlay == true,
		winMessages = SettingsConfig.winMessages ~= false,
		-- Retain the field for places using older packages with the same profile.
		legitWinMessagesOnly = false,
		ringSelectDetailedProgress = RingSelectConfig.detailedProgress,
		checkpointCamera = SettingsConfig.checkpointCamera ~= false,
		checkpointButtons = SettingsConfig.checkpointButtons ~= false,
		checkpointLighting = SettingsConfig.checkpointLighting ~= false,
		checkpointBoosts = SettingsConfig.checkpointBoosts ~= false,
		checkpointObjects = SettingsConfig.checkpointObjects ~= false,
		autoSaveRuns = SettingsConfig.autoSaveRuns == true,
		autoSaveSlot = Scribe.Int(SettingsConfig.autoSaveSlot or 1, {
			Min = Schema.autoSaveSlot.min,
			Max = Schema.autoSaveSlot.max,
		}),
		checkpointTransparency = Scribe.Number(SettingsConfig.checkpointTransparency or 0.5, {
			Min = Schema.checkpointTransparency.min,
			Max = Schema.checkpointTransparency.max,
		}),
		keybinds = {
			quickRestart = Scribe.String(SettingsConfig.keybinds.quickRestart),
			cornerFlipKeyboard = Scribe.String(SettingsConfig.keybinds.cornerFlipKeyboard),
			cornerFlipController = Scribe.String(SettingsConfig.keybinds.cornerFlipController),
			allJumpsPlace = Scribe.String(SettingsConfig.keybinds.allJumpsPlace),
			allJumpsTeleport = Scribe.String(SettingsConfig.keybinds.allJumpsTeleport),
			allJumpsRemove = Scribe.String(SettingsConfig.keybinds.allJumpsRemove),
			fpsIncrease = Scribe.String(SettingsConfig.keybinds.fpsIncrease),
			fpsDecrease = Scribe.String(SettingsConfig.keybinds.fpsDecrease),
			quickRestartController = Scribe.String(
				SettingsConfig.keybinds.quickRestartController or ""
			),
			allJumpsPlaceController = Scribe.String(
				SettingsConfig.keybinds.allJumpsPlaceController or ""
			),
			allJumpsTeleportController = Scribe.String(
				SettingsConfig.keybinds.allJumpsTeleportController or ""
			),
			allJumpsRemoveController = Scribe.String(
				SettingsConfig.keybinds.allJumpsRemoveController or ""
			),
			menu = Scribe.String(SettingsConfig.keybinds.menu or ""),
			spectate = Scribe.String(SettingsConfig.keybinds.spectate or ""),
			checkpoints = Scribe.String(SettingsConfig.keybinds.checkpoints or ""),
			resetObjects = Scribe.String(SettingsConfig.keybinds.resetObjects or ""),
			spectatePrevious = Scribe.String(SettingsConfig.keybinds.spectatePrevious or ""),
			spectateNext = Scribe.String(SettingsConfig.keybinds.spectateNext or ""),
			spectatePreviousController = Scribe.String(
				SettingsConfig.keybinds.spectatePreviousController or ""
			),
			spectateNextController = Scribe.String(
				SettingsConfig.keybinds.spectateNextController or ""
			),
			emotes = Scribe.DictOf(Scribe.String(""), { MaxKeys = 32, MaxKeyLength = 32 }),
		},
		custom = {
			toggles = Scribe.DictOf(false, CUSTOM_LIMITS),
			numbers = Scribe.DictOf(Scribe.Number(0), CUSTOM_LIMITS),
			choices = Scribe.DictOf(Scribe.String(""), CUSTOM_LIMITS),
		},
	},
}

return Template
