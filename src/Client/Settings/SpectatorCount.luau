const Players = game:GetService("Players")

const Formatting = require("@Shared/Formatting")
const Instances = require("@Shared/Instances")
const MessagesConfig = require("@Config/Messages")
const PlayerAttributes = require("@Shared/PlayerAttributes")
const Screens = require("@Client/UI/Screens")

const localPlayer = Players.LocalPlayer
local connection: RBXScriptConnection? = nil

const SpectatorCount = {}

const function findLabel(): TextLabel?
	const hud = Screens.find("HUD")
	return Instances.findLabel(hud, "SpectatorsLabel", true)
end

const function update(): ()
	const label = findLabel()
	const template = MessagesConfig.settingsMenu.spectatorCount
	if label ~= nil and template ~= nil then
		label.Text = Formatting.fill(
			template,
			{ Count = tostring(PlayerAttributes.spectatorCount(localPlayer)) }
		)
	end
end

function SpectatorCount.setEnabled(enabled: boolean): ()
	const showing = enabled and MessagesConfig.settingsMenu.spectatorCount ~= nil
	const label = findLabel()
	if label ~= nil then
		label.Visible = showing
	end
	if not showing then
		if connection ~= nil then
			connection:Disconnect()
			connection = nil
		end
		return
	end
	if connection == nil then
		connection = PlayerAttributes.changed(localPlayer, "SpectatorCount"):Connect(update)
	end
	update()
end

return SpectatorCount
