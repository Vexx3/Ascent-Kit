const CoreGui = game:GetService("CoreGui")
const RunService = game:GetService("RunService")

const PluginSettings = require("@Plugin/PluginSettings")
const RingCameras = require("@Plugin/RingCameras")

const COLOR = Color3.fromRGB(255, 196, 0)
const FIELD_OF_VIEW = 70
const ASPECT = 16 / 9
const FRAME_DISTANCE = 8
const ARROW_HEAD = 1.5
const POLL_SECONDS = 1

type Guide = {
	folder: Folder,
	areaId: string,
}

local holder: Folder? = nil
const drawn: { [BasePart]: Guide? } = {}
local started = false

const CameraGuides = {}

const function line(parent: Instance, part: BasePart, from: Vector3, to: Vector3): ()
	const adornment = Instance.new("LineHandleAdornment")
	adornment.Adornee = part
	adornment.CFrame = CFrame.lookAt(from, to)
	adornment.Length = (to - from).Magnitude
	adornment.Thickness = 2
	adornment.Color3 = COLOR
	adornment.AlwaysOnTop = true
	adornment.Parent = parent
end

const function draw(parent: Instance, part: BasePart, areaId: string): Folder
	const folder = Instance.new("Folder")
	folder.Name = areaId

	const halfHeight = FRAME_DISTANCE * math.tan(math.rad(FIELD_OF_VIEW / 2))
	const halfWidth = halfHeight * ASPECT
	const corners = {
		Vector3.new(-halfWidth, halfHeight, -FRAME_DISTANCE),
		Vector3.new(halfWidth, halfHeight, -FRAME_DISTANCE),
		Vector3.new(halfWidth, -halfHeight, -FRAME_DISTANCE),
		Vector3.new(-halfWidth, -halfHeight, -FRAME_DISTANCE),
	}
	for index, corner in corners do
		line(folder, part, Vector3.zero, corner)
		line(folder, part, corner, corners[index % #corners + 1])
	end

	const shaftEnd = Vector3.new(0, 0, -(FRAME_DISTANCE - ARROW_HEAD))
	line(folder, part, Vector3.zero, shaftEnd)
	const head = Instance.new("ConeHandleAdornment")
	head.Adornee = part
	head.CFrame = CFrame.new(shaftEnd)
	head.Height = ARROW_HEAD
	head.Radius = ARROW_HEAD / 2.5
	head.Color3 = COLOR
	head.AlwaysOnTop = true
	head.Parent = folder

	const label = Instance.new("BillboardGui")
	label.Adornee = part
	label.AlwaysOnTop = true
	label.Size = UDim2.fromOffset(160, 20)
	label.StudsOffsetWorldSpace = Vector3.new(0, 1.5, 0)
	label.Parent = folder
	const text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.FontFace = Font.fromEnum(Enum.Font.SourceSansBold)
	text.TextSize = 16
	text.TextColor3 = COLOR
	text.TextStrokeTransparency = 0.3
	text.Text = areaId
	text.Parent = label

	folder.Parent = parent
	return folder
end

function CameraGuides.sync(): ()
	const parent = holder
	if parent == nil then
		return
	end

	const wanted: { [BasePart]: string } = {}
	-- A plugin runs inside a playtest too, where the guides would be drawn over
	-- the game being tested.
	if PluginSettings.cameraGuides() and RunService:IsEdit() then
		for _, camera in RingCameras.all() do
			wanted[camera.part] = camera.areaId
		end
	end

	for part, guide in drawn do
		if wanted[part] ~= guide.areaId then
			guide.folder:Destroy()
			drawn[part] = nil
		end
	end
	for part, areaId in wanted do
		if drawn[part] == nil then
			drawn[part] = { folder = draw(parent, part, areaId), areaId = areaId }
		end
	end
end

function CameraGuides.start(): ()
	if started then
		return
	end
	started = true

	const folder = Instance.new("Folder")
	folder.Name = "AscentRingCameraGuides"
	folder.Archivable = false
	folder.Parent = CoreGui
	holder = folder

	task.spawn(function()
		while holder == folder do
			CameraGuides.sync()
			task.wait(POLL_SECONDS)
		end
	end)
end

function CameraGuides.destroy(): ()
	if holder ~= nil then
		holder:Destroy()
		holder = nil
	end
	table.clear(drawn)
	started = false
end

return CameraGuides
