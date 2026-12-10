const Workspace = game:GetService("Workspace")

const ConfigModules = require("@Plugin/ConfigModules")

type RingCamera = {
	areaId: string,
	part: BasePart,
}

const DEFAULT_FOLDER = "Rings"
const DEFAULT_PART = "Camera"

const FOCUS_DISTANCE = 20

const RingCameras = {}

function RingCameras.names(): (string, string)
	const config = ConfigModules.read("RingSelect")
	const folder = if config ~= nil then config.cameraFolder else nil
	const part = if config ~= nil then config.cameraPartName else nil
	return if type(folder) == "string" and folder ~= "" then folder else DEFAULT_FOLDER,
		if type(part) == "string" and part ~= "" then part else DEFAULT_PART
end

function RingCameras.root(): Instance?
	const folderName = RingCameras.names()
	return Workspace:FindFirstChild(folderName)
end

const function cameraIn(area: Instance, partName: string): RingCamera?
	const part = area:FindFirstChild(partName)
	if part == nil or not part:IsA("BasePart") then
		return nil
	end
	return { areaId = area.Name, part = part }
end

function RingCameras.all(): { RingCamera }
	const folderName, partName = RingCameras.names()
	const root = Workspace:FindFirstChild(folderName)
	const list: { RingCamera } = {}
	if root == nil then
		return list
	end
	for _, area in root:GetChildren() do
		const camera = cameraIn(area, partName)
		if camera ~= nil then
			table.insert(list, camera)
		end
	end
	return list
end

function RingCameras.owning(instance: Instance): RingCamera?
	const folderName, partName = RingCameras.names()
	const root = Workspace:FindFirstChild(folderName)
	if root == nil then
		return nil
	end
	if instance.Parent == root then
		return cameraIn(instance, partName)
	end
	const area = instance.Parent
	if area ~= nil and area.Parent == root and instance.Name == partName then
		return cameraIn(area, partName)
	end
	return nil
end

function RingCameras.lookThrough(part: BasePart): ()
	const camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	camera.CFrame = part.CFrame
	camera.Focus = part.CFrame * CFrame.new(0, 0, -FOCUS_DISTANCE)
end

function RingCameras.moveToView(part: BasePart): ()
	if const camera = Workspace.CurrentCamera then
		part.CFrame = camera.CFrame
	end
end

const function viewingThrough(part: BasePart): boolean
	const camera = Workspace.CurrentCamera
	return camera ~= nil and camera.CFrame:FuzzyEq(part.CFrame, 1e-3)
end

function RingCameras.nextToView(selected: Instance?): RingCamera?
	const cameras = RingCameras.all()
	if #cameras == 0 then
		return nil
	end
	const current = if selected ~= nil then RingCameras.owning(selected) else nil
	if current == nil then
		return cameras[1]
	end
	if not viewingThrough(current.part) then
		return current
	end
	for index, camera in cameras do
		if camera.part == current.part then
			return cameras[index % #cameras + 1]
		end
	end
	return cameras[1]
end

return RingCameras
