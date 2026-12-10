const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const RunService = game:GetService("RunService")
const UserInputService = game:GetService("UserInputService")
const Workspace = game:GetService("Workspace")

const BlinkClient = require("@SharedNetwork/BlinkClient")
const CheckpointAnimations = require("@Client/Towers/AllJumps/CheckpointAnimations")
const CheckpointBoosts = require("@Client/Towers/AllJumps/CheckpointBoosts")
const CheckpointButtons = require("@Client/Towers/AllJumps/CheckpointButtons")
const CheckpointCodec = require("@Client/Towers/AllJumps/CheckpointCodec")
const CheckpointKeys = require("@Client/Towers/AllJumps/CheckpointKeys")
const CheckpointLighting = require("@Client/Towers/AllJumps/CheckpointLighting")
const CheckpointLimits = require("@Shared/Towers/CheckpointLimits")
const CheckpointMorphers = require("@Client/Towers/AllJumps/CheckpointMorphers")
const CheckpointPushboxes = require("@Client/Towers/AllJumps/CheckpointPushboxes")
const ClientObjects = require("@Client/ClientObjects")
const ConfigTypes = require("@Shared/ConfigTypes")
const Framework = require("@Client/ClientObjects/Framework")
const InputActions = require("@Client/Settings/InputActions")
const Instances = require("@Shared/Instances")
const KeyHint = require("@Client/UI/Components/KeyHint")
const MenuUI = require("@Client/UI/Components/MenuUI")
const PlayerAttributes = require("@Shared/PlayerAttributes")
const PlayerCharacter = require("@Shared/Accounts/PlayerCharacter")
const ProjectConfig = require("@Config/Project")
const RunController = require("@Client/Towers/RunController")
const SavedRunSlots = require("@Shared/SavedRuns/SavedRunSlots")
const Screens = require("@Client/UI/Screens")
const SettingsConfig = require("@Config/Settings")
const Signal = require("@Packages/signal")
const TowerAnchor = require("@Shared/Towers/TowerAnchor")
const Trove = require("@Packages/trove")
const VisualsConfig = require("@Config/Visuals")

const localPlayer = Players.LocalPlayer

type CheckpointState = BlinkClient.AllJumpsCheckpointState

type Checkpoint = {
	state: CheckpointState,
	visual: BasePart,
	animations: CheckpointAnimations.Snapshot,
	tower: CheckpointCodec.TowerState?,
	saved: string?,
}

type ControllerState = {
	active: boolean,
	tower: string,
	loadId: number?,
	ready: boolean,
	checkpoints: { Checkpoint },
	folder: Folder?,
	character: Model?,
	loadsCamera: boolean,
	loadsButtons: boolean,
	loadsLighting: boolean,
	loadsBoosts: boolean,
	loadsObjects: boolean,
	markerTransparency: number,
}

const VISUAL_SIZE = ProjectConfig.allJumpsMarkerSize
const MARKER = VisualsConfig.allJumpsMarker
const MOUNT_RELEASE_FRAMES = 2
const trove = Trove.new()
local started = false
const state: ControllerState = {
	active = false,
	tower = "",
	ready = false,
	checkpoints = {},
	folder = nil,
	character = nil,
	loadsCamera = SettingsConfig.checkpointCamera,
	loadsButtons = SettingsConfig.checkpointButtons ~= false,
	loadsLighting = SettingsConfig.checkpointLighting ~= false,
	loadsBoosts = SettingsConfig.checkpointBoosts ~= false,
	loadsObjects = SettingsConfig.checkpointObjects ~= false,
	markerTransparency = SettingsConfig.checkpointTransparency,
}
local teleports = 0
const countChanged = Signal.new() :: Signal.Signal<number>

const function getFolder(): Folder
	if state.folder ~= nil then
		return state.folder
	end

	const existing = Workspace:FindFirstChild("AllJumpsHandler")
	if existing ~= nil and existing:IsA("Folder") then
		state.folder = existing
		return existing
	end

	const folder = Instance.new("Folder")
	folder.Name = "AllJumpsHandler"
	folder.Parent = Workspace
	state.folder = folder
	return folder
end

const function captureState(): (BasePart?, Humanoid?, CheckpointState?)
	const character = state.character
	const camera = Workspace.CurrentCamera
	if character == nil or camera == nil then
		return nil, nil, nil
	end

	const root = character:FindFirstChild("HumanoidRootPart")
	const humanoid = character:FindFirstChildOfClass("Humanoid")
	if root == nil or not root:IsA("BasePart") or humanoid == nil then
		return nil, nil, nil
	end

	return root,
		humanoid,
		{
			CharacterCFrame = root.CFrame,
			CameraCFrame = camera.CFrame,
			LinearVelocity = root.AssemblyLinearVelocity,
			AngularVelocity = root.AssemblyAngularVelocity,
			HumanoidState = humanoid:GetState().Name,
		}
end

const function createVisual(index: number, checkpointState: CheckpointState): BasePart
	const visual = Instance.new("Part")
	visual.Name = tostring(index)
	visual.Size = VISUAL_SIZE
	visual.Color = MARKER.color
	visual.Transparency = state.markerTransparency
	visual.Material = MARKER.material
	visual.Anchored = true
	visual.CanCollide = false
	visual.CanQuery = false
	visual.CanTouch = false
	visual.CFrame = checkpointState.CharacterCFrame
	visual.Parent = getFolder()
	return visual
end

const function reset(): ()
	teleports += 1
	for _, checkpoint in state.checkpoints do
		checkpoint.visual:Destroy()
	end
	table.clear(state.checkpoints)
	CheckpointAnimations.stop()
	countChanged:Fire(0)
end

const function towerFrame(): CFrame
	const towers = Workspace:FindFirstChild("Towers")
	const folder = if towers ~= nil then towers:FindFirstChild(state.tower) else nil
	return TowerAnchor.of(folder) or CFrame.identity
end

const function canUseCheckpoints(): boolean
	return state.active and state.tower ~= "" and state.ready
end

const function placeCheckpoint(): ()
	if not canUseCheckpoints() then
		return
	end

	const _, humanoid, checkpointState = captureState()
	if humanoid == nil or humanoid.Health <= 0 or checkpointState == nil then
		return
	end

	if #state.checkpoints >= CheckpointLimits.MAX_CHECKPOINTS then
		const oldest = table.remove(state.checkpoints, 1)
		if oldest ~= nil then
			oldest.visual:Destroy()
		end
		for index, checkpoint in state.checkpoints do
			checkpoint.visual.Name = tostring(index)
		end
	end
	const index = #state.checkpoints + 1
	const tower = CheckpointCodec.capture(humanoid)
	table.insert(state.checkpoints, {
		state = checkpointState,
		visual = createVisual(index, checkpointState),
		animations = CheckpointAnimations.capture(humanoid),
		tower = tower,
	})
	BlinkClient.AllJumpsSetCheckpoint.Fire(
		checkpointState,
		if SavedRunSlots.config() ~= nil then CheckpointCodec.encode(tower, towerFrame()) else nil
	)
	countChanged:Fire(#state.checkpoints)
end

const function removeCheckpoint(): ()
	if not canUseCheckpoints() then
		return
	end
	const index = #state.checkpoints
	const checkpoint = state.checkpoints[index]
	if checkpoint == nil then
		return
	end

	checkpoint.visual:Destroy()
	table.remove(state.checkpoints, index)
	BlinkClient.AllJumpsRemoveCheckpoint.Fire()
	countChanged:Fire(#state.checkpoints)
end

const function loadTowerState(checkpoint: Checkpoint, character: Model): ()
	const saved = checkpoint.saved
	local tower = checkpoint.tower
	if tower == nil and saved ~= nil then
		tower = CheckpointCodec.decode(saved, towerFrame())
	end
	if tower == nil then
		return
	end

	const buttons = tower.buttons
	const lighting = tower.lighting
	const boosts = tower.boosts
	if state.loadsButtons and buttons ~= nil then
		CheckpointButtons.restore(buttons)
	end
	if state.loadsLighting and lighting ~= nil then
		CheckpointLighting.restore(lighting)
	end
	if state.loadsBoosts and boosts ~= nil then
		CheckpointBoosts.restore(boosts, character)
	end
	if not state.loadsObjects then
		return
	end
	const keys = tower.keys
	const morphers = tower.morphers
	const pushboxes = tower.pushboxes
	if keys ~= nil then
		CheckpointKeys.restore(keys)
	end
	if morphers ~= nil then
		CheckpointMorphers.restore(morphers)
	end
	if pushboxes ~= nil then
		CheckpointPushboxes.restore(pushboxes)
	end
end

const function restoreSavedRun(restore: BlinkClient.SavedRunRestore): ()
	if restore.loadId ~= state.loadId then
		return
	end
	reset()
	const count = #restore.checkpoints
	for index, checkpointState in restore.checkpoints do
		table.insert(state.checkpoints, {
			state = checkpointState,
			visual = createVisual(index, checkpointState),
			animations = {},
			saved = if index == count then restore.objects else nil,
		})
	end
	countChanged:Fire(count)
end

const function releaseAsync(character: Model): ()
	local held = PlayerCharacter.detach(character)
	for _, scope in ClientObjects.getScopes() do
		if Framework.releaseMounts(scope, character) then
			held = true
		end
	end
	if held then
		for _ = 1, MOUNT_RELEASE_FRAMES do
			RunService.Heartbeat:Wait()
		end
	end
end

const function applyCheckpoint(root: BasePart, humanoid: Humanoid, checkpoint: Checkpoint): ()
	const checkpointState = checkpoint.state
	const camera = Workspace.CurrentCamera
	if camera ~= nil and state.loadsCamera then
		camera.CFrame = checkpointState.CameraCFrame
	end
	root.CFrame = checkpointState.CharacterCFrame
	root.AssemblyLinearVelocity = checkpointState.LinearVelocity
	root.AssemblyAngularVelocity = checkpointState.AngularVelocity

	local savedState = Enum.HumanoidStateType:FromName(checkpointState.HumanoidState)
	if savedState == Enum.HumanoidStateType.Jumping then
		savedState = Enum.HumanoidStateType.Freefall
	end
	local restoredState = humanoid:GetState()
	if savedState ~= nil and savedState ~= Enum.HumanoidStateType.Dead then
		humanoid:ChangeState(savedState)
		restoredState = savedState
	end
	CheckpointAnimations.restore(humanoid, checkpoint.animations, restoredState)
	const character = humanoid.Parent
	if character ~= nil and character:IsA("Model") then
		loadTowerState(checkpoint, character)
	end
end

const function teleportTo(index: number): boolean
	const checkpoint = state.checkpoints[index]
	const character = state.character
	if not canUseCheckpoints() or checkpoint == nil or character == nil then
		return false
	end

	teleports += 1
	const teleport = teleports
	task.spawn(function()
		releaseAsync(character)
		const root, humanoid = captureState()
		if
			teleport == teleports
			and canUseCheckpoints()
			and checkpoint.visual.Parent ~= nil
			and localPlayer.Character == character
			and root ~= nil
			and humanoid ~= nil
			and humanoid.Health > 0
		then
			applyCheckpoint(root, humanoid, checkpoint)
		end
	end)
	return true
end

const function teleportToCheckpoint(): ()
	teleportTo(#state.checkpoints)
end

const function isUsingInterface(): boolean
	return UserInputService:GetFocusedTextBox() ~= nil or GuiService.SelectedObject ~= nil
end

const function restoreCheckpointAsync(checkpoint: BlinkClient.AllJumpsRestore): ()
	const character = checkpoint.Character
	if
		character == nil
		or localPlayer.Character ~= character
		or not started
		or not state.active
		or state.tower == ""
	then
		return
	end
	teleports += 1
	const teleport = teleports
	const root = character:FindFirstChild("HumanoidRootPart")
		or character:WaitForChild("HumanoidRootPart", 5)
	const humanoid = character:FindFirstChildOfClass("Humanoid")
	if
		teleport ~= teleports
		or localPlayer.Character ~= character
		or root == nil
		or not root:IsA("BasePart")
		or humanoid == nil
		or humanoid.Health <= 0
	then
		return
	end
	releaseAsync(character)
	if teleport ~= teleports or localPlayer.Character ~= character or humanoid.Health <= 0 then
		return
	end

	const own = if checkpoint.FromCheckpoint then state.checkpoints[#state.checkpoints] else nil
	if own ~= nil then
		applyCheckpoint(root, humanoid, own)
	else
		root.CFrame = checkpoint.CharacterCFrame
		root.AssemblyLinearVelocity = checkpoint.LinearVelocity
		root.AssemblyAngularVelocity = checkpoint.AngularVelocity
		const humanoidState = Enum.HumanoidStateType:FromName(checkpoint.HumanoidState)
		if humanoidState ~= nil and humanoidState ~= Enum.HumanoidStateType.Dead then
			humanoid:ChangeState(humanoidState)
		end
		const camera = Workspace.CurrentCamera
		if camera ~= nil and checkpoint.CameraCFrame ~= nil and state.loadsCamera then
			camera.CFrame = checkpoint.CameraCFrame
		end
	end

	if checkpoint.PlayDeathSound then
		MenuUI.playDeath()
	end
end

const function isCheckpointModeEnabled(): boolean
	return PlayerAttributes.runMode(localPlayer) ~= "Normal"
end

const function getButtonsFrame(): Frame?
	return Instances.findFrame(Screens.find("HUD"), "AllJumpsMobileFrame")
end

const function updateButtons(): ()
	const frame = getButtonsFrame()
	if frame ~= nil then
		frame.Visible = state.active and state.tower ~= ""
	end
end

const function refreshMode(): ()
	state.active = isCheckpointModeEnabled()
	if not state.active then
		reset()
	end
	updateButtons()
end

const function bindButtonsAsync(): ()
	if Screens.waitForAsync("HUD") == nil then
		return
	end
	const frame = getButtonsFrame()
	if frame == nil then
		warn("The All Jumps buttons were not found in the HUD screen")
		return
	end

	const createButton = frame:FindFirstChild("AJCreate")
	const deleteButton = frame:FindFirstChild("AJDelete")
	const teleportButton = frame:FindFirstChild("AJTeleport")
	if
		not (createButton ~= nil and createButton:IsA("GuiButton"))
		or not (deleteButton ~= nil and deleteButton:IsA("GuiButton"))
		or not (teleportButton ~= nil and teleportButton:IsA("GuiButton"))
	then
		warn("The All Jumps buttons are missing a required button")
		return
	end
	KeyHint.bind(trove, createButton, "AllJumpsPlace")
	KeyHint.bind(trove, deleteButton, "AllJumpsRemove")
	KeyHint.bind(trove, teleportButton, "AllJumpsTeleport")

	trove:Add(
		InputActions.bindButton("AllJumpsPlace", createButton, placeCheckpoint) :: Trove.Trackable
	)
	trove:Add(
		InputActions.bindButton("AllJumpsRemove", deleteButton, removeCheckpoint) :: Trove.Trackable
	)
	trove:Add(
		InputActions.bindButton("AllJumpsTeleport", teleportButton, teleportToCheckpoint) :: Trove.Trackable
	)
end

const AllJumpsController = {}

AllJumpsController.countChanged = countChanged

function AllJumpsController.checkpointCount(): number
	return #state.checkpoints
end

function AllJumpsController.teleportTo(index: number): boolean
	return teleportTo(index)
end

function AllJumpsController.setMarkerTransparency(transparency: number): ()
	state.markerTransparency = transparency
	for _, checkpoint in state.checkpoints do
		checkpoint.visual.Transparency = transparency
	end
end

function AllJumpsController.applySettings(settings: ConfigTypes.Settings): ()
	state.loadsCamera = settings.checkpointCamera
	state.loadsButtons = settings.checkpointButtons
	state.loadsLighting = settings.checkpointLighting
	state.loadsBoosts = settings.checkpointBoosts
	state.loadsObjects = settings.checkpointObjects
	AllJumpsController.setMarkerTransparency(settings.checkpointTransparency)
end

function AllJumpsController.start(): ()
	if started then
		return
	end
	started = true
	state.character = localPlayer.Character
	CheckpointButtons.start()

	trove:Add(localPlayer.CharacterAdded:Connect(function(character)
		state.character = character
	end))
	trove:Add(PlayerAttributes.changed(localPlayer, "RunMode"):Connect(refreshMode))

	trove:Add(BlinkClient.AllJumpsRestoreState.On(restoreCheckpointAsync) :: Trove.Trackable)
	trove:Add(BlinkClient.SavedRunRestore.On(restoreSavedRun) :: Trove.Trackable)
	trove:Add(BlinkClient.LoadTower.On(function(load)
		if load.clearsCheckpoints or state.tower ~= load.acronym then
			reset()
		end
		state.tower = load.acronym
		state.loadId = load.loadId
		state.ready = false
		updateButtons()
	end) :: Trove.Trackable)
	trove:Add(RunController.runStarted:Connect(function()
		state.ready = true
	end))
	trove:Add(BlinkClient.UnloadTower.On(function()
		state.tower = ""
		state.loadId = nil
		state.ready = false
		reset()
		updateButtons()
	end) :: Trove.Trackable)

	trove:Add(InputActions.get("AllJumpsPlace").Pressed:Connect(function()
		if not isUsingInterface() then
			placeCheckpoint()
		end
	end))
	trove:Add(InputActions.get("AllJumpsRemove").Pressed:Connect(function()
		if not isUsingInterface() then
			removeCheckpoint()
		end
	end))
	trove:Add(InputActions.get("AllJumpsTeleport").Pressed:Connect(function()
		if not isUsingInterface() then
			teleportToCheckpoint()
		end
	end))

	refreshMode()
	trove:Add(task.spawn(bindButtonsAsync))
end

function AllJumpsController.destroy(): ()
	if not started then
		return
	end
	started = false
	trove:Clean()
	reset()
	state.active = false
	state.tower = ""
	state.loadId = nil
	state.ready = false
	state.character = nil
	state.folder = nil
end

return AllJumpsController
