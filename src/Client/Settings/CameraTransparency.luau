const RunService = game:GetService("RunService")

const PlayerModule = require("@Client/PlayerModule")

type TransparencyController = {
	cachedParts: { [Instance]: boolean },
	lastTransparency: number?,
}

type Cameras = {
	activeTransparencyController: TransparencyController?,
}

type PlayerModule = {
	GetCameras: (self: PlayerModule) -> Cameras,
}

const BINDING = "AscentCameraTransparency"
-- Engine properties store floats, while the controller caches a Luau number.
const TRANSPARENCY_EPSILON = 0.0001
local started = false

const CameraTransparency = {}

function CameraTransparency.startAsync(): ()
	if started then
		return
	end
	started = true
	const loaded = PlayerModule.waitAsync()
	if loaded == nil then
		return
	end
	const cameras = (loaded :: PlayerModule):GetCameras()
	if not started then
		return
	end

	RunService:BindToRenderStep(BINDING, Enum.RenderPriority.Camera.Value + 1, function()
		const controller = cameras.activeTransparencyController
		if controller == nil then
			return
		end
		const expected = controller.lastTransparency
		if expected == nil then
			return
		end
		for instance in controller.cachedParts do
			if instance:IsA("BasePart") or instance:IsA("Decal") then
				if
					math.abs(instance.LocalTransparencyModifier - expected) > TRANSPARENCY_EPSILON
				then
					const visual = (instance :: unknown) :: { LocalTransparencyModifier: number }
					visual.LocalTransparencyModifier = expected
				end
			end
		end
	end)
end

function CameraTransparency.destroy(): ()
	started = false
	RunService:UnbindFromRenderStep(BINDING)
end

return CameraTransparency
