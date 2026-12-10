const UserInputService = game:GetService("UserInputService")

const ConfigTypes = require("@Shared/ConfigTypes")
const CustomSettings = require("@Shared/Settings/CustomSettings")
const InputActions = require("@Client/Settings/InputActions")
const Instances = require("@Shared/Instances")
const MenuTypes = require("@Client/Settings/Menu/MenuTypes")
const MenuUI = require("@Client/UI/Components/MenuUI")
const MessagesConfig = require("@Config/Messages")
const SettingsController = require("@Client/Settings/Menu/SettingsController")

type CustomSetting = ConfigTypes.CustomSetting
type Settings = ConfigTypes.Settings

const TEMPLATES = "CustomTemplates"

const TEMPLATE_FOR: { [string]: string } = {
	toggle = "Toggle",
	number = "Number",
	choice = "Choice",
	key = "Key",
}

const TAB_FOR: { [string]: string } = {
	Gameplay = "GameplayFrame",
	Visual = "VisualFrame",
	Audio = "AudioFrame",
	Controls = "ControlsFrame",
	Chat = "ChatFrame",
	Misc = "ChatFrame",
}

const CustomSettingsRows = {}

const appliers: { [string]: ((Settings) -> ())? } = {}
const cloned: { Instance } = {}

const function formatValue(value: number): string
	return string.format("%g", value)
end

const function prettify(key: string): string
	const spaced = (string.gsub(key, "(%l)(%u)", "%1 %2"))
	return (string.gsub(spaced, "^%l", string.upper))
end

const function authoredRow(settingsMenu: Frame, frameName: string): Frame?
	const found = settingsMenu:FindFirstChild(frameName, true)
	if found == nil or not found:IsA("Frame") then
		return nil
	end
	return if found:FindFirstAncestor(TEMPLATES) ~= nil then nil else found
end

const function cloneRow(settingsMenu: Frame, key: string, declaration: CustomSetting): Frame?
	const holder = settingsMenu:FindFirstChild(TEMPLATES)
	const template = if holder ~= nil
		then holder:FindFirstChild(TEMPLATE_FOR[declaration.kind])
		else nil
	if template == nil or not template:IsA("Frame") then
		warn(
			`The settings menu has no {TEMPLATES} > {TEMPLATE_FOR[declaration.kind]} to copy, so `
				.. `"{key}" cannot be shown. Author a row named "{key}" instead.`
		)
		return nil
	end

	const categoryName = declaration.category or "Gameplay"
	const tab = settingsMenu:FindFirstChild(TAB_FOR[categoryName])
	if tab == nil or not tab:IsA("GuiObject") then
		warn(`The settings menu has no {categoryName} tab, so "{key}" cannot be shown.`)
		return nil
	end

	const row = template:Clone()
	row.Name = declaration.frame or key
	row.LayoutOrder = declaration.order or 0
	const label = row:FindFirstChild("SettingsName")
	if label ~= nil and label:IsA("TextLabel") then
		label.Text = declaration.name or prettify(key)
	end
	row.Parent = tab
	table.insert(cloned, row)
	return row
end

const function bindToggle(
	context: MenuTypes.BindContext,
	key: string,
	declaration: ConfigTypes.CustomToggle,
	rowFrame: Frame
): ()
	const button = Instances.findTextButton(rowFrame, "ToggleButton")
	if button == nil then
		warn(`The settings row "{rowFrame.Name}" has no ToggleButton, so "{key}" cannot be shown.`)
		return
	end

	const setter = context.bindToggle(button, function(enabled)
		SettingsController.setCustom(key, declaration.kind, enabled)
	end)
	if setter == nil then
		warn(`The ToggleButton in "{rowFrame.Name}" has no Circle, so "{key}" cannot be shown.`)
		return
	end

	appliers[key] = function(settings)
		setter(CustomSettings.toggle(settings, key))
	end
end

const function bindChoice(
	context: MenuTypes.BindContext,
	key: string,
	declaration: ConfigTypes.CustomChoice,
	rowFrame: Frame
): ()
	const container = Instances.findGuiObject(rowFrame, "OptionsFrame")
	if container == nil then
		warn(`The settings row "{rowFrame.Name}" has no OptionsFrame, so "{key}" cannot be shown.`)
		return
	end

	const setter = context.bindDropdown(container, declaration.options, function(selected)
		SettingsController.setCustom(key, declaration.kind, selected)
	end)
	if setter == nil then
		warn(
			`The OptionsFrame in "{rowFrame.Name}" could not be bound, so "{key}" cannot be shown.`
		)
		return
	end

	appliers[key] = function(settings)
		setter(CustomSettings.choice(settings, key))
	end
end

const function bindNumber(
	context: MenuTypes.BindContext,
	key: string,
	declaration: ConfigTypes.CustomNumber,
	rowFrame: Frame
): ()
	const label = Instances.findLabel(rowFrame, "ValueLabel")
	const setter = context.bindSlider(
		rowFrame,
		{
			min = declaration.min,
			max = declaration.max,
			increment = declaration.increment,
			defaultValue = declaration.default,
		},
		label,
		formatValue,
		function(value)
			SettingsController.setCustom(key, declaration.kind, value)
		end
	)
	if setter == nil then
		warn(
			`The settings row "{rowFrame.Name}" has no SliderFrame with a Thumb and a Fill, so `
				.. `"{key}" cannot be shown.`
		)
		return
	end

	appliers[key] = function(settings)
		setter(CustomSettings.number(settings, key))
	end
end

const function bindKey(
	context: MenuTypes.BindContext,
	key: string,
	declaration: ConfigTypes.CustomKey,
	rowFrame: Frame
): ()
	const button = Instances.findTextButton(rowFrame, "KeybindButton")
	const label = Instances.findLabel(button, "KeybindLabel")
	if button == nil or label == nil then
		warn(
			`The settings row "{rowFrame.Name}" has no KeybindButton with a KeybindLabel, so `
				.. `"{key}" cannot be shown.`
		)
		return
	end

	local bound = declaration.default
	local capturing = false

	const function show(): ()
		label.Text = if bound == "None" or bound == ""
			then MessagesConfig.settingsMenu.unbound or "None"
			else bound
	end

	const function stop(): ()
		if capturing then
			capturing = false
			InputActions.setCapturing(false)
			show()
		end
	end

	context.ownConnection(button.Activated:Connect(function()
		if capturing or InputActions.isCapturing() then
			return
		end
		capturing = true
		InputActions.setCapturing(true)
		label.Text = MessagesConfig.settingsMenu.waitingForKey
	end))

	context.ownConnection(UserInputService.InputBegan:Connect(function(input)
		if not capturing or input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		if input.KeyCode ~= Enum.KeyCode.Escape then
			bound = input.KeyCode.Name
			SettingsController.setCustom(key, declaration.kind, bound)
		end
		stop()
	end))

	context.ownConnection(context.settingsMenu:GetPropertyChangedSignal("Visible"):Connect(stop))
	context.ownConnection(button.Destroying:Connect(stop))

	const function choose(name: string): ()
		stop()
		MenuUI.playClick()
		bound = name
		SettingsController.setCustom(key, declaration.kind, bound)
		show()
	end
	const resetButton = rowFrame:FindFirstChild("ResetButton")
	if resetButton ~= nil and resetButton:IsA("GuiButton") then
		context.ownConnection(resetButton.Activated:Connect(function()
			choose(declaration.default)
		end))
	end
	const clearButton = rowFrame:FindFirstChild("ClearButton")
	if clearButton ~= nil and clearButton:IsA("GuiButton") then
		context.ownConnection(clearButton.Activated:Connect(function()
			choose("None")
		end))
	end

	show()
	appliers[key] = function(settings)
		bound = CustomSettings.key(settings, key)
		if not capturing then
			show()
		end
	end
end

function CustomSettingsRows.setup(context: MenuTypes.BindContext): ()
	const settingsMenu = context.settingsMenu

	for _, key in CustomSettings.keys() do
		const declaration = CustomSettings.declaration(key)
		if declaration == nil then
			continue
		end

		const frameName = declaration.frame or key
		const rowFrame = authoredRow(settingsMenu, frameName)
			or cloneRow(settingsMenu, key, declaration)
		if rowFrame == nil then
			continue
		end

		if declaration.kind == "toggle" then
			bindToggle(context, key, declaration, rowFrame)
		elseif declaration.kind == "choice" then
			bindChoice(context, key, declaration, rowFrame)
		elseif declaration.kind == "key" then
			bindKey(context, key, declaration, rowFrame)
		else
			bindNumber(context, key, declaration, rowFrame)
		end
	end
end

function CustomSettingsRows.applySettings(settings: Settings): ()
	for _, applier in appliers do
		applier(settings)
	end
end

function CustomSettingsRows.destroy(): ()
	table.clear(appliers)
	for _, row in cloned do
		row:Destroy()
	end
	table.clear(cloned)
end

return CustomSettingsRows
