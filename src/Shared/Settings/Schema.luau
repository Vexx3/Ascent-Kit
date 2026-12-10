const ConfigTypes = require("@Shared/ConfigTypes")
const ProjectConfig = require("@Config/Project")

const QUICK_RESET_STEP = 0.5
const QUICK_RESET_MAX = ProjectConfig.timings.maximumQuickResetDelay

const UI_SCALE_STEP = 0.05

const FPS_CAP_OFF = "Off"

const function fpsCapOptions(): { string }
	const options = { FPS_CAP_OFF }
	const rates = ProjectConfig.fpsCaps
	if type(rates) ~= "table" then
		warn(
			"Config > Project has no fpsCaps, so the FPS Cap setting offers only Off. "
				.. "Add `fpsCaps = { 60, 75, 90, 144, 165, 240 }` to offer frame rates."
		)
		return options
	end

	for _, rate in rates do
		if type(rate) ~= "number" or not math.isfinite(rate) or rate <= 0 or rate % 1 ~= 0 then
			warn(`Config > Project.fpsCaps has {tostring(rate)}, which is not a whole frame rate.`)
			continue
		end
		table.insert(options, tostring(rate))
	end
	return options
end

export type Range = {
	min: number,
	max: number,
}

const function loadingBehavior(value: ConfigTypes.TowerLoadingBehavior): string
	return value
end

const function invisibleMode(value: ConfigTypes.InvisiblePlayerMode): string
	return value
end

const function hideCosmeticsMode(value: ConfigTypes.HideCosmeticsMode): string
	return value
end

const function visualizerMode(value: ConfigTypes.AudioVisualizerMode): string
	return value
end

const function mobileDPadMode(value: ConfigTypes.MobileDPadMode): string
	return value
end

const function restartMode(value: ConfigTypes.RestartMode): string
	return value
end

const function keybindAction(value: ConfigTypes.KeybindAction): string
	return value
end

const Schema = {
	towerLoadingBehaviors = {
		loadingBehavior("Load All"),
		loadingBehavior("Unload Towers"),
		loadingBehavior("Unload All"),
	},
	invisiblePlayerModes = {
		invisibleMode("Off"),
		invisibleMode("Not Friended"),
		invisibleMode("Everyone Else"),
		invisibleMode("Near"),
		invisibleMode("You"),
	},
	restartModes = {
		restartMode("Hold"),
		restartMode("Double Tap"),
		restartMode("Off"),
	},
	mobileDPadModes = {
		mobileDPadMode("Off"),
		mobileDPadMode("Mode 1"),
		mobileDPadMode("Mode 2"),
	},
	hideCosmeticsModes = {
		hideCosmeticsMode("Off"),
		hideCosmeticsMode("Everyone Else"),
		hideCosmeticsMode("Yours"),
		hideCosmeticsMode("All"),
	},
	audioVisualizerModes = {
		visualizerMode("Off"),
		visualizerMode("Low"),
		visualizerMode("Medium"),
		visualizerMode("High"),
		visualizerMode("OMG Why"),
		visualizerMode("AAAAA"),
	},
	keybindActions = {
		keybindAction("quickRestart"),
		keybindAction("cornerFlipKeyboard"),
		keybindAction("cornerFlipController"),
		keybindAction("allJumpsPlace"),
		keybindAction("allJumpsTeleport"),
		keybindAction("allJumpsRemove"),
		keybindAction("fpsIncrease"),
		keybindAction("fpsDecrease"),
		keybindAction("quickRestartController"),
		keybindAction("allJumpsPlaceController"),
		keybindAction("allJumpsTeleportController"),
		keybindAction("allJumpsRemoveController"),
		keybindAction("menu"),
		keybindAction("spectate"),
		keybindAction("checkpoints"),
		keybindAction("resetObjects"),
		keybindAction("spectatePrevious"),
		keybindAction("spectateNext"),
		keybindAction("spectatePreviousController"),
		keybindAction("spectateNextController"),
	},

	fpsCapOff = FPS_CAP_OFF,
	fpsCaps = fpsCapOptions(),

	emoteKeybinds = ProjectConfig.emotes,

	quickResetStep = QUICK_RESET_STEP,
	quickResetDelay = { min = 0, max = QUICK_RESET_MAX } :: Range,
	-- Older saves hold an Off a step past the longest hold, from before Off
	-- was a restart mode, so this is wider and never clamps a value away.
	quickResetDelaySaved = { min = 0, max = math.max(10, QUICK_RESET_MAX + QUICK_RESET_STEP) } :: Range,
	keyDisplayLimit = { min = 0, max = 20 } :: Range,
	musicVolume = { min = 0, max = 2 } :: Range,
	checkpointTransparency = { min = 0, max = 1 } :: Range,
	uiScaleStep = UI_SCALE_STEP,
	uiScale = { min = 0.5, max = 1.5 } :: Range,
	autoSaveSlot = { min = 1, max = 30 } :: Range,

	booleanSettings = {
		"restartOnDeath",
		"highFPSPhysicsFix",
		"alignmentButtons",
		"emoteButtons",
		"fpsDisplay",
		"pingDisplay",
		"statsLabels",
		"hideTimer",
		"hideUI",
		"flipIndication",
		"extendedCompletions",
		"disableProgress",
		"hideDisabledItems",
		"hideBubbleChat",
		"alignmentDot",
		"transparentAccessories",
		"ringSelectDetailedProgress",
		"checkpointCamera",
		"checkpointButtons",
		"checkpointLighting",
		"checkpointBoosts",
		"checkpointObjects",
		"autoSaveRuns",
		"reduceMotion",
		"showSpectatorCount",
		"keyOverlay",
		"winMessages",
		"legitWinMessagesOnly",
		"confirmActions",
	},
}

Schema.numberSettings = {
	{ key = "quickResetDelay", range = Schema.quickResetDelay, whole = false },
	{ key = "keyDisplayLimit", range = Schema.keyDisplayLimit, whole = true },
	{ key = "musicVolume", range = Schema.musicVolume, whole = false },
	{ key = "checkpointTransparency", range = Schema.checkpointTransparency, whole = false },
	{ key = "uiScale", range = Schema.uiScale, whole = false },
	{ key = "autoSaveSlot", range = Schema.autoSaveSlot, whole = true },
}

Schema.choiceSettings = {
	{ key = "towerLoadingBehavior", options = Schema.towerLoadingBehaviors },
	{ key = "invisiblePlayers", options = Schema.invisiblePlayerModes },
	{ key = "hideCosmetics", options = Schema.hideCosmeticsModes },
	{ key = "audioVisualizer", options = Schema.audioVisualizerModes },
	{ key = "fpsCap", options = Schema.fpsCaps },
	{ key = "mobileDPad", options = Schema.mobileDPadModes },
	{ key = "restartMode", options = Schema.restartModes },
}

function Schema.allows(options: { string }, value: string): boolean
	return table.find(options, value) ~= nil
end

function Schema.fpsCapSkips(values: { string }): { string }
	const skips: { string } = {}
	for _, option in Schema.fpsCaps do
		if option ~= FPS_CAP_OFF and table.find(values, option) ~= nil then
			table.insert(skips, option)
		end
	end
	return skips
end

return table.freeze(Schema)
