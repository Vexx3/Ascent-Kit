const MenuTypes = require("@Client/Settings/Menu/MenuTypes")
const MusicVolume = require("@Client/Settings/MusicVolume")
const Schema = require("@Shared/Settings/Schema")
const SettingsController = require("@Client/Settings/Menu/SettingsController")
const SettingsEffects = require("@Client/Settings/Menu/SettingsEffects")

const function setupMusicVolume(context: MenuTypes.BindContext): ()
	const settingFrame, label = context.findSettingParts(context.settingsMenu, "MusicVolume")
	if settingFrame == nil then
		return
	end

	const function applyVolume(step: number): number
		const rawVolume = MusicVolume.volumeAt(step)
		const manager = SettingsEffects.getMusicManager()
		if manager ~= nil then
			manager.SoundGroup:SetAttribute("OriginalVolume", rawVolume)
			if not manager.Muted then
				manager.SoundGroup.Volume = rawVolume
			end
		end
		return rawVolume
	end

	const setter = context.bindSlider(
		settingFrame,
		MusicVolume.slider(),
		label,
		MusicVolume.label,
		function(step)
			SettingsController.set("musicVolume", applyVolume(step))
		end
	)

	context.register("musicVolume", function(rawValue: unknown)
		if setter == nil then
			return
		end
		if type(rawValue) ~= "number" then
			return
		end
		const step = MusicVolume.nearestStep(rawValue)
		setter(step)
		applyVolume(step)
	end)
end

const function setupAudioVisualizer(context: MenuTypes.BindContext): ()
	const settingFrame = context.settingsMenu:FindFirstChild("AudioVisualizer", true)
	const button = if settingFrame ~= nil then settingFrame:FindFirstChild("OptionsFrame") else nil
	if button == nil or not button:IsA("GuiObject") then
		return
	end
	const setter = context.bindDropdown(button, Schema.audioVisualizerModes, function(selected)
		SettingsEffects.applyAudioVisualizer(selected)
		SettingsController.set("audioVisualizer", selected)
	end)
	context.register("audioVisualizer", function(rawValue: unknown)
		if setter == nil or type(rawValue) ~= "string" then
			return
		end
		setter(rawValue)
		SettingsEffects.applyAudioVisualizer(rawValue)
	end)
end

const Audio: { MenuTypes.SettingDef } = {
	{ type = "custom", setup = setupMusicVolume },
	{ type = "custom", setup = setupAudioVisualizer },
}

return Audio
