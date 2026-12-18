const UserInputService = game:GetService("UserInputService")

const Audio = require("@Client/Settings/Menu/Audio")
const Chat = require("@Client/Settings/Menu/Chat")
const ConfigTypes = require("@Shared/ConfigTypes")
const Controls = require("@Client/Settings/Menu/Controls")
const CustomSettingsRows = require("@Client/Settings/Menu/CustomSettingsRows")
const Dropdown = require("@Client/UI/Components/Dropdown")
const Gameplay = require("@Client/Settings/Menu/Gameplay")
const HideUI = require("@Client/Settings/HideUI")
const InputActions = require("@Client/Settings/InputActions")
const Instances = require("@Shared/Instances")
const MenuTypes = require("@Client/Settings/Menu/MenuTypes")
const MenuUI = require("@Client/UI/Components/MenuUI")
const Pages = require("@Client/Settings/Menu/Pages")
const SettingSlider = require("@Client/UI/Components/SettingSlider")
const SettingsController = require("@Client/Settings/Menu/SettingsController")
const SettingsEffects = require("@Client/Settings/Menu/SettingsEffects")
const SettingsSearch = require("@Client/Settings/Menu/SettingsSearch")
const Toggle = require("@Client/UI/Components/Toggle")
const Trove = require("@Packages/trove")
const Visual = require("@Client/Settings/Menu/Visual")

type ApplyKey = MenuTypes.ApplyKey
type SettingKey = ConfigTypes.SettingKey
type Settings = ConfigTypes.Settings

const CATEGORIES = { Gameplay, Visual, Audio, Controls, Chat, Pages }

const TABS = {
	{ button = "GameplayButton", frame = "GameplayFrame" },
	{ button = "VisualButton", frame = "VisualFrame" },
	{ button = "AudioButton", frame = "AudioFrame" },
	{ button = "ControlsButton", frame = "ControlsFrame" },
	{ button = "ChatButton", frame = "ChatFrame" },
}

const appliers: { [ApplyKey]: MenuTypes.SettingApplier? } = {}
const trove = Trove.new()
local started = false

const function register(key: ApplyKey, setter: MenuTypes.SettingApplier?): ()
	if setter == nil then
		return
	end
	appliers[key] = setter
end

const function findSettingParts(root: Instance, frameName: string): (Frame?, TextLabel?)
	const settingFrame = Instances.findFrame(root, frameName, true)
	const label = if settingFrame ~= nil then settingFrame:FindFirstChild("ValueLabel") else nil
	return settingFrame, if label ~= nil and label:IsA("TextLabel") then label else nil
end

const function ownCleanup(cleanup: (() -> ())?): ()
	if cleanup ~= nil then
		trove:Add(cleanup :: Trove.Trackable)
	end
end

const function ownConnection(connection: RBXScriptConnection): ()
	trove:Add(connection)
end

const function bindDropdown(
	container: GuiObject,
	options: { string },
	onSelected: (string) -> ()
): ((string) -> ())?
	const setter, cleanup = Dropdown.choice(container, options, onSelected)
	ownCleanup(cleanup)
	return setter
end

const function bindChecklist(
	container: GuiObject,
	options: { string },
	none: string,
	onChanged: (string, boolean) -> (),
	summary: (({ string }) -> string)?
): ((string, boolean) -> ())?
	const setter, cleanup = Dropdown.checklist(container, options, none, onChanged, summary)
	ownCleanup(cleanup)
	return setter
end

const function bindSlider(
	frame: Frame,
	config: SettingSlider.SliderConfig,
	label: TextLabel?,
	formatValue: (number) -> string,
	onChanged: (number) -> ()
): ((number) -> ())?
	const setter, cleanup = SettingSlider(frame, config, label, formatValue, onChanged)
	ownCleanup(cleanup)
	return setter
end

const function bindToggle(button: TextButton, onChanged: (boolean) -> ()): ((boolean) -> ())?
	const setter, cleanup = Toggle(button, onChanged)
	ownCleanup(cleanup)
	return setter
end

const function applyDeviceFilters(frame: Frame?, def: MenuTypes.RowDef): ()
	if frame == nil then
		return
	end
	if (def.mobileOnly == true) or (def.pcOnly == true) then
		const function updateVisibility(): ()
			const isTouch = InputActions.isTouch()
			if def.pcOnly then
				frame.Visible = not isTouch
			elseif def.mobileOnly then
				frame.Visible = isTouch
			end
		end
		updateVisibility()
		trove:Add(
			UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateVisibility)
		)
	end
end

const function bindGroups(tabFrame: Instance): ()
	for _, group in tabFrame:GetChildren() do
		if not group:IsA("GuiObject") or group:FindFirstChild("SettingsName") ~= nil then
			continue
		end
		const rows: { GuiObject } = {}
		for _, child in group:GetChildren() do
			if child:IsA("GuiObject") and child:FindFirstChild("SettingsName") ~= nil then
				table.insert(rows, child)
			end
		end
		if #rows == 0 then
			continue
		end
		const function update(): ()
			local showing = false
			for _, row in rows do
				if row.Parent == group and row.Visible then
					showing = true
					break
				end
			end
			group.Visible = showing
		end
		for _, row in rows do
			trove:Add(row:GetPropertyChangedSignal("Visible"):Connect(update))
		end
		trove:Add(group.ChildRemoved:Connect(update))
		update()
	end
end

const SettingsTabs = {}

const function dispatchToggle(def: MenuTypes.ToggleDef, menus: Instance): ()
	const rowFrame = Instances.findFrame(menus, def.frame, true)
	if rowFrame == nil then
		return
	end
	applyDeviceFilters(rowFrame, def)
	const button = Instances.findTextButton(rowFrame, "ToggleButton")
	if button == nil then
		return
	end

	const key: SettingKey? = def.key
	const invert = def.invert == true
	const onChanged = def.onChanged

	const setter = bindToggle(button, function(enabled)
		if onChanged ~= nil then
			onChanged(enabled)
		end
		if key ~= nil then
			SettingsController.set(key, if invert then not enabled else enabled)
		end
	end)

	if key ~= nil then
		register(key, function(rawValue: unknown)
			if setter == nil or type(rawValue) ~= "boolean" then
				return
			end
			const visualValue = if invert then not rawValue else rawValue
			setter(visualValue)
			if onChanged ~= nil then
				onChanged(visualValue)
			end
		end)
	end
end

const function dispatchChoice(def: MenuTypes.ChoiceDef, menus: Instance): ()
	const rowFrame = Instances.findFrame(menus, def.frame, true)
	if rowFrame == nil then
		return
	end
	applyDeviceFilters(rowFrame, def)

	const container = rowFrame:FindFirstChild("OptionsFrame")
	if container == nil or not container:IsA("GuiObject") then
		return
	end

	const key: SettingKey? = def.key
	const onSelected = def.onSelected

	const setter = bindDropdown(container, def.options, function(selected)
		if onSelected ~= nil then
			onSelected(selected)
		end
		if key ~= nil then
			SettingsController.set(key, selected)
		end
	end)

	if key ~= nil then
		register(key, function(rawValue: unknown)
			if setter == nil or type(rawValue) ~= "string" then
				return
			end
			setter(rawValue)
			if onSelected ~= nil then
				onSelected(rawValue)
			end
		end)
	end
end

const function dispatchSlider(def: MenuTypes.SliderDef, menus: Instance): ()
	const rowFrame, label = findSettingParts(menus, def.frame)
	if rowFrame == nil then
		return
	end
	applyDeviceFilters(rowFrame, def)

	const onChanged = def.onChanged

	const setter = bindSlider(
		rowFrame,
		{
			min = def.min,
			max = def.max,
			increment = def.increment,
			defaultValue = def.defaultValue,
		},
		label,
		def.formatValue,
		function(value)
			if onChanged ~= nil then
				onChanged(value)
			end
			SettingsController.set(def.key, value)
		end
	)

	const storedToIndex = def.storedToIndex
	if storedToIndex ~= nil then
		register(def.key, function(rawValue: unknown)
			if setter == nil then
				return
			end
			const value = storedToIndex(rawValue)
			setter(value)
			if onChanged ~= nil then
				onChanged(value)
			end
		end)
	else
		register(def.key, function(rawValue: unknown)
			if setter == nil or type(rawValue) ~= "number" then
				return
			end
			setter(rawValue)
			if onChanged ~= nil then
				onChanged(rawValue)
			end
		end)
	end
end

function SettingsTabs.setup(settingsMenu: Frame): ()
	if started then
		return
	end

	const tabs = settingsMenu:FindFirstChild("SettingsTabs")
	if tabs == nil then
		warn(`{settingsMenu:GetFullName()} has no SettingsTabs, so the settings menu does nothing.`)
		return
	end
	started = true

	local firstButton: GuiButton? = nil
	local firstFrame: GuiObject? = nil
	const searchTabs: { SettingsSearch.Tab } = {}

	for _, entry in TABS do
		const button = tabs:FindFirstChild(entry.button)
		const tabFrame = settingsMenu:FindFirstChild(entry.frame)

		if
			button == nil
			or not button:IsA("GuiButton")
			or tabFrame == nil
			or not tabFrame:IsA("GuiObject")
		then
			continue
		end
		if firstButton == nil then
			firstButton = button
			firstFrame = tabFrame
		end
		if tabFrame:IsA("ScrollingFrame") then
			table.insert(searchTabs, { button = button, frame = tabFrame })
		end

		trove:Add(button.Activated:Connect(function()
			MenuUI.openFrame(tabFrame, button, true)
		end))
		trove:Add(button.MouseEnter:Connect(MenuUI.playHover))
	end

	if firstButton ~= nil and firstFrame ~= nil then
		MenuUI.selectFrame(firstFrame, firstButton, true)
	end

	SettingsEffects.setup(settingsMenu)

	const menus: Instance = settingsMenu.Parent or settingsMenu
	const context: MenuTypes.BindContext = {
		settingsMenu = settingsMenu,
		menus = menus,
		bindToggle = bindToggle,
		bindDropdown = bindDropdown,
		bindChecklist = bindChecklist,
		bindSlider = bindSlider,
		findSettingParts = findSettingParts,
		register = register,
		ownConnection = ownConnection,
		ownCleanup = ownCleanup,
	}

	for _, category in CATEGORIES do
		for _, def in category do
			if def.type == "toggle" then
				dispatchToggle(def, menus)
			elseif def.type == "choice" then
				dispatchChoice(def, menus)
			elseif def.type == "slider" then
				dispatchSlider(def, menus)
			else
				def.setup(context)
			end
		end
	end

	CustomSettingsRows.setup(context)

	for _, entry in TABS do
		if const tabFrame = settingsMenu:FindFirstChild(entry.frame) then
			bindGroups(tabFrame)
		end
	end
	SettingsSearch.setup(settingsMenu, searchTabs, trove)
end

function SettingsTabs.destroy(): ()
	if not started then
		return
	end

	started = false
	trove:Clean()
	table.clear(appliers)
	CustomSettingsRows.destroy()
	SettingsEffects.destroy()
	HideUI.destroy()
end

function SettingsTabs.applySettings(settings: Settings): ()
	const values = (settings :: unknown) :: { [string]: unknown }
	for key, applier in appliers do
		if applier ~= nil and not SettingsController.isPending(key) then
			applier(values[key])
		end
	end

	CustomSettingsRows.applySettings(settings)
end

return SettingsTabs
