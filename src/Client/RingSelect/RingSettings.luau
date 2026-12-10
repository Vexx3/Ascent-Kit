const BlinkClient = require("@SharedNetwork/BlinkClient")
const Instances = require("@Shared/Instances")
const MenuUI = require("@Client/UI/Components/MenuUI")
const MusicVolume = require("@Client/Settings/MusicVolume")
const RingSelectConfig = require("@Config/RingSelect")
const RingSounds = require("@Client/RingSelect/RingSounds")
const SettingSlider = require("@Client/UI/Components/SettingSlider")
const SettingsConfig = require("@Config/Settings")
const Toggle = require("@Client/UI/Components/Toggle")
const Trove = require("@Packages/trove")

const PROGRESS_METERS = { Choice = true, Simple = true, Detailed = true }

const RingSettings = {}

const trove = Trove.new()
local setToggle: ((boolean) -> ())? = nil
local setVolumeStep: ((number) -> ())? = nil
local destroyVolume: (() -> ())? = nil
local changed: ((boolean) -> ())? = nil

local meter = RingSelectConfig.progressMeter or "Choice"
if not PROGRESS_METERS[meter] then
	warn(
		`Config > RingSelect.progressMeter is "{meter}", and has to be "Choice", "Simple" `
			.. 'or "Detailed". The screen lets each player choose.'
	)
	meter = "Choice"
end
const saving = RingSelectConfig.saveSettings ~= false

const function show(detailed: boolean): ()
	const shown = if meter == "Simple" then false elseif meter == "Detailed" then true else detailed
	const set = setToggle
	if set ~= nil then
		set(shown)
	end
	const notify = changed
	if notify ~= nil then
		notify(shown)
	end
end

const function bindMusicVolume(row: Instance): ()
	if not row:IsA("Frame") then
		error(`{row:GetFullName()} must be a Frame`)
	end
	const label = row:FindFirstChild("ValueLabel")
	const setStep, destroySlider = SettingSlider(
		row,
		MusicVolume.slider(),
		if label ~= nil and label:IsA("TextLabel") then label else nil,
		MusicVolume.label,
		function(step)
			const volume = MusicVolume.volumeAt(step)
			RingSounds.setMusicVolume(volume)
			if saving then
				BlinkClient.UpdateSettings.Fire({ musicVolume = volume })
			end
		end
	)
	if setStep == nil then
		error(`{row:GetFullName()} needs a SliderFrame holding a Thumb and a Fill`)
	end
	setVolumeStep = setStep
	destroyVolume = destroySlider
end

function RingSettings.start(screen: ScreenGui, onDetailedChanged: (boolean) -> ()): ()
	changed = onDetailedChanged

	const panel = screen:FindFirstChild("Settings")
	const openButton = screen:FindFirstChild("SettingsButton")
	const toggleRow = if panel ~= nil then panel:FindFirstChild("DetailedProgress", true) else nil
	const volumeRow = if panel ~= nil then panel:FindFirstChild("MusicVolume", true) else nil

	if toggleRow ~= nil and toggleRow:IsA("GuiObject") then
		if meter == "Choice" then
			const switch = Instances.expectChild(toggleRow, "ToggleButton")
			if not switch:IsA("TextButton") then
				error(`{switch:GetFullName()} must be a TextButton`)
			end
			const setValue, destroyToggle = Toggle(switch, function(enabled)
				onDetailedChanged(enabled)
				if saving then
					BlinkClient.UpdateSettings.Fire({ ringSelectDetailedProgress = enabled })
				end
			end, true)
			setToggle = setValue
			trove:Add(destroyToggle :: Trove.Trackable)
		else
			toggleRow.Visible = false
		end
	end
	if volumeRow ~= nil then
		bindMusicVolume(volumeRow)
	end

	if panel ~= nil and panel:IsA("GuiObject") then
		panel.Visible = false
	end
	if openButton ~= nil and openButton:IsA("GuiButton") then
		if panel == nil or (setToggle == nil and volumeRow == nil) then
			openButton.Visible = false
		elseif panel:IsA("GuiObject") then
			trove:Add(openButton.Activated:Connect(function()
				MenuUI.toggle(panel)
			end))
			if const closeButton = Instances.findButton(panel, "CloseButton", true) then
				trove:Add(closeButton.Activated:Connect(function()
					MenuUI.setVisible(panel, false)
				end))
			end
		end
	end

	show(RingSelectConfig.detailedProgress)
	RingSettings.applySavedVolume(SettingsConfig.musicVolume)
end

function RingSettings.applySaved(detailed: boolean): ()
	if saving then
		show(detailed)
	end
end

function RingSettings.applySavedVolume(volume: number): ()
	const set = setVolumeStep
	if set ~= nil then
		set(MusicVolume.nearestStep(volume))
	end
	RingSounds.setMusicVolume(volume)
end

function RingSettings.destroy(): ()
	trove:Clean()
	if destroyVolume ~= nil then
		destroyVolume()
		destroyVolume = nil
	end
	setToggle = nil
	setVolumeStep = nil
	changed = nil
end

return RingSettings
