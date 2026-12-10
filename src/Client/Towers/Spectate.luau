const Players = game:GetService("Players")
const RunService = game:GetService("RunService")
const UserInputService = game:GetService("UserInputService")
const Workspace = game:GetService("Workspace")

const BlinkClient = require("@SharedNetwork/BlinkClient")
const Difficulty = require("@Shared/Towers/Difficulty")
const Formatting = require("@Shared/Formatting")
const InputActions = require("@Client/Settings/InputActions")
const Instances = require("@Shared/Instances")
const KeyHint = require("@Client/UI/Components/KeyHint")
const MessagesConfig = require("@Config/Messages")
const ModifierRules = require("@Shared/Modifiers/ModifierRules")
const PerformanceStats = require("@Client/Settings/PerformanceStats")
const PlayerAttributes = require("@Shared/PlayerAttributes")
const SettingsEffects = require("@Client/Settings/Menu/SettingsEffects")
const Signal = require("@Packages/signal")
const Tags = require("@Shared/Tags")
const Time = require("@Shared/Towers/Time")
const TowersConfig = require("@Config/Towers")
const Trove = require("@Packages/trove")

const localPlayer = Players.LocalPlayer

const spectateTrove = Trove.new()
const characterTrove = Trove.new()
const setupTrove = Trove.new()

const watchablePlayers: { Player } = {}
local watchIndex = 1
local isSpectating = false
local lastSyncedTimer = 0
local lastSyncTime = 0
local started = false
local watchedPlayer: Player? = nil
local watchedHumanoid: Humanoid? = nil
const targetChanged = Signal.new() :: Signal.Signal<Player?>

local spectateFrame: GuiObject
local displayNameLabel: TextLabel
local usernameLabel: TextLabel
local currentTowerLabel: TextLabel
local towerTimerLabel: TextLabel
local trProgressLabel: TextLabel
local modeLabel: TextLabel
local boostUsedLabel: TextLabel
local healthFill: GuiObject
local nextButton: GuiButton
local previousButton: GuiButton
local playerFPSLabel: TextLabel? = nil
local spectatorCountLabel: TextLabel? = nil
local modifiersLabel: TextLabel? = nil
local runRow: GuiObject? = nil

const function updateMusicTarget(): ()
	const manager = SettingsEffects.getMusicManager()
	if manager ~= nil and manager.SetSpectateTarget ~= nil then
		manager.SetSpectateTarget(if watchedPlayer ~= localPlayer then watchedPlayer else nil)
	end
end

const function updatePlayerFPS(): ()
	const label = playerFPSLabel
	if label == nil then
		return
	end
	const target = watchedPlayer
	label.Visible = isSpectating and target ~= nil and target ~= localPlayer
	if not label.Visible or target == nil then
		return
	end
	const fps = PlayerAttributes.reportedFps(target)
	const sampleAt = PlayerAttributes.spectateSampleAt(target)
	const fresh = type(sampleAt) == "number" and Workspace:GetServerTimeNow() - sampleAt <= 5
	label.Text = if fresh and type(fps) == "number"
		then Formatting.fill(MessagesConfig.spectate.fps, { Fps = tostring(fps) })
		else MessagesConfig.spectate.fpsUnknown
end

const function updateSpectatorCount(targetPlayer: Player): ()
	const label = spectatorCountLabel
	if label == nil then
		return
	end
	const count = PlayerAttributes.spectatorCount(targetPlayer)
	label.Visible = isSpectating and count > 0
	label.Text = Formatting.fill(
		if count == 1 then MessagesConfig.spectate.spectator else MessagesConfig.spectate.spectators,
		{ Count = tostring(count) }
	)
end

const function reportTarget(): ()
	BlinkClient.SetSpectateTarget.Fire(if isSpectating then watchedPlayer else nil)
end

const function setCameraSubject(humanoid: Humanoid): ()
	const camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end

	camera.CameraType = Enum.CameraType.Custom
	camera.CameraSubject = humanoid
end

const function bindHumanoid(humanoid: Humanoid): ()
	watchedHumanoid = humanoid
	const function updateHealth(): ()
		const ratio = if humanoid.MaxHealth > 0
			then math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1)
			else 0
		healthFill.Size = UDim2.fromScale(ratio, 1)
	end

	updateHealth()

	characterTrove:Add(humanoid:GetPropertyChangedSignal("Health"):Connect(updateHealth))
	characterTrove:Add(humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(updateHealth))
end

const function watchCharacter(targetPlayer: Player, character: Model): ()
	if watchedPlayer ~= targetPlayer or targetPlayer.Character ~= character then
		return
	end
	characterTrove:Clean()
	watchedHumanoid = nil

	const function bind(child: Instance): ()
		if
			child:IsA("Humanoid")
			and watchedPlayer == targetPlayer
			and targetPlayer.Character == character
		then
			bindHumanoid(child)
			setCameraSubject(child)
		end
	end

	characterTrove:Add(character.ChildAdded:Connect(bind))
	if const humanoid = character:FindFirstChildOfClass("Humanoid") then
		bind(humanoid)
	end
end

const function showRun(shown: boolean): ()
	currentTowerLabel.Visible = shown
	towerTimerLabel.Visible = shown
	if runRow ~= nil then
		runRow.Visible = shown or healthFill:IsDescendantOf(runRow)
	end
end

const function updateTower(targetPlayer: Player): ()
	const tower = PlayerAttributes.currentTower(targetPlayer)
	if tower == nil then
		showRun(false)
		return
	end
	currentTowerLabel.Text = tower
	const textColor, strokeColor = Difficulty.getTowerColors(tower)
	currentTowerLabel.TextColor3 = textColor
	Instances.setOutlineColor(currentTowerLabel, strokeColor)
	showRun(true)
end

const function syncTimer(targetPlayer: Player): ()
	const timer = PlayerAttributes.towerTimer(targetPlayer)
	if timer > 0 then
		lastSyncedTimer = timer
		lastSyncTime = os.clock()
	else
		lastSyncedTimer = 0
		lastSyncTime = 0
	end
end

const function updateBoost(targetPlayer: Player): ()
	const boostNames = PlayerAttributes.boostItemNames(targetPlayer)
	boostUsedLabel.Visible = boostNames ~= nil and boostNames ~= ""
end

const function updateModifiers(targetPlayer: Player): ()
	const label = modifiersLabel
	const template = MessagesConfig.spectate.modifiers
	if label == nil then
		return
	end
	const names =
		ModifierRules.names(ModifierRules.decode(PlayerAttributes.modifiers(targetPlayer)))
	label.Visible = template ~= nil and #names > 0
	if template ~= nil then
		label.Text = Formatting.fill(template, { List = table.concat(names, ", ") })
	end
end

const function updateMode(targetPlayer: Player): ()
	const isPlaying = PlayerAttributes.currentTower(targetPlayer) ~= nil
		or PlayerAttributes.currentTowerRush(targetPlayer) ~= nil
	if not isPlaying then
		modeLabel.Visible = false
		return
	end

	const mode = PlayerAttributes.runMode(targetPlayer)
	Instances.setTag(modeLabel, Tags.practice, mode == "Practice")
	Instances.setTag(modeLabel, Tags.allJumps, mode == "AllJumps")
	if mode == "Practice" then
		modeLabel.Text = MessagesConfig.spectate.practice
		modeLabel.Visible = true
	elseif mode == "AllJumps" then
		modeLabel.Text = MessagesConfig.spectate.allJumps
		modeLabel.Visible = true
	else
		modeLabel.Visible = false
	end
end

const function updateTowerRush(targetPlayer: Player): ()
	const rushId = PlayerAttributes.currentTowerRush(targetPlayer)
	if rushId == nil then
		trProgressLabel.Visible = false
		return
	end
	const rush = TowersConfig.rushes[rushId]
	if rush == nil then
		trProgressLabel.Visible = false
		return
	end
	const index = PlayerAttributes.currentTowerRushIndex(targetPlayer)
	const textColor, strokeColor = Difficulty.getTowerColors(rushId)
	trProgressLabel.Text = `{rushId} - {index}/{#rush.towers}`
	trProgressLabel.TextColor3 = textColor
	trProgressLabel.TextStrokeColor3 = strokeColor
	trProgressLabel.Visible = true
end

const function refreshFps(_targetPlayer: Player): ()
	updatePlayerFPS()
end

const PANEL_UPDATERS: { { attribute: PlayerAttributes.Name, updaters: { (Player) -> () } } } = {
	{ attribute = "CurrentTower", updaters = { updateTower, updateMode } },
	{ attribute = "TowerTimer", updaters = { syncTimer } },
	{ attribute = "BoostItemNames", updaters = { updateBoost } },
	{ attribute = "Modifiers", updaters = { updateModifiers } },
	{ attribute = "RunMode", updaters = { updateMode } },
	{ attribute = "CurrentTowerRush", updaters = { updateTowerRush, updateMode } },
	{ attribute = "CurrentTowerRushIndex", updaters = { updateTowerRush } },
	{ attribute = "SpectateSampleAt", updaters = { refreshFps } },
	{ attribute = "SpectatorCount", updaters = { updateSpectatorCount } },
}

const function updatePlayerFrame(targetPlayer: Player): ()
	spectateTrove:Clean()
	characterTrove:Clean()
	watchedHumanoid = nil

	displayNameLabel.Text = targetPlayer.DisplayName
	usernameLabel.Text = `@{targetPlayer.Name}`

	spectateTrove:Add(targetPlayer.CharacterAdded:Connect(function(character)
		watchCharacter(targetPlayer, character)
	end))
	if targetPlayer.Character ~= nil then
		watchCharacter(targetPlayer, targetPlayer.Character)
	end

	for _, panel in PANEL_UPDATERS do
		for _, update in panel.updaters do
			update(targetPlayer)
			spectateTrove:Add(
				PlayerAttributes.changed(targetPlayer, panel.attribute):Connect(function()
					update(targetPlayer)
				end)
			)
		end
	end

	local elapsedSinceUpdate = 0
	spectateTrove:Add(RunService.Heartbeat:Connect(function(deltaTime)
		elapsedSinceUpdate += deltaTime
		if elapsedSinceUpdate < 0.05 then
			return
		end
		elapsedSinceUpdate = 0
		const camera = Workspace.CurrentCamera
		if watchedHumanoid ~= nil and watchedHumanoid.Parent ~= nil and camera ~= nil then
			if camera.CameraSubject ~= watchedHumanoid then
				setCameraSubject(watchedHumanoid)
			end
		end
		if lastSyncedTimer > 0 and lastSyncTime > 0 then
			const elapsed = os.clock() - lastSyncTime
			towerTimerLabel.Text = Time.formatTimer(lastSyncedTimer + elapsed)
		else
			towerTimerLabel.Text = Time.formatTimer(0)
		end
	end))
end

const function watchPlayer(index: number, excludedPlayer: Player?): ()
	table.clear(watchablePlayers)
	for _, player in Players:GetPlayers() do
		if player ~= excludedPlayer then
			table.insert(watchablePlayers, player)
		end
	end

	if #watchablePlayers == 0 then
		return
	end

	if index > #watchablePlayers then
		watchIndex = 1
	elseif index < 1 then
		watchIndex = #watchablePlayers
	else
		watchIndex = index
	end

	const target: Player? = watchablePlayers[watchIndex]
	if target == nil then
		return
	end

	watchedPlayer = target
	targetChanged:Fire(target)
	reportTarget()
	updateMusicTarget()
	updatePlayerFrame(target)
end

const function hidePanel(): ()
	showRun(false)
	trProgressLabel.Visible = false
	modeLabel.Visible = false
	boostUsedLabel.Visible = false
	if spectatorCountLabel ~= nil then
		spectatorCountLabel.Visible = false
	end
	if modifiersLabel ~= nil then
		modifiersLabel.Visible = false
	end
end

const function resetWatch(): ()
	characterTrove:Clean()
	spectateTrove:Clean()
	watchedPlayer = nil
	watchedHumanoid = nil
	targetChanged:Fire(nil)
	reportTarget()
	updateMusicTarget()
	updatePlayerFPS()

	const character = localPlayer.Character
	const humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid ~= nil then
		setCameraSubject(humanoid)
	end

	hidePanel()
	healthFill.Size = UDim2.fromScale(1, 1)
end

const Spectate = {
	targetChanged = targetChanged,
}

function Spectate.isWatchingOther(): boolean
	return isSpectating and watchedPlayer ~= nil and watchedPlayer ~= localPlayer
end

function Spectate.toggle(): ()
	if not started then
		return
	end

	isSpectating = not isSpectating
	spectateFrame.Visible = isSpectating
	InputActions.setSpectating(isSpectating)

	if isSpectating then
		watchPlayer(watchIndex)
	else
		resetWatch()
	end
end

const function collapseWhenEmpty(row: Instance?): ()
	if row == nil or not row:IsA("GuiObject") then
		return
	end
	const function update(): ()
		for _, child in row:GetChildren() do
			if child:IsA("GuiObject") and child.Visible then
				row.Visible = true
				return
			end
		end
		row.Visible = false
	end
	for _, child in row:GetChildren() do
		if child:IsA("GuiObject") then
			setupTrove:Add(child:GetPropertyChangedSignal("Visible"):Connect(update))
		end
	end
	update()
end

function Spectate.setup(hud: ScreenGui): ()
	if started then
		return
	end
	started = true

	spectateFrame = Instances.expectFrame(hud, "SpectateFrame", true)

	displayNameLabel = Instances.expectLabel(spectateFrame, "DisplayName", true)
	usernameLabel = Instances.expectLabel(spectateFrame, "Username", true)
	const fpsLabel = spectateFrame:FindFirstChild("PlayerFPS", true)
	if fpsLabel ~= nil and fpsLabel:IsA("TextLabel") then
		playerFPSLabel = fpsLabel
		fpsLabel.Visible = false
		fpsLabel.Text = MessagesConfig.spectate.fpsUnknown
	end
	const countLabel = spectateFrame:FindFirstChild("SpectatorCount", true)
	if countLabel ~= nil and countLabel:IsA("TextLabel") then
		spectatorCountLabel = countLabel
	end
	const modsLabel = spectateFrame:FindFirstChild("Modifiers", true)
	if modsLabel ~= nil and modsLabel:IsA("TextLabel") then
		modifiersLabel = modsLabel
	end
	runRow = Instances.findGuiObject(spectateFrame, "RunRow", true)
	boostUsedLabel = Instances.expectLabel(spectateFrame, "BoostUsed", true)
	currentTowerLabel = Instances.expectLabel(spectateFrame, "CurrentTower", true)
	towerTimerLabel = Instances.expectLabel(spectateFrame, "TowerTimer", true)
	trProgressLabel = Instances.expectLabel(spectateFrame, "TRProgress", true)
	modeLabel = Instances.expectLabel(spectateFrame, "Mode", true)
	const fill =
		Instances.expectChild(Instances.expectChild(spectateFrame, "HealthBar", true), "Fill", true)
	if not fill:IsA("GuiObject") then
		error(`{fill:GetFullName()} must be a GuiObject`)
	end
	healthFill = fill
	nextButton = Instances.expectButton(spectateFrame, "Next", true)
	previousButton = Instances.expectButton(spectateFrame, "Previous", true)

	spectateFrame.Visible = false
	hidePanel()
	collapseWhenEmpty(spectateFrame:FindFirstChild("StatusRow", true))
	collapseWhenEmpty(spectateFrame:FindFirstChild("Footer", true))
	setupTrove:Add(PerformanceStats.observeFps(function(fps: number)
		const manager = SettingsEffects.getMusicManager()
		const currentSong = if manager ~= nil then manager.CurrentSong else nil
		const sound = if currentSong ~= nil and currentSong.song.IsPlaying
			then currentSong.song
			else nil
		BlinkClient.ReportSpectateStatus.Fire(
			math.clamp(fps, 0, 10000),
			sound,
			if sound ~= nil then sound.TimePosition else 0
		)
		updateMusicTarget()
		updatePlayerFPS()
	end) :: Trove.Trackable)

	const function bindStep(
		actionName: InputActions.ActionName,
		button: GuiButton,
		step: number
	): ()
		const function move(): ()
			if isSpectating then
				watchPlayer(watchIndex + step)
			end
		end
		setupTrove:Add(InputActions.get(actionName).Pressed:Connect(function()
			if UserInputService:GetFocusedTextBox() == nil then
				move()
			end
		end))
		setupTrove:Add(InputActions.bindButton(actionName, button, move) :: Trove.Trackable)
	end
	bindStep("SpectatePrevious", previousButton, -1)
	bindStep("SpectateNext", nextButton, 1)
	KeyHint.bind(setupTrove, previousButton, "SpectatePrevious")
	KeyHint.bind(setupTrove, nextButton, "SpectateNext")

	setupTrove:Add(Players.PlayerRemoving:Connect(function(removedPlayer: Player)
		if const removedIndex = table.find(watchablePlayers, removedPlayer) then
			table.remove(watchablePlayers, removedIndex)
		end

		if isSpectating and removedPlayer == watchedPlayer then
			if #watchablePlayers > 0 then
				watchPlayer(watchIndex, removedPlayer)
			else
				Spectate.toggle()
			end
		elseif watchedPlayer ~= nil then
			watchIndex = table.find(watchablePlayers, watchedPlayer) or 1
		end
	end))
end

function Spectate.destroy(): ()
	if not started then
		return
	end

	if isSpectating then
		resetWatch()
	end
	isSpectating = false
	started = false
	setupTrove:Clean()
	spectateTrove:Clean()
	characterTrove:Clean()
	playerFPSLabel = nil
	spectatorCountLabel = nil
	table.clear(watchablePlayers)
end

return Spectate
