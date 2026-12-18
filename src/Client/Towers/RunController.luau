const LogService = game:GetService("LogService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")
const UserInputService = game:GetService("UserInputService")
const Workspace = game:GetService("Workspace")

const BlinkClient = require("@SharedNetwork/BlinkClient")
const ClientObjects = require("@Client/ClientObjects")
const ConfigTypes = require("@Shared/ConfigTypes")
const Difficulty = require("@Shared/Towers/Difficulty")
const Formatting = require("@Shared/Formatting")
const Framework = require("@Client/ClientObjects/Framework")
const HudController = require("@Client/Towers/Hud/HudController")
const InputActions = require("@Client/Settings/InputActions")
const InstanceDelivery = require("@Shared/InstanceDelivery")
const Instances = require("@Shared/Instances")
const LegacyObjects = require("@Client/ClientObjects/LegacyObjects")
const LoadingScreen = require("@Client/Towers/Hud/LoadingScreen")
const MessagesConfig = require("@Config/Messages")
const PlayerAttributes = require("@Shared/PlayerAttributes")
const PlayerCharacter = require("@Shared/Accounts/PlayerCharacter")
const ProjectConfig = require("@Config/Project")
const Screens = require("@Client/UI/Screens")
const Signal = require("@Packages/signal")
const TowerHud = require("@Client/Towers/Hud/TowerHud")
const TowerVisibility = require("@Client/Towers/TowerVisibility")
const Trove = require("@Packages/trove")

type TowerLoad = BlinkClient.TowerLoad

type RunState = {
	currentTower: string,
	rushIndex: number,
	rushTotal: number,
}

const LightingManager = Framework.LightingManager
const localPlayer = Players.LocalPlayer
const resetEffect =
	Instances.waitForChildAsync(ReplicatedStorage, "ResetEffectGui") :: BindableEvent

const TIMER_UPDATE_THRESHOLD = 0.01
const CLIENT_OBJECTS_TIMEOUT = 10

const THROTTLED_HUMANOID_STATES: { Enum.HumanoidStateType } = {
	Enum.HumanoidStateType.Climbing,
	Enum.HumanoidStateType.FallingDown,
	Enum.HumanoidStateType.Flying,
	Enum.HumanoidStateType.Freefall,
	Enum.HumanoidStateType.GettingUp,
	Enum.HumanoidStateType.Jumping,
	Enum.HumanoidStateType.Landed,
	Enum.HumanoidStateType.PlatformStanding,
	Enum.HumanoidStateType.Ragdoll,
	Enum.HumanoidStateType.Seated,
	Enum.HumanoidStateType.Swimming,
}

const trove = Trove.new()

local towerLoadThread: thread? = nil
local clientObjectCount = 0
local cachedObjects: Instance? = nil
const characterTrove = Trove.new()
local started = false
local currentPhysicsScript: LocalScript? = nil
local highFpsFixHint: GuiObject? = nil
local quickResetEnabled = true
local restartMode: ConfigTypes.RestartMode = "Hold"
local firstTapAt: number? = nil
local highFpsPhysicsFixEnabled = false
local restartDebounce = false
local restartKeyHeld = false
local restartDuration = 1
local towerTimer = 0
local timerHeld = false
local restartProgress = 0
local lastDisplayedTimer = -1
local lastRestartProgress = -1
local restartButton: GuiButton? = nil

local towerState: RunState = {
	currentTower = "",
	rushIndex = 0,
	rushTotal = 0,
}

const RunController = {
	runStarted = Signal.new() :: Signal.Signal<string>,
}

const function cancelTowerLoad(): ()
	if towerLoadThread ~= nil then
		trove:Remove(towerLoadThread)
		towerLoadThread = nil
	end
	LoadingScreen.setStage("Tower", nil)
end

const function cancelRestartInput(): ()
	restartKeyHeld = false
	restartProgress = 0
	restartDebounce = false
	firstTapAt = nil
end

const function tapWindow(): number
	return ProjectConfig.timings.doubleTapRestartWindow or 0.4
end

const function tapRestart(): ()
	if towerState.currentTower == "" or timerHeld then
		return
	end
	const now = os.clock()
	const first = firstTapAt
	if first ~= nil and now - first <= tapWindow() then
		firstTapAt = nil
		BlinkClient.RequestRestart.Fire()
	else
		firstTapAt = now
	end
end

const function updateRestartButton(): ()
	const button = restartButton
	if button ~= nil then
		button.Visible = InputActions.isTouch()
			and quickResetEnabled
			and towerState.currentTower ~= ""
	end
end

const function updateRush(index: number, total: number): ()
	towerState.rushIndex = index
	towerState.rushTotal = total
	HudController.setTowerRush(index, total)
end

const function restoreThrottledStates(): ()
	const character = localPlayer.Character
	const humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid == nil then
		return
	end

	for _, state in THROTTLED_HUMANOID_STATES do
		humanoid:SetStateEnabled(state, true)
	end
end

const function applyPhysicsFix(): ()
	if currentPhysicsScript ~= nil and currentPhysicsScript.Parent ~= nil then
		currentPhysicsScript.Enabled = highFpsPhysicsFixEnabled
	end
	restoreThrottledStates()
end

const function updateHighFpsFixHint(): ()
	if highFpsFixHint ~= nil then
		highFpsFixHint.Visible = highFpsPhysicsFixEnabled
	end
end

const function bindCharacter(character: Model): ()
	characterTrove:Clean()

	characterTrove:Add(task.spawn(function()
		const candidate = character:FindFirstChild("PhysicsFixer")
			or character:WaitForChild("PhysicsFixer", 5)
		if candidate ~= nil and candidate:IsA("LocalScript") then
			currentPhysicsScript = candidate
			applyPhysicsFix()
		end
	end))

	characterTrove:Add(function()
		if currentPhysicsScript ~= nil and currentPhysicsScript:IsDescendantOf(character) then
			currentPhysicsScript = nil
		end
	end)
end

const function setRestartKey(keyName: string): ()
	if InputActions.getKey("QuickRestart").Name == keyName then
		return
	end
	if InputActions.setKey("QuickRestart", keyName) then
		cancelRestartInput()
		return
	end

	warn(`Invalid quick restart keybind "{keyName}"; using R.`)
	InputActions.setKey("QuickRestart", "R")
	cancelRestartInput()
end

const function setRestartButton(buttonName: string): ()
	const current = InputActions.getKey("QuickRestart", "Controller")
	if current.Name == buttonName or (buttonName == "" and current == Enum.KeyCode.None) then
		return
	end
	if not InputActions.setKey("QuickRestart", buttonName, "Controller") then
		InputActions.setKey("QuickRestart", "", "Controller")
	end
	cancelRestartInput()
end

function RunController.applySettings(settings: ConfigTypes.Settings): ()
	restartMode = settings.restartMode or "Hold"
	quickResetEnabled = restartMode ~= "Off"
	if restartMode ~= "Double Tap" then
		firstTapAt = nil
	end
	const longest = ProjectConfig.timings.maximumQuickResetDelay
	restartDuration = math.max(math.min(settings.quickResetDelay, longest), 0.01)
	highFpsPhysicsFixEnabled = settings.highFPSPhysicsFix
	applyPhysicsFix()
	updateHighFpsFixHint()
	TowerVisibility.setBehavior(settings.towerLoadingBehavior)
	updateRestartButton()
	setRestartKey(settings.keybinds.quickRestart)
	setRestartButton(settings.keybinds.quickRestartController or "")
end

const function clearCachedObjects(): ()
	if cachedObjects ~= nil then
		cachedObjects:Destroy()
		cachedObjects = nil
	end
end

const function buildClientObjectsAsync(load: TowerLoad): ()
	const acronym = load.acronym
	if load.useCachedObjects and cachedObjects ~= nil then
		const copy = cachedObjects:Clone()
		InstanceDelivery.resume(copy)
		ClientObjects.loadClientObjects(copy, false, acronym)
		return
	end

	const delivery = load.clientObjects
	if delivery == nil then
		return
	end
	const inbox = InstanceDelivery.waitForInboxAsync(localPlayer, CLIENT_OBJECTS_TIMEOUT)
	const folder = if inbox ~= nil
		then InstanceDelivery.waitAsync(inbox, delivery, CLIENT_OBJECTS_TIMEOUT, function()
			return towerState.currentTower == acronym
		end)
		else nil
	if folder == nil then
		BlinkClient.CleanupClientObjects.Fire(load.loadId, false)
		LogService:Warn(
			"Tower load failed: the client objects for {tower} did not arrive in time.",
			{ tower = acronym }
		)
		return
	end
	clientObjectCount = delivery.descendants
	clearCachedObjects()
	if ProjectConfig.cacheClientObjects then
		cachedObjects = folder:Clone()
	end
	const copy = folder:Clone()
	BlinkClient.CleanupClientObjects.Fire(load.loadId, cachedObjects ~= nil)
	InstanceDelivery.resume(copy)
	ClientObjects.loadClientObjects(copy, false, acronym)
end

--[=[
	Puts the character on the spawn, on every load, a respawn too: whatever
	moved it while the server held it would become the run's start, and a
	checkpoint teleport pressed as the mode changes would start a Normal run
	at the old checkpoint.
]=]
const function placeAtSpawn(load: TowerLoad): ()
	const character = localPlayer.Character
	const humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
	const root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
	if character == nil or humanoid == nil or root == nil or not root:IsA("BasePart") then
		return
	end
	if load.reuseCharacter then
		PlayerCharacter.resetHumanoidState(humanoid)
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
	character:PivotTo(load.spawnCFrame)
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
end

const function showUnloadAsync(): ()
	if started and ClientObjects.getObjectRoots() ~= nil then
		LoadingScreen.presentAsync(
			"Tower",
			MessagesConfig.loading.unloadClientObjects or "Unloading client objects",
			clientObjectCount
		)
	end
end

const function loadTowerAsync(load: TowerLoad): ()
	const acronym = load.acronym
	const resetTimer = load.resetTimer
	const reuseCharacter = load.reuseCharacter
	const previousState = towerState

	if resetTimer then
		towerTimer = 0
	end
	restartProgress = 0
	restartDebounce = restartKeyHeld

	towerState = {
		currentTower = acronym,
		rushIndex = previousState.rushIndex,
		rushTotal = previousState.rushTotal,
	}
	updateRestartButton()

	TowerHud.setAcronym(acronym)
	HudController.refreshBoostsUsed()
	HudController.setRestartLabel(0)
	const words = MessagesConfig.loading
	const tower = Difficulty.getTower(acronym)
	const towerMessage = Formatting.fill(words.tower or "Loading {Tower}", {
		Tower = if tower ~= nil then tower.name else acronym,
		Acronym = acronym,
	})
	if load.reloadClientObjects then
		showUnloadAsync()
	end
	LegacyObjects.resetButtons()
	if load.reloadClientObjects then
		ClientObjects.unloadClientObjects()
		LightingManager:ResetLighting()
		LoadingScreen.setStage("Tower", nil)
	end
	if reuseCharacter then
		Framework.resetCharacterEffects()
	end
	resetEffect:Fire()
	TowerVisibility.setTower(acronym)
	TowerVisibility.waitAsync()

	const delivery = load.clientObjects
	if load.reloadClientObjects and not load.purist then
		LoadingScreen.presentAsync(
			"Tower",
			words.clientObjects or "Loading client objects",
			if delivery ~= nil then delivery.descendants else clientObjectCount
		)
		buildClientObjectsAsync(load)
	end

	if load.reloadClientObjects then
		LoadingScreen.setStage("Tower", towerMessage)
	end
	if reuseCharacter then
		RunService.PreSimulation:Wait()
	else
		const character = localPlayer.Character or localPlayer.CharacterAdded:Wait()
		Framework.waitForCharacterSetupAsync(character)
	end

	TowerVisibility.waitAsync()
	placeAtSpawn(load)
	BlinkClient.ReadyTower.Fire(load.loadId)
	timerHeld = false
	RunController.runStarted:Fire(acronym)
end

const function unloadTowerAsync(): ()
	if towerState.currentTower ~= "" then
		LightingManager:ResetLighting()
	end

	towerTimer = 0
	restartProgress = 0
	restartDebounce = false
	restartKeyHeld = false
	firstTapAt = nil
	towerState = {
		currentTower = "",
		rushIndex = 0,
		rushTotal = 0,
	}
	updateRestartButton()

	resetEffect:Fire()
	ClientObjects.setTowerActive(false)
	LegacyObjects.clearEffectReadouts()
	TowerHud.setAcronym("")
	TowerHud.setTimer(0)
	HudController.setTowerRush(0, 0)
	HudController.refreshBoostsUsed()
	HudController.setRestartLabel(0)
	showUnloadAsync()
	ClientObjects.unloadClientObjects()
	TowerVisibility.setTower("")
	if started then
		TowerVisibility.waitAsync()
	end
end

const function beginTransition(load: TowerLoad?): ()
	cancelTowerLoad()
	if load == nil or load.acronym ~= towerState.currentTower then
		clearCachedObjects()
	end
	timerHeld = load ~= nil
	if load ~= nil then
		-- Lobby changers cannot overwrite the destination tower's lighting.
		ClientObjects.setTowerActive(true)
		LegacyObjects.clearEffectReadouts()
	end
	towerLoadThread = trove:Add(task.spawn(function()
		local ok, problem
		if load ~= nil then
			ok, problem = pcall(loadTowerAsync, load)
		else
			ok, problem = pcall(unloadTowerAsync)
		end
		LoadingScreen.setStage("Tower", nil)
		if not ok then
			error(problem)
		end
	end))
end

const function step(deltaTime: number): ()
	debug.profilebegin("Ascent_ClientStep")

	const state = towerState
	if state.currentTower == "" then
		towerTimer = 0
		restartProgress = 0
	elseif timerHeld then
		restartProgress = 0
	elseif restartMode == "Hold" and restartKeyHeld and not restartDebounce then
		restartProgress = math.min(restartProgress + deltaTime / restartDuration, 1)
		if restartProgress >= 1 then
			restartDebounce = true
			BlinkClient.RequestRestart.Fire()
		end
	else
		restartProgress = if restartMode == "Hold"
			then math.max(restartProgress - deltaTime / restartDuration, 0)
			else 0
		if not restartKeyHeld then
			restartDebounce = false
		end
	end

	if state.currentTower ~= "" and not timerHeld then
		towerTimer = PlayerAttributes.towerTimer(localPlayer, Workspace:GetServerTimeNow())
	end

	if state.currentTower == "" then
		if lastDisplayedTimer ~= 0 then
			TowerHud.setTimer(0)
			lastDisplayedTimer = 0
		end
	elseif math.abs(towerTimer - lastDisplayedTimer) >= TIMER_UPDATE_THRESHOLD then
		TowerHud.setTimer(towerTimer)
		lastDisplayedTimer = towerTimer
	end

	local shown = restartProgress
	const first = firstTapAt
	if first ~= nil then
		const left = 1 - (os.clock() - first) / tapWindow()
		if left <= 0 or state.currentTower == "" then
			firstTapAt = nil
		end
		shown = math.max(left, 0)
	end
	if shown ~= lastRestartProgress then
		HudController.setRestartLabel(shown, firstTapAt ~= nil)
		lastRestartProgress = shown
	end

	debug.profileend()
end

function RunController.startAsync(): ()
	if started then
		return
	end
	started = true

	TowerHud.setTimer(0)
	TowerHud.setAcronym("")
	HudController.setTowerRush(0, 0)

	const towerGui = Screens.waitForAsync("TowerGUI")
	const hint = if towerGui ~= nil then towerGui:FindFirstChild("HighFPSFixHint", true) else nil
	if hint ~= nil and hint:IsA("GuiObject") then
		highFpsFixHint = hint
		const words = MessagesConfig.settingsMenu.trussFixOn
		if words ~= nil and hint:IsA("TextLabel") then
			hint.Text = words
		end
		updateHighFpsFixHint()
	else
		warn("PlayerGui.TowerGUI has no HighFPSFixHint, or it is not a GuiObject")
	end

	trove:Add(localPlayer.CharacterAdded:Connect(bindCharacter))
	if localPlayer.Character ~= nil then
		bindCharacter(localPlayer.Character)
	end

	trove:Add(BlinkClient.UpdateTowerRush.On(updateRush) :: Trove.Trackable)
	trove:Add(BlinkClient.LoadTower.On(beginTransition) :: Trove.Trackable)
	trove:Add(BlinkClient.UnloadTower.On(beginTransition) :: Trove.Trackable)
	trove:Add(RunService.PreRender:Connect(step))
	trove:Add(InputActions.get("QuickRestart").Pressed:Connect(function()
		if UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		if restartMode == "Double Tap" then
			tapRestart()
		else
			restartKeyHeld = true
		end
	end))
	trove:Add(InputActions.get("QuickRestart").Released:Connect(function()
		restartKeyHeld = false
	end))
end

function RunController.bindRestartButton(button: GuiButton): () -> ()
	restartButton = button
	const unbind = InputActions.bindButton("QuickRestart", button)
	const connection = UserInputService:GetPropertyChangedSignal("PreferredInput")
		:Connect(updateRestartButton)
	updateRestartButton()
	return function()
		unbind()
		connection:Disconnect()
		if restartButton == button then
			restartButton = nil
		end
	end
end

function RunController.destroy(): ()
	if not started then
		return
	end
	started = false
	cancelTowerLoad()
	clearCachedObjects()
	trove:Clean()
	characterTrove:Clean()
	unloadTowerAsync()
	if highFpsFixHint ~= nil then
		highFpsFixHint.Visible = false
		highFpsFixHint = nil
	end
end

return RunController
