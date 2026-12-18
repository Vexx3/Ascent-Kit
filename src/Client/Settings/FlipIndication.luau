const Players = game:GetService("Players")
const RunService = game:GetService("RunService")
const Workspace = game:GetService("Workspace")

const Framework = require("@Client/ClientObjects/Framework")
const SettingsConfig = require("@Config/Settings")
const VisualsConfig = require("@Config/Visuals")

const SCAN_INTERVAL = 0.1
const LOOK = VisualsConfig.flipIndication
const BODY_COLOR = if LOOK ~= nil then LOOK.body else Color3.new(0, 0, 0)
const EDGE_COLOR = if LOOK ~= nil then LOOK.edges else Color3.new(1, 1, 1)
const EDGE_THICKNESS = 0.04
const HEAD_SCALE = 1.2
const CONE_HEIGHT = 0.55
const CONE_RADIUS = 0.4
const MOVING = 0.1

type Ghost = {
	character: Model,
	model: Model,
	parts: { [BasePart]: BasePart },
}

const localPlayer = Players.LocalPlayer
const gameSettings = UserSettings():GetService("UserGameSettings")

const overlap = OverlapParams.new()
overlap.CollisionGroup = ""

local enabled = SettingsConfig.flipIndication ~= false
local ghost: Ghost? = nil
local flipPart: BasePart? = nil
local destination: BasePart? = nil
local nextScan = 0
local started = false
local renderConnection: RBXScriptConnection? = nil

const FlipIndication = {}

const function block(name: string, size: Vector3, color: Color3, parent: Instance): Part
	const part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

const function build(character: Model): Ghost
	const model = Instance.new("Model")
	model.Name = "FlipIndication"

	const parts: { [BasePart]: BasePart } = {}
	for _, child in character:GetChildren() do
		if not child:IsA("BasePart") or child.Name == "HumanoidRootPart" then
			continue
		end
		const isHead = child.Name == "Head"
		const size = if isHead then Vector3.one * child.Size.Y * HEAD_SCALE else child.Size
		const copy = block(child.Name, size, BODY_COLOR, model)
		const edges = Instance.new("SelectionBox")
		edges.Adornee = copy
		edges.Color3 = EDGE_COLOR
		edges.LineThickness = EDGE_THICKNESS
		edges.SurfaceTransparency = 1
		edges.Parent = copy
		parts[child] = copy

		if isHead then
			const cone = Instance.new("ConeHandleAdornment")
			cone.Adornee = copy
			cone.CFrame = CFrame.new(0, 0, -size.Z / 2)
			cone.Height = size.Y * CONE_HEIGHT
			cone.Radius = size.Y * CONE_RADIUS
			cone.Color3 = EDGE_COLOR
			cone.Parent = copy
		end
	end

	return { character = character, model = model, parts = parts }
end

const function hide(): ()
	if ghost ~= nil and ghost.model.Parent ~= nil then
		ghost.model.Parent = nil
	end
end

const function forget(): ()
	if ghost ~= nil then
		ghost.model:Destroy()
		ghost = nil
	end
	flipPart = nil
	destination = nil
	nextScan = 0
end

const function findFlip(torso: BasePart): (BasePart?, BasePart?)
	for _, part in Workspace:GetPartsInPart(torso, overlap) do
		const target = Framework.flipTarget(part)
		if target ~= nil then
			return part, target
		end
	end
	return nil, nil
end

const function settledFacing(landing: CFrame, humanoid: Humanoid): CFrame
	local facing: Vector3? = nil
	const camera = Workspace.CurrentCamera
	if gameSettings.RotationType == Enum.RotationType.CameraRelative and camera ~= nil then
		facing = camera.CFrame.LookVector
	elseif humanoid.AutoRotate and humanoid.MoveDirection.Magnitude > MOVING then
		facing = humanoid.MoveDirection
	end
	if facing == nil then
		return landing
	end
	const flat = Vector3.new(facing.X, 0, facing.Z)
	if flat.Magnitude < 1e-3 then
		return landing
	end
	return CFrame.lookAt(landing.Position, landing.Position + flat.Unit)
end

const function isCurrent(current: Ghost, character: Model): boolean
	if current.character ~= character then
		return false
	end
	for source in current.parts do
		if source.Parent ~= character then
			return false
		end
	end
	return true
end

const function step(): ()
	const character = localPlayer.Character
	const torso = if character ~= nil then character:FindFirstChild("Torso") else nil
	const humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
	if
		character == nil
		or torso == nil
		or not torso:IsA("BasePart")
		or humanoid == nil
		or humanoid.Health <= 0
	then
		hide()
		return
	end

	const now = os.clock()
	if now >= nextScan then
		nextScan = now + SCAN_INTERVAL
		flipPart, destination = findFlip(torso)
	end
	const from = flipPart
	const to = destination
	if from == nil or to == nil or from.Parent == nil or to.Parent == nil then
		hide()
		return
	end

	const existing = ghost
	local current: Ghost
	if existing ~= nil and isCurrent(existing, character) then
		current = existing
	else
		if existing ~= nil then
			existing.model:Destroy()
		end
		current = build(character)
		ghost = current
	end

	local landing = (to.CFrame * CFrame.Angles(0, math.pi, 0))
		* from.CFrame:ToObjectSpace(torso.CFrame)
	landing = settledFacing(landing, humanoid)
	const fromTorso = torso.CFrame:Inverse()
	for source, copy in current.parts do
		copy.CFrame = landing * fromTorso * source.CFrame
	end
	if current.model.Parent ~= Workspace.CurrentCamera then
		current.model.Parent = Workspace.CurrentCamera
	end
end

function FlipIndication.setEnabled(value: boolean): ()
	enabled = value
	if not started then
		return
	end
	if value and renderConnection == nil then
		renderConnection = RunService.PreRender:Connect(step)
	elseif not value and renderConnection ~= nil then
		renderConnection:Disconnect()
		renderConnection = nil
		forget()
	end
end

function FlipIndication.start(): ()
	if started then
		return
	end
	started = true
	localPlayer.CharacterRemoving:Connect(forget)
	FlipIndication.setEnabled(enabled)
end

return FlipIndication
