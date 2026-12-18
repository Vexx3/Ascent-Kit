const LogService = game:GetService("LogService")
const Players = game:GetService("Players")
const RunService = game:GetService("RunService")
const StarterGui = game:GetService("StarterGui")
const Workspace = game:GetService("Workspace")

const BlinkClient = require("@SharedNetwork/BlinkClient")
const ConfigTypes = require("@Shared/ConfigTypes")
const InputActions = require("@Client/Settings/InputActions")
const InstanceDelivery = require("@Shared/InstanceDelivery")
const MenuUI = require("@Client/UI/Components/MenuUI")
const PreviewRig = require("@Client/Cosmetics/PreviewRig")
const Screens = require("@Client/UI/Screens")
const TrailPreview = require("@Client/Cosmetics/TrailPreview")
const Trove = require("@Packages/trove")
const VisualsConfig = require("@Config/Visuals")

type CosmeticCategory = ConfigTypes.CosmeticCategory

--- The frames the preview borrows the screen from, handed over by
--- MenuController -- the other direction would be a require cycle.
type Refs = {
	main: GuiObject,
	stopButton: GuiButton?,
}

const BLOCK_ACTION = "AscentCosmeticPreviewBlockInput"

const DEFAULT_WALK = "rbxassetid://180426354"
const DEFAULT_IDLE = "rbxassetid://180435571"

const CAMERA = VisualsConfig.cosmeticPreview
const CAMERA_BACK = if CAMERA ~= nil then CAMERA.distance else 11
const CAMERA_UP = if CAMERA ~= nil then CAMERA.height else 4
const CLAMP_TOLERANCE = 0.75
const CLAMP_TIMEOUT = 2

const PREVIEW_TIMEOUT = 20
const REQUEST_SPACING = 0.5
const REQUEST_POLL = 0.05
const DELIVERY_TIMEOUT = 15

const MENU_GUI: Screens.Name = "MainMenu"

const CORE_GUI_TO_HIDE = {
	Enum.CoreGuiType.Backpack,
	Enum.CoreGuiType.Health,
	Enum.CoreGuiType.PlayerList,
}

const localPlayer = Players.LocalPlayer

const CosmeticPreview = {}

local refs: Refs? = nil
const trove = Trove.new()
local active = false
local pending = false
local previewId = 0
local invoking = false
local lastInvokedAt = -math.huge
const setupTrove = Trove.new()

const function animationId(rig: Model, group: string, valueName: string, fallback: string): string
	const animate = rig:FindFirstChild("Animate")
	const holder = if animate ~= nil then animate:FindFirstChild(group) else nil
	const value = if holder ~= nil then holder:FindFirstChild(valueName) else nil
	if value ~= nil and (value:IsA("StringValue") or value:IsA("Animation")) then
		const id = if value:IsA("Animation")
			then value.AnimationId
			else (value :: StringValue).Value
		if id ~= "" then
			return id
		end
	end
	return fallback
end

const function hideSourceRig(source: Model): ()
	for _, descendant in source:GetDescendants() do
		if descendant:IsA("BasePart") then
			const part = descendant
			const was = part.LocalTransparencyModifier
			part.LocalTransparencyModifier = 1
			trove:Add(function()
				if part.Parent ~= nil then
					part.LocalTransparencyModifier = was
				end
			end)
		end
	end
end

const function playAnimation(
	rig: Model,
	category: CosmeticCategory,
	isCurrent: () -> boolean
): AnimationTrack?
	const humanoid = rig:FindFirstChildOfClass("Humanoid")
	const animator = if humanoid ~= nil then humanoid:FindFirstChildOfClass("Animator") else nil
	if animator == nil then
		return nil
	end

	const animation = Instance.new("Animation")
	animation.AnimationId = if category == "Trails"
		then animationId(rig, "walk", "WalkAnim", DEFAULT_WALK)
		else animationId(rig, "idle", "Animation1", DEFAULT_IDLE)

	const ok, loaded = pcall(function()
		return animator:LoadAnimation(animation)
	end)
	animation:Destroy()
	if not ok then
		return nil
	end
	const track = loaded
	if not isCurrent() then
		track:Destroy()
		return nil
	end

	track.Looped = true
	track:Play()
	trove:Add(function()
		track:Stop()
		track:Destroy()
	end)
	return track
end

const function watchRig(rig: Model): ()
	const camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end

	const humanoid = rig:FindFirstChildOfClass("Humanoid")
	const subject: Instance? = if humanoid ~= nil
		then humanoid
		else rig:FindFirstChild("HumanoidRootPart")
	if subject == nil then
		return
	end

	const wasType = camera.CameraType
	const wasSubject = camera.CameraSubject

	const pivot = rig:GetPivot()
	camera.CameraType = Enum.CameraType.Scriptable
	const eye = pivot.Position - pivot.LookVector * CAMERA_BACK + Vector3.new(0, CAMERA_UP, 0)
	camera.CFrame = CFrame.lookAt(eye, pivot.Position)

	camera.CameraType = Enum.CameraType.Custom
	camera.CameraSubject = subject :: Humanoid

	-- Roblox's camera keeps the angle it is handed but not the distance, so both
	-- ends of the zoom range are pinned together for a moment. The range stays
	-- widened for the preview: a first-person game's maximum is half a stud.
	const wasMinZoom = localPlayer.CameraMinZoomDistance
	const wasMaxZoom = localPlayer.CameraMaxZoomDistance
	const widenedMin = math.min(wasMinZoom, CAMERA_BACK)
	const widenedMax = math.max(wasMaxZoom, CAMERA_BACK)

	-- Roblox refuses a minimum above the maximum and quietly mangles the pair,
	-- so whichever end moves outwards goes first.
	const function setZoomRange(minZoom: number, maxZoom: number): ()
		if minZoom <= localPlayer.CameraMaxZoomDistance then
			localPlayer.CameraMinZoomDistance = minZoom
			localPlayer.CameraMaxZoomDistance = maxZoom
		else
			localPlayer.CameraMaxZoomDistance = maxZoom
			localPlayer.CameraMinZoomDistance = minZoom
		end
	end

	setZoomRange(CAMERA_BACK, CAMERA_BACK)
	trove:Add(function()
		setZoomRange(wasMinZoom, wasMaxZoom)
	end)

	local held = 0
	local holding: RBXScriptConnection? = nil
	const function release(): ()
		const connection = holding
		holding = nil
		if connection == nil then
			return
		end
		connection:Disconnect()
		setZoomRange(widenedMin, widenedMax)
	end

	holding = RunService.Heartbeat:Connect(function(delta: number)
		held += delta
		const distance = (camera.CFrame.Position - rig:GetPivot().Position).Magnitude
		if math.abs(distance - CAMERA_BACK) < CLAMP_TOLERANCE or held >= CLAMP_TIMEOUT then
			release()
		end
	end)

	trove:Add(function()
		const connection = holding
		holding = nil
		if connection ~= nil then
			connection:Disconnect()
		end
	end)

	trove:Add(function()
		if camera.Parent ~= nil then
			camera.CameraType = wasType
			camera.CameraSubject = wasSubject
		end
	end)
end

const function hideHud(): ()
	const playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if playerGui ~= nil then
		for _, child in playerGui:GetChildren() do
			if child:IsA("ScreenGui") and child.Enabled and child.Name ~= MENU_GUI then
				const screen = child
				screen.Enabled = false
				trove:Add(function()
					if screen.Parent ~= nil then
						screen.Enabled = true
					end
				end)
			end
		end
	end

	for _, kind in CORE_GUI_TO_HIDE do
		-- Wrapped because SetCoreGuiEnabled throws rather than returns when Roblox
		-- is not ready, and a preview is not worth taking the client down.
		const ok, was = pcall(function()
			return StarterGui:GetCoreGuiEnabled(kind)
		end)
		if ok and was then
			pcall(function()
				StarterGui:SetCoreGuiEnabled(kind, false)
			end)
			trove:Add(function()
				pcall(function()
					StarterGui:SetCoreGuiEnabled(kind, true)
				end)
			end)
		end
	end
end

--[=[
	Stops the player walking away: sinking the actions covers a keyboard and
	gamepad, the humanoid a touch thumbstick, which is never a PlayerAction.
]=]
const function blockMovement(): ()
	const character = localPlayer.Character
	const humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid ~= nil then
		const wasWalkSpeed = humanoid.WalkSpeed
		const wasJumpPower = humanoid.JumpPower
		const wasJumpHeight = humanoid.JumpHeight
		humanoid.WalkSpeed = 0
		humanoid.JumpPower = 0
		humanoid.JumpHeight = 0
		trove:Add(function()
			if humanoid.Parent ~= nil then
				humanoid.WalkSpeed = wasWalkSpeed
				humanoid.JumpPower = wasJumpPower
				humanoid.JumpHeight = wasJumpHeight
			end
		end)
	end

	InputActions.blockMovement(trove, BLOCK_ACTION)
end

const function takeScreen(given: Refs): ()
	MenuUI.setVisible(given.main, false)
	const stopButton = given.stopButton
	if stopButton ~= nil then
		stopButton.Visible = true
	end

	trove:Add(function()
		if stopButton ~= nil then
			stopButton.Visible = false
		end
		MenuUI.setVisible(given.main, true)
	end)
end

function CosmeticPreview.isActive(): boolean
	return active or pending
end

function CosmeticPreview.stop(): ()
	const requestId = previewId
	previewId += 1
	const hadPreview = active or pending
	active = false
	pending = false
	trove:Clean()
	if hadPreview then
		BlinkClient.StopCosmeticPreview.Fire(requestId)
	end
end

function CosmeticPreview.startAsync(category: CosmeticCategory, cosmeticId: string): ()
	const given = refs
	if given == nil then
		return
	end
	CosmeticPreview.stop()
	const requestId = previewId
	const character = localPlayer.Character
	pending = true
	const function isCurrent(): boolean
		return previewId == requestId and pending and localPlayer.Character == character
	end

	const ok, message = pcall(function(): unknown
		const requestedAt = os.clock()
		trove:Add(RunService.Heartbeat:Connect(function()
			if isCurrent() and os.clock() - requestedAt >= PREVIEW_TIMEOUT then
				LogService:Warn("Cosmetic preview timed out.")
				CosmeticPreview.stop()
			end
		end))
		trove:Add(localPlayer.CharacterRemoving:Connect(function()
			CosmeticPreview.stop()
		end))
		takeScreen(given)
		hideHud()
		blockMovement()

		while (invoking or os.clock() - lastInvokedAt < REQUEST_SPACING) and isCurrent() do
			task.wait(REQUEST_POLL)
		end
		if not isCurrent() then
			return nil
		end
		invoking = true
		lastInvokedAt = os.clock()
		const invoked, descriptor = pcall(function()
			return BlinkClient.PreviewCosmetic.Invoke(category, cosmeticId, requestId)
		end)
		invoking = false
		if not isCurrent() then
			return nil
		end
		if not invoked then
			error(descriptor)
		end
		if descriptor == nil then
			CosmeticPreview.stop()
			return nil
		end
		const inbox = InstanceDelivery.waitForInboxAsync(localPlayer, DELIVERY_TIMEOUT)
		const delivered = if inbox ~= nil
			then InstanceDelivery.waitAsync(inbox, descriptor, DELIVERY_TIMEOUT, isCurrent)
			else nil
		if not isCurrent() then
			return nil
		end
		if delivered == nil then
			LogService:Warn(
				"Cosmetic preview of {cosmetic} never finished arriving.",
				{ cosmetic = cosmeticId, category = category }
			)
			CosmeticPreview.stop()
			return nil
		end
		const source = Workspace:FindFirstChild("Rig")
		if source == nil or not source:IsA("Model") then
			LogService:Warn("Cosmetic previews need a model named Rig in Workspace.")
			CosmeticPreview.stop()
			return nil
		end

		const rig = PreviewRig.buildAsync(
			localPlayer,
			source,
			delivered,
			category,
			cosmeticId,
			trove,
			isCurrent
		)
		if not isCurrent() then
			return nil
		end
		if rig == nil then
			CosmeticPreview.stop()
			return nil
		end
		hideSourceRig(source)
		const walk = playAnimation(rig, category, isCurrent)
		if not isCurrent() then
			rig:Destroy()
			return nil
		end
		if category == "Trails" then
			TrailPreview.start(rig, trove, walk)
		end
		watchRig(rig)
		pending = false
		active = true
		return nil
	end)
	if not ok and previewId == requestId then
		LogService:Warn("Cosmetic preview failed: {reason}", { reason = tostring(message) })
		CosmeticPreview.stop()
	end
end

function CosmeticPreview.setup(given: Refs): ()
	setupTrove:Clean()
	refs = given

	const stopButton = given.stopButton
	if stopButton == nil then
		return
	end
	stopButton.Visible = false
	setupTrove:Add(stopButton.MouseEnter:Connect(MenuUI.playHover))
	setupTrove:Add(stopButton.Activated:Connect(function()
		MenuUI.playClick()
		CosmeticPreview.stop()
	end))
end

function CosmeticPreview.destroy(): ()
	CosmeticPreview.stop()
	setupTrove:Clean()
	refs = nil
end

return CosmeticPreview
