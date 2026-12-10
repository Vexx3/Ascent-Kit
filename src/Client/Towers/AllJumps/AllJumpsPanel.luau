const Players = game:GetService("Players")

const AllJumpsController = require("@Client/Towers/AllJumps/AllJumpsController")
const ConfigTypes = require("@Shared/ConfigTypes")
const Formatting = require("@Shared/Formatting")
const Instances = require("@Shared/Instances")
const MenuUI = require("@Client/UI/Components/MenuUI")
const MessagesConfig = require("@Config/Messages")
const Notification = require("@Client/UI/Components/Notification")
const PlayerAttributes = require("@Shared/PlayerAttributes")
const SettingsController = require("@Client/Settings/Menu/SettingsController")
const Tags = require("@Shared/Tags")
const Toggle = require("@Client/UI/Components/Toggle")
const Trove = require("@Packages/trove")

type Settings = ConfigTypes.Settings

type LoadSetting =
	"checkpointCamera"
	| "checkpointButtons"
	| "checkpointLighting"
	| "checkpointBoosts"
	| "checkpointObjects"

const Messages = MessagesConfig.checkpoints
const localPlayer = Players.LocalPlayer

const trove = Trove.new()
local started = false
local setLoadsCamera: ((boolean) -> ())? = nil
local setLoadsButtons: ((boolean) -> ())? = nil
local setLoadsLighting: ((boolean) -> ())? = nil
local setLoadsBoosts: ((boolean) -> ())? = nil
local setLoadsObjects: ((boolean) -> ())? = nil
local transparencyBox: TextBox? = nil
local closePanel: (() -> ())? = nil
local togglePanel: (() -> boolean?)? = nil
local latestSettings: Settings? = nil

const AllJumpsPanel = {}

const function readNumber(box: TextBox): number?
	const value = tonumber(Formatting.trim(box.Text))
	return if value ~= nil and math.isfinite(value) then value else nil
end

const function setTransparency(box: TextBox): ()
	const value = readNumber(box)
	if value == nil or value < 0 or value > 1 then
		Notification.showError(Messages.transparencyInvalid)
		return
	end
	box.Text = ""
	AllJumpsController.setMarkerTransparency(value)
	SettingsController.set("checkpointTransparency", value)
end

const function teleport(box: TextBox): ()
	const count = AllJumpsController.checkpointCount()
	if count == 0 then
		Notification.showError(Messages.none)
		return
	end
	const value = readNumber(box)
	if value == nil or value ~= math.floor(value) or value < 1 or value > count then
		Notification.showError(Formatting.fill(Messages.numberInvalid, { Count = tostring(count) }))
		return
	end
	AllJumpsController.teleportTo(value)
end

const function bindInputRow(row: Instance, action: (TextBox) -> ()): TextBox
	const box = Instances.expectTextBox(row, "InputBox")
	const button = Instances.expectButton(row, "Button")
	trove:Add(button.Activated:Connect(function()
		MenuUI.playClick()
		action(box)
	end))
	trove:Add(box.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			action(box)
		end
	end))
	return box
end

const function bindToggleRow(row: Instance, key: LoadSetting): ((boolean) -> ())?
	const toggleButton = Instances.expectChild(row, "ToggleButton")
	if not toggleButton:IsA("TextButton") then
		error(`{toggleButton:GetFullName()} must be a TextButton`)
	end
	const setter, cleanup = Toggle(toggleButton, function(enabled)
		SettingsController.set(key, enabled)
	end)
	if cleanup ~= nil then
		trove:Add(cleanup :: Trove.Trackable)
	end
	return setter
end

function AllJumpsPanel.setup(gui: ScreenGui, buttonsHolder: GuiObject): ()
	if started then
		return
	end
	const menuButton = buttonsHolder:FindFirstChild("AJMenuButton")
	const panel = gui:FindFirstChild("AJSettings", true)
	if
		menuButton == nil
		or not menuButton:IsA("GuiButton")
		or panel == nil
		or not panel:IsA("GuiObject")
	then
		return
	end
	started = true
	panel.Visible = false

	const function toggle(): boolean
		const opened = MenuUI.toggle(panel)
		Instances.setTag(menuButton, Tags.active, opened)
		return opened
	end
	togglePanel = function(): boolean?
		if not menuButton.Visible then
			return nil
		end
		MenuUI.playClick()
		return toggle()
	end

	const function close(): ()
		MenuUI.setVisible(panel, false)
		Instances.setTag(menuButton, Tags.active, false)
	end
	closePanel = close

	const function refreshMode(): ()
		const inCheckpointMode = PlayerAttributes.runMode(localPlayer) ~= "Normal"
		menuButton.Visible = inCheckpointMode
		if not inCheckpointMode then
			close()
		end
	end
	trove:Add(PlayerAttributes.changed(localPlayer, "RunMode"):Connect(refreshMode))
	refreshMode()

	const countLabel = Instances.expectLabel(panel, "CheckpointPlaced", true)
	const function showCount(count: number): ()
		countLabel.Text = Formatting.fill(Messages.placed, { Count = tostring(count) })
	end
	trove:Add(AllJumpsController.countChanged:Connect(showCount))
	showCount(AllJumpsController.checkpointCount())

	setLoadsCamera =
		bindToggleRow(Instances.expectChild(panel, "CPLoadCam", true), "checkpointCamera")
	if const buttonsRow = panel:FindFirstChild("CPLoadButtons", true) then
		setLoadsButtons = bindToggleRow(buttonsRow, "checkpointButtons")
	end
	if const lightingRow = panel:FindFirstChild("CPLoadLighting", true) then
		setLoadsLighting = bindToggleRow(lightingRow, "checkpointLighting")
	end
	if const boostsRow = panel:FindFirstChild("CPLoadBoosts", true) then
		setLoadsBoosts = bindToggleRow(boostsRow, "checkpointBoosts")
	end
	if const objectsRow = panel:FindFirstChild("CPLoadObjects", true) then
		setLoadsObjects = bindToggleRow(objectsRow, "checkpointObjects")
	end

	transparencyBox =
		bindInputRow(Instances.expectChild(panel, "CPTransparency", true), setTransparency)
	bindInputRow(Instances.expectChild(panel, "TPCheckpoint", true), teleport)

	const settings = latestSettings
	if settings ~= nil then
		AllJumpsPanel.applySettings(settings)
	end
end

const function applyToggle(setter: ((boolean) -> ())?, value: boolean): ()
	if setter ~= nil then
		setter(value)
	end
end

function AllJumpsPanel.applySettings(settings: Settings): ()
	latestSettings = settings
	applyToggle(setLoadsCamera, settings.checkpointCamera)
	applyToggle(setLoadsButtons, settings.checkpointButtons)
	applyToggle(setLoadsLighting, settings.checkpointLighting)
	applyToggle(setLoadsBoosts, settings.checkpointBoosts)
	applyToggle(setLoadsObjects, settings.checkpointObjects)
	const box = transparencyBox
	if box ~= nil then
		box.PlaceholderText = tostring(settings.checkpointTransparency)
	end
end

function AllJumpsPanel.close(): ()
	const close = closePanel
	if close ~= nil then
		close()
	end
end

function AllJumpsPanel.toggle(): boolean?
	const toggle = togglePanel
	return if toggle ~= nil then toggle() else nil
end

function AllJumpsPanel.destroy(): ()
	if not started then
		return
	end
	started = false
	trove:Clean()
	closePanel = nil
	togglePanel = nil
	setLoadsCamera = nil
	setLoadsButtons = nil
	setLoadsLighting = nil
	setLoadsBoosts = nil
	setLoadsObjects = nil
	transparencyBox = nil
end

return AllJumpsPanel
