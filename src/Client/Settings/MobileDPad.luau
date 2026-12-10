const Players = game:GetService("Players")

const ConfigTypes = require("@Shared/ConfigTypes")
const PlayerModule = require("@Client/PlayerModule")

type MobileDPadMode = ConfigTypes.MobileDPadMode

const MobileDPad = {}

const CONFIGURATION_NAME = "KitConfiguration"
const ATTRIBUTE = "MobileDPad"

const ATTRIBUTE_VALUES: { [string]: string } = {
	["Off"] = "off",
	["Mode 1"] = "m1",
	["Mode 2"] = "m2",
}

type Controls = {
	OnTouchMovementModeChange: (Controls) -> (),
}

type PlayerModule = {
	controls: Controls,
}

const localPlayer = Players.LocalPlayer

const function refreshControlsAsync(): ()
	const loaded = PlayerModule.find()
	const controls = if loaded ~= nil then (loaded :: PlayerModule).controls else nil
	if controls ~= nil then
		controls:OnTouchMovementModeChange()
	end
end

function MobileDPad.apply(mode: MobileDPadMode): ()
	const value = ATTRIBUTE_VALUES[mode]
	if value == nil then
		return
	end

	const configuration = localPlayer:FindFirstChild(CONFIGURATION_NAME)
	if configuration == nil then
		return
	end
	configuration:SetAttribute(ATTRIBUTE, value)

	task.spawn(refreshControlsAsync)
end

return MobileDPad
