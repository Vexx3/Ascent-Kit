const GuiService = game:GetService("GuiService")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")
const TextChatService = game:GetService("TextChatService")
const UserInputService = game:GetService("UserInputService")
const Workspace = game:GetService("Workspace")

const CosmeticsVisibility = require("@Client/Cosmetics/CosmeticsVisibility")
const Formatting = require("@Shared/Formatting")
const HudController = require("@Client/Towers/Hud/HudController")
const InputActions = require("@Client/Settings/InputActions")
const Instances = require("@Shared/Instances")
const MessagesConfig = require("@Config/Messages")
const PerformanceStats = require("@Client/Settings/PerformanceStats")
const Screens = require("@Client/UI/Screens")
const SettingsController = require("@Client/Settings/Menu/SettingsController")
const Trove = require("@Packages/trove")
const VisualsConfig = require("@Config/Visuals")

const BubbleChatConfiguration = TextChatService.BubbleChatConfiguration

type MusicManager = {
	CurrentSong: {
		name: string,
		song: Sound,
	}?,
	Communicator: BindableEvent,
	Events: {
		SONG_CHANGED: string,
		SONG_DATA_CHANGED: string,
	},
	SoundGroup: SoundGroup,
	Muted: boolean,
	SetSpectateTarget: ((Player?) -> ())?,
}

const DEFAULT_CAMERA_FIELD_OF_VIEW = 70
const initialCamera = Workspace.CurrentCamera
const AUDIO_VISUALIZER_BASE_FIELD_OF_VIEW = if initialCamera ~= nil
	then initialCamera.FieldOfView
	else DEFAULT_CAMERA_FIELD_OF_VIEW
const AUDIO_VISUALIZER_DIVISORS = VisualsConfig.audioVisualizerStrength

local musicManager: MusicManager? = nil
const rootTrove = Trove.new()
local initialized = false

local timerPanel: GuiObject?
local timerPanelStroke: UIStroke?
const timerContents: { GuiObject } = {}
local currentStatus: GuiObject?
local statusPosition = UDim2.fromScale(0, 0)
local fitTimerStatus: (() -> ())? = nil
const restoreTimer: { () -> () } = {}
local timerHidden = false

local audioVisualizerConnection: RBXScriptConnection? = nil
local audioVisualizerMode: string? = nil

const SettingsEffects = {}

const function resolveTimerUi(): ()
	const towerGui = Screens.find("TowerGUI")
	const panel = if towerGui ~= nil then towerGui:FindFirstChild("TimerPanel") else nil
	if panel == nil or not panel:IsA("GuiObject") then
		return
	end

	timerPanel = panel
	table.insert(restoreTimer, Instances.rememberProperty(panel, "BackgroundTransparency"))
	if panel:IsA("GuiButton") then
		rootTrove:Add(panel.Activated:Connect(function()
			const hidden = not timerHidden
			SettingsEffects.applyHideTimer(hidden)
			SettingsController.set("hideTimer", hidden)
		end))
	else
		warn("TowerGUI's TimerPanel is not a button, so clicking the timer does not hide it.")
	end
	const status = if towerGui ~= nil then towerGui:FindFirstChild("CurrentStatus") else nil
	if status ~= nil and status:IsA("GuiObject") then
		currentStatus = status
		statusPosition = status.Position
		table.insert(restoreTimer, Instances.rememberProperty(status, "Position"))
		const readout = Instances.findGuiObject(towerGui, "TimerStatus")
		if readout ~= nil and towerGui ~= nil then
			const home = readout.Position
			table.insert(restoreTimer, Instances.rememberProperty(readout, "Position"))
			const function fit(): ()
				if not timerHidden or status:GetAttribute("CenterWhenTimerHidden") ~= true then
					return
				end
				const scale = Instances.offsetScale(status)
				const bottom = status.AbsolutePosition.Y
					+ status.AbsoluteSize.Y
					- towerGui.AbsolutePosition.Y
					- home.Y.Scale * towerGui.AbsoluteSize.Y
				const offset = math.max(home.Y.Offset, bottom / scale + 4)
				readout.Position = UDim2.new(home.X, UDim.new(home.Y.Scale, offset))
			end
			fitTimerStatus = fit
			rootTrove:Add(status:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit))
			rootTrove:Add(status:GetPropertyChangedSignal("AbsolutePosition"):Connect(fit))
		end
	end

	const stroke = panel:FindFirstChild("UIStroke")
	if stroke ~= nil and stroke:IsA("UIStroke") then
		timerPanelStroke = stroke
		table.insert(restoreTimer, Instances.rememberProperty(stroke, "Transparency"))
	end

	for _, name in { "Timer", "Clock" } do
		if const part = Instances.findGuiObject(panel, name) then
			table.insert(timerContents, part)
			table.insert(restoreTimer, Instances.rememberProperty(part, "Visible"))
		end
	end
end

function SettingsEffects.setup(settingsMenu: Frame): ()
	if initialized then
		return
	end
	initialized = true
	resolveTimerUi()

	const musicTitleLabel = Instances.findLabel(settingsMenu, "MusicTitle", true)
	rootTrove:Add(task.spawn(function()
		const musicFolder = Instances.waitForChildAsync(ReplicatedStorage, "Background Music")
		const managerModule = Instances.waitForChildAsync(musicFolder, "MusicSystemManager")
		-- dynamic require: the music system belongs to the place, not to
		-- this kit, so it is found by name and narrowed to the contract
		-- used here.
		const manager = (require(managerModule) :: unknown) :: MusicManager

		musicManager = manager

		const titleLabel = musicTitleLabel
		if titleLabel == nil then
			return
		end

		const function refreshTitle(): ()
			titleLabel.Text = if manager.CurrentSong ~= nil
				then Formatting.fill(
					MessagesConfig.settingsMenu.music,
					{ Song = manager.CurrentSong.name }
				)
				else MessagesConfig.settingsMenu.noMusic
		end
		refreshTitle()
		rootTrove:Add(manager.Communicator.Event:Connect(function(eventType: string)
			if
				eventType == manager.Events.SONG_CHANGED
				or eventType == manager.Events.SONG_DATA_CHANGED
			then
				refreshTitle()
			end
		end))
	end))
end

function SettingsEffects.getMusicManager(): MusicManager?
	return musicManager
end

function SettingsEffects.applyHideTimer(hidden: boolean): ()
	timerHidden = hidden
	HudController.setTimerHidden(hidden)
	if not hidden then
		for _, restore in restoreTimer do
			restore()
		end
		return
	end

	const panel = timerPanel
	if panel ~= nil then
		panel.BackgroundTransparency = 1
	end
	const status = currentStatus
	if status ~= nil and panel ~= nil then
		const first = status:FindFirstChild("TowerAcronym")
		const lineHeight = if first ~= nil and first:IsA("GuiObject")
			then first.AbsoluteSize.Y
			else 0
		const inset = math.max(0, panel.AbsoluteSize.Y - lineHeight)
			/ 2
			/ Instances.offsetScale(panel)
		const top = panel.Position.Y
		const horizontal = if status:GetAttribute("CenterWhenTimerHidden") == true
			then panel.Position.X
			else statusPosition.X
		status.Position = UDim2.new(horizontal, UDim.new(top.Scale, top.Offset + inset))
		if fitTimerStatus ~= nil then
			fitTimerStatus()
		end
	end
	if timerPanelStroke ~= nil then
		timerPanelStroke.Transparency = 1
	end
	for _, part in timerContents do
		part.Visible = false
	end
end

function SettingsEffects.applyBubbleChat(enabled: boolean): ()
	BubbleChatConfiguration.Enabled = enabled
end

function SettingsEffects.applyAudioVisualizer(selected: string): ()
	if selected == audioVisualizerMode then
		return
	end
	audioVisualizerMode = selected
	if audioVisualizerConnection ~= nil then
		audioVisualizerConnection:Disconnect()
		audioVisualizerConnection = nil
		if const camera = Workspace.CurrentCamera then
			camera.FieldOfView = AUDIO_VISUALIZER_BASE_FIELD_OF_VIEW
		end
	end

	const divisor = AUDIO_VISUALIZER_DIVISORS[selected]
	if divisor == nil then
		return
	end

	audioVisualizerConnection = RunService.PreRender:Connect(function()
		const frameCamera = Workspace.CurrentCamera
		if frameCamera == nil then
			return
		end

		const manager = musicManager
		const song = if manager ~= nil then manager.CurrentSong else nil
		const loudness = if song ~= nil then song.song.PlaybackLoudness else 0
		frameCamera.FieldOfView = AUDIO_VISUALIZER_BASE_FIELD_OF_VIEW + loudness / divisor
	end)
end

-- The dot goes where the camera looks, the middle of the whole screen. A HUD
-- kept clear of the topbar and the notch has its own middle lower than that,
-- so 0.5 by scale misses.
const function centreDot(dotFrame: GuiObject): ()
	const camera = Workspace.CurrentCamera
	const parent = dotFrame.Parent
	if camera == nil or parent == nil or not parent:IsA("GuiBase2d") then
		return
	end
	const middle = camera.ViewportSize / 2 - GuiService:GetGuiInset()
	const offset = (middle - parent.AbsolutePosition) / Instances.offsetScale(parent)
	dotFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	dotFrame.Position = UDim2.fromOffset(offset.X, offset.Y)
end

function SettingsEffects.setupAlignmentDot(dotFrame: GuiObject?): (boolean) -> ()
	local isDotEnabled = false
	if dotFrame == nil then
		return function(_enabled: boolean) end
	end

	const following = Trove.new()
	rootTrove:Add(following)
	const function place(): ()
		centreDot(dotFrame)
	end
	const function follow(): ()
		following:Clean()
		if not dotFrame.Visible then
			return
		end
		place()
		if const camera = Workspace.CurrentCamera then
			following:Add(camera:GetPropertyChangedSignal("ViewportSize"):Connect(place))
		end
		const parent = dotFrame.Parent
		if parent ~= nil and parent:IsA("GuiBase2d") then
			following:Add(parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(place))
			if const scale = parent:FindFirstChildOfClass("UIScale") then
				following:Add(scale:GetPropertyChangedSignal("Scale"):Connect(place))
			end
		end
	end
	rootTrove:Add(dotFrame:GetPropertyChangedSignal("Visible"):Connect(follow))

	const function update(): ()
		dotFrame.Visible = isDotEnabled and InputActions.isTouch()
	end
	rootTrove:Add(UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(update))
	update()
	follow()

	return function(enabled: boolean): ()
		isDotEnabled = enabled
		update()
	end
end

function SettingsEffects.destroy(): ()
	if not initialized then
		return
	end

	initialized = false
	SettingsEffects.applyHideTimer(false)
	table.clear(restoreTimer)
	rootTrove:Clean()
	CosmeticsVisibility.setTransparentAccessories(false)
	if audioVisualizerConnection ~= nil then
		audioVisualizerConnection:Disconnect()
		audioVisualizerConnection = nil
	end
	audioVisualizerMode = nil

	if const camera = Workspace.CurrentCamera then
		camera.FieldOfView = AUDIO_VISUALIZER_BASE_FIELD_OF_VIEW
	end
	PerformanceStats.destroy()
	musicManager = nil
	timerPanel = nil
	timerPanelStroke = nil
	table.clear(timerContents)
	currentStatus = nil
	fitTimerStatus = nil
end

return SettingsEffects
