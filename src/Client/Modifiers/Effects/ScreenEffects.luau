--[=[
	Effects drawn over the screen. Post effects go under the camera, where
	LightingManager cannot clear them with a tower's lighting; Tunnel Vision is
	cloned from `HUD > TunnelVision`.
]=]

const Workspace = game:GetService("Workspace")

const ConfigTypes = require("@Shared/ConfigTypes")
const Instances = require("@Shared/Instances")
const Screens = require("@Client/UI/Screens")
const WarnOnce = require("@Client/UI/WarnOnce")

type Settings = ConfigTypes.ModifierSettings

const warnMissing = WarnOnce.forPrefix("ScreenEffects:")

const ScreenEffects = {}

const function underCamera(effect: PostEffect): () -> ()
	effect.Name = "AscentModifier"
	effect.Parent = Workspace.CurrentCamera
	return function()
		effect:Destroy()
	end
end

function ScreenEffects.blur(settings: Settings): () -> ()
	const blur = Instance.new("BlurEffect")
	blur.Size = math.clamp(settings.size or 10, 0, 56)
	return underCamera(blur)
end

function ScreenEffects.noColors(_settings: Settings): () -> ()
	const correction = Instance.new("ColorCorrectionEffect")
	correction.Saturation = -1
	return underCamera(correction)
end

function ScreenEffects.darkness(settings: Settings): () -> ()
	const correction = Instance.new("ColorCorrectionEffect")
	correction.Brightness = math.clamp(settings.brightness or -0.35, -1, 1)
	correction.Contrast = math.clamp(settings.contrast or 0.1, -1, 1)
	return underCamera(correction)
end

function ScreenEffects.tunnelVision(settings: Settings): () -> ()
	const hud = Screens.find("HUD")
	const template = if hud ~= nil then hud:FindFirstChild("TunnelVision") else nil
	if hud == nil or template == nil or not template:IsA("GuiObject") then
		warnMissing(
			"TunnelVision",
			"HUD has no TunnelVision frame, so the Tunnel Vision modifier shows nothing."
		)
		return function() end
	end
	-- Divided by the UI Scale setting's own scale, which would otherwise make
	-- the hole bigger for a player who turned it up.
	const size = math.clamp(settings.size or 0.5, 0.05, 1) / Instances.offsetScale(hud)
	const circle = template:Clone()
	circle.Name = "TunnelVisionActive"
	circle.Size = UDim2.fromScale(size, size)
	circle.Visible = true
	circle.Parent = hud
	return function()
		circle:Destroy()
	end
end

return ScreenEffects
