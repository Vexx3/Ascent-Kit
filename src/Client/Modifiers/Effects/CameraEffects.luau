const Players = game:GetService("Players")
const RunService = game:GetService("RunService")
const Workspace = game:GetService("Workspace")

const ConfigTypes = require("@Shared/ConfigTypes")

type Settings = ConfigTypes.ModifierSettings

const AFTER_CAMERA = Enum.RenderPriority.Camera.Value + 1

const localPlayer = Players.LocalPlayer
local bindings = 0

const CameraEffects = {}

const function bindAfterCamera(step: (deltaTime: number, camera: Camera) -> ()): () -> ()
	bindings += 1
	const name = `AscentModifier{bindings}`
	RunService:BindToRenderStep(name, AFTER_CAMERA, function(deltaTime)
		if const camera = Workspace.CurrentCamera then
			step(deltaTime, camera)
		end
	end)
	return function()
		RunService:UnbindFromRenderStep(name)
	end
end

function CameraEffects.spin(settings: Settings): () -> ()
	const speed = math.rad(settings.degreesPerSecond or 40)
	return bindAfterCamera(function(deltaTime, camera)
		const pivot = camera.Focus.Position
		camera.CFrame = CFrame.new(pivot)
			* CFrame.Angles(0, speed * deltaTime, 0)
			* CFrame.new(-pivot)
			* camera.CFrame
	end)
end

function CameraEffects.lowFieldOfView(settings: Settings): () -> ()
	const fieldOfView = math.clamp(settings.fieldOfView or 40, 1, 120)
	const camera = Workspace.CurrentCamera
	const before = if camera ~= nil then camera.FieldOfView else 70
	const unbind = bindAfterCamera(function(_, current)
		current.FieldOfView = fieldOfView
	end)
	return function()
		unbind()
		if const current = Workspace.CurrentCamera then
			current.FieldOfView = before
		end
	end
end

function CameraEffects.earthquake(settings: Settings): () -> ()
	const everyMin = math.max(settings.everyMin or 6, 0.5)
	const everyMax = math.max(settings.everyMax or 12, everyMin)
	const lasts = math.max(settings.lasts or 2.5, 0)
	const strength = math.max(settings.strength or 1.2, 0)
	const random = Random.new()

	local nextQuake = os.clock() + random:NextNumber(everyMin, everyMax)
	local quakeEnds = 0
	local heldAt: Vector3? = nil
	return bindAfterCamera(function(_, camera)
		const now = os.clock()
		if heldAt == nil and now >= nextQuake then
			heldAt = camera.CFrame.Position
			quakeEnds = now + lasts
		end
		const position = heldAt
		if position == nil then
			return
		end
		if now >= quakeEnds then
			heldAt = nil
			nextQuake = now + random:NextNumber(everyMin, everyMax)
			return
		end
		const shake = Vector3.new(
			random:NextNumber(-1, 1),
			random:NextNumber(-1, 1),
			random:NextNumber(-1, 1)
		) * strength
		camera.CFrame = camera.CFrame.Rotation + position + shake
	end)
end

function CameraEffects.firstPerson(_settings: Settings): () -> ()
	const before = localPlayer.CameraMode
	localPlayer.CameraMode = Enum.CameraMode.LockFirstPerson
	return function()
		localPlayer.CameraMode = before
	end
end

return CameraEffects
