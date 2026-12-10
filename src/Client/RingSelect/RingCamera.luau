const TweenService = game:GetService("TweenService")
const Workspace = game:GetService("Workspace")

const RingSelectConfig = require("@Config/RingSelect")
const WarnOnce = require("@Client/UI/WarnOnce")

local currentTween: Tween? = nil
local scriptedCamera: Camera? = nil
local placed = false
local warnOnce = WarnOnce.forPrefix("Ring Select:")

const RingCamera = {}

const function findTarget(areaId: string): BasePart?
	const root = Workspace:FindFirstChild(RingSelectConfig.cameraFolder)
	if root == nil then
		return nil
	end

	const folder = root:FindFirstChild(areaId)
	if folder == nil then
		return nil
	end

	const part = folder:FindFirstChild(RingSelectConfig.cameraPartName)
	return if part ~= nil and part:IsA("BasePart") then part else nil
end

function RingCamera.show(areaId: string, immediate: boolean?): ()
	const camera = scriptedCamera
	if camera == nil then
		return
	end

	const target = findTarget(areaId)
	if target == nil then
		warnOnce(
			areaId,
			`no camera part at Workspace > {RingSelectConfig.cameraFolder} > {areaId} > {RingSelectConfig.cameraPartName}, so the camera stayed where it was.`
		)
		return
	end

	if currentTween ~= nil then
		currentTween:Cancel()
		currentTween = nil
	end

	if not placed or immediate == true then
		placed = true
		camera.CFrame = target.CFrame
		return
	end

	const tween = TweenService:Create(camera, RingSelectConfig.cameraTween, {
		CFrame = target.CFrame,
	})
	currentTween = tween
	tween:Play()
end

function RingCamera.start(): ()
	if scriptedCamera ~= nil then
		return
	end
	if Workspace:FindFirstChild(RingSelectConfig.cameraFolder) == nil then
		return
	end

	const camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end

	scriptedCamera = camera
	camera.CameraType = Enum.CameraType.Scriptable
end

function RingCamera.destroy(): ()
	if currentTween ~= nil then
		currentTween:Cancel()
		currentTween = nil
	end

	const camera = scriptedCamera
	if camera ~= nil then
		camera.CameraType = Enum.CameraType.Custom
		scriptedCamera = nil
	end
	placed = false
	warnOnce = WarnOnce.forPrefix("Ring Select:")
end

return RingCamera
