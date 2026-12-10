const BackpackFilters = require("@Client/BackpackFilters")
const ConfigTypes = require("@Shared/ConfigTypes")
const CosmeticsVisibility = require("@Client/Cosmetics/CosmeticsVisibility")
const FlipIndication = require("@Client/Settings/FlipIndication")
const HideUI = require("@Client/Settings/HideUI")
const KeyOverlay = require("@Client/Settings/KeyOverlay")
const MenuTypes = require("@Client/Settings/Menu/MenuTypes")
const MessagesConfig = require("@Config/Messages")
const PerformanceStats = require("@Client/Settings/PerformanceStats")
const Schema = require("@Shared/Settings/Schema")
const SettingsController = require("@Client/Settings/Menu/SettingsController")
const SettingsEffects = require("@Client/Settings/Menu/SettingsEffects")
const SpectatorCount = require("@Client/Settings/SpectatorCount")
const Theme = require("@Client/UI/Theme")

type Stat = { word: string, key: ConfigTypes.SettingKey, apply: (boolean) -> () }

const STAT_WORDS = { fps = "FPS", ping = "Ping", labels = "Show Labels", none = "Off" }

const function setupPerformanceStats(context: MenuTypes.BindContext): ()
	const row = context.settingsMenu:FindFirstChild("PerformanceStats", true)
	const container = if row ~= nil then row:FindFirstChild("OptionsFrame") else nil
	if container == nil or not container:IsA("GuiObject") then
		return
	end
	const words = MessagesConfig.settingsMenu.performanceStats or STAT_WORDS
	const stats: { Stat } = {
		{ word = words.fps, key = "fpsDisplay", apply = PerformanceStats.setFps },
		{ word = words.ping, key = "pingDisplay", apply = PerformanceStats.setPing },
		{ word = words.labels, key = "statsLabels", apply = PerformanceStats.setLabels },
	}
	const options: { string } = {}
	for _, stat in stats do
		table.insert(options, stat.word)
	end
	const function summary(ticked: { string }): string
		const shown: { string } = {}
		for _, word in ticked do
			if word ~= words.labels then
				table.insert(shown, word)
			end
		end
		return if #shown > 0 then table.concat(shown, ", ") else words.none
	end
	const setTicked = context.bindChecklist(container, options, words.none, function(option, ticked)
		for _, stat in stats do
			if stat.word == option then
				stat.apply(ticked)
				SettingsController.set(stat.key, ticked)
			end
		end
	end, summary)
	if setTicked == nil then
		return
	end
	for _, stat in stats do
		context.register(stat.key, function(value: unknown)
			if type(value) == "boolean" then
				setTicked(stat.word, value)
				stat.apply(value)
			end
		end)
	end
end

const Visual: { MenuTypes.SettingDef } = {
	{
		type = "toggle",
		frame = "Transparent",
		key = "transparentAccessories",
		onChanged = CosmeticsVisibility.setTransparentAccessories,
	},
	{ type = "custom", setup = setupPerformanceStats },
	{
		type = "toggle",
		frame = "KeyOverlay",
		key = "keyOverlay",
		pcOnly = true,
		onChanged = KeyOverlay.setEnabled,
	},
	{
		type = "toggle",
		frame = "ShowSpectatorCount",
		key = "showSpectatorCount",
		onChanged = SpectatorCount.setEnabled,
	},
	{
		type = "toggle",
		frame = "HideTimer",
		key = "hideTimer",
		onChanged = SettingsEffects.applyHideTimer,
	},
	{
		type = "toggle",
		frame = "HideUI",
		key = "hideUI",
		onChanged = HideUI.setEnabled,
	},
	{
		type = "toggle",
		frame = "FlipIndication",
		key = "flipIndication",
		onChanged = FlipIndication.setEnabled,
	},
	{
		type = "toggle",
		frame = "HideDisabledItems",
		key = "hideDisabledItems",
		onChanged = BackpackFilters.setHideDisabled,
	},
	{
		type = "toggle",
		frame = "ReduceMotion",
		key = "reduceMotion",
		onChanged = Theme.setReducedMotion,
	},
	{
		type = "slider",
		frame = "InterfaceScale",
		key = "uiScale",
		min = Schema.uiScale.min,
		max = Schema.uiScale.max,
		increment = Schema.uiScaleStep,
		defaultValue = 1,
		formatValue = function(value)
			const digits = string.gsub(string.format("%.2f", value), "%.?0+$", "")
			return `{digits}x`
		end,
		onChanged = Theme.setScale,
	},
}

return Visual
