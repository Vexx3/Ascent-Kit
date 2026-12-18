const UserInputService = game:GetService("UserInputService")

const ConfigTypes = require("@Shared/ConfigTypes")
const Confirmations = require("@Client/Settings/Confirmations")
const EditUILayoutController = require("@Client/EditUILayout/EditUILayoutController")
const Formatting = require("@Shared/Formatting")
const Framework = require("@Client/ClientObjects/Framework")
const InputActions = require("@Client/Settings/InputActions")
const Instances = require("@Shared/Instances")
const MenuTypes = require("@Client/Settings/Menu/MenuTypes")
const MenuUI = require("@Client/UI/Components/MenuUI")
const MessagesConfig = require("@Config/Messages")
const MobileDPad = require("@Client/Settings/MobileDPad")
const Notification = require("@Client/UI/Components/Notification")
const ProjectConfig = require("@Config/Project")
const PromptDialog = require("@Client/UI/Components/PromptDialog")
const Schema = require("@Shared/Settings/Schema")
const SettingsConfig = require("@Config/Settings")
const SettingsController = require("@Client/Settings/Menu/SettingsController")
const Tooltip = require("@Client/UI/Components/Tooltip")

type Binding = Enum.KeyCode | Enum.UserInputType
type KeybindAction = ConfigTypes.KeybindAction
type Platform = InputActions.Platform
type ButtonConfig = {
	name: string,
	allowUserInputType: boolean?,
	controller: boolean?,
	getBinding: (Platform?) -> Binding?,
	getDefault: (Platform?) -> Binding?,
	setBinding: (Binding, Platform?) -> boolean,
	onUpdate: (string, Platform?) -> (),
}
type BoundRow = {
	title: string,
	refresh: () -> (),
	binding: (Platform?) -> Binding?,
	reset: (Platform?) -> (),
	clear: (Platform?) -> (),
}
type ActionRow = {
	row: string,
	action: InputActions.ActionName,
	setting: KeybindAction,
	controllerSetting: KeybindAction?,
	checkpointOnly: boolean?,
}
type KeybindRow = {
	controlsFrame: Instance,
	row: Frame,
	button: TextButton,
	label: TextLabel,
}
type Tooltip = Tooltip.Tooltip

const flipBinds = Framework.flipBinds

const CANCEL_KEYS = {
	[Enum.KeyCode.Escape] = true,
	[Enum.KeyCode.ButtonSelect] = true,
}

const MOUSE_INPUT_TYPES = {
	[Enum.UserInputType.MouseButton1] = true,
	[Enum.UserInputType.MouseButton2] = true,
	[Enum.UserInputType.MouseButton3] = true,
}
const UNKNOWN_KEY_CODE_VALUE = 0

const ACTION_ROWS: { ActionRow } = {
	{
		row = "QuickRestart",
		action = "QuickRestart",
		setting = "quickRestart",
		controllerSetting = "quickRestartController",
	},
	{
		row = "Place",
		action = "AllJumpsPlace",
		setting = "allJumpsPlace",
		controllerSetting = "allJumpsPlaceController",
		checkpointOnly = true,
	},
	{
		row = "Remove",
		action = "AllJumpsRemove",
		setting = "allJumpsRemove",
		controllerSetting = "allJumpsRemoveController",
		checkpointOnly = true,
	},
	{
		row = "Teleport",
		action = "AllJumpsTeleport",
		setting = "allJumpsTeleport",
		controllerSetting = "allJumpsTeleportController",
		checkpointOnly = true,
	},
	{ row = "FPSIncrease", action = "FpsIncrease", setting = "fpsIncrease" },
	{ row = "FPSDecrease", action = "FpsDecrease", setting = "fpsDecrease" },
	{ row = "Menu", action = "ToggleMenu", setting = "menu" },
	{ row = "Spectate", action = "ToggleSpectate", setting = "spectate" },
	{ row = "Checkpoints", action = "ToggleCheckpoints", setting = "checkpoints" },
	{ row = "ResetObjects", action = "ResetObjects", setting = "resetObjects" },
	{
		row = "SpectatePrevious",
		action = "SpectatePrevious",
		setting = "spectatePrevious",
		controllerSetting = "spectatePreviousController",
	},
	{
		row = "SpectateNext",
		action = "SpectateNext",
		setting = "spectateNext",
		controllerSetting = "spectateNextController",
	},
}

const function getCurrentPlatform(): Platform?
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		return "Controller"
	end
	if UserInputService.KeyboardEnabled or UserInputService.MouseEnabled then
		return "Keyboard"
	end
	if UserInputService.GamepadEnabled then
		return "Controller"
	end
	return nil
end

const function getInputPlatform(input: InputObject): Platform?
	if InputActions.isGamepad(input.UserInputType) then
		return "Controller"
	end
	if
		input.UserInputType == Enum.UserInputType.Keyboard
		or MOUSE_INPUT_TYPES[input.UserInputType] == true
	then
		return "Keyboard"
	end
	return getCurrentPlatform()
end

const function captureBinding(input: InputObject, allowUserInputType: boolean?): (Binding?, boolean)
	if CANCEL_KEYS[input.KeyCode] then
		return nil, true
	end
	if input.KeyCode.Value ~= UNKNOWN_KEY_CODE_VALUE then
		return input.KeyCode, false
	end
	if allowUserInputType == true and MOUSE_INPUT_TYPES[input.UserInputType] == true then
		return input.UserInputType, false
	end
	return nil, false
end

const function describe(binding: Binding): string
	if binding == Enum.KeyCode.None then
		return MessagesConfig.settingsMenu.unbound or binding.Name
	end
	return binding.Name
end

const function configBinding(name: string?): Binding?
	if name == nil or name == "" then
		return nil
	end
	return Enum.KeyCode:FromName(name) or Enum.UserInputType:FromName(name)
end

const function getSavedBinding(rawBinds: unknown, key: string): Binding?
	if type(rawBinds) ~= "table" then
		return nil
	end
	const rawName = (rawBinds :: { [string]: unknown })[key]
	return if type(rawName) == "string" then configBinding(rawName) else nil
end

const function resolveKeybindRow(settingsMenu: Frame, name: string): KeybindRow?
	const controlsFrame = settingsMenu:FindFirstChild("ControlsFrame", true)
	const row = if controlsFrame == nil then nil else controlsFrame:FindFirstChild(name, true)
	if controlsFrame == nil or row == nil or not row:IsA("Frame") then
		return nil
	end

	const button = row:FindFirstChild("KeybindButton")
	const label = if button == nil then nil else button:FindFirstChild("KeybindLabel")
	if
		button == nil
		or not button:IsA("TextButton")
		or label == nil
		or not label:IsA("TextLabel")
	then
		return nil
	end

	return { controlsFrame = controlsFrame, row = row, button = button, label = label }
end

const function hintFor(rowName: string, isEmote: boolean?): string?
	const hints = MessagesConfig.settingsMenu.controlHints
	if hints == nil then
		return nil
	end
	return hints[rowName] or if isEmote then hints.emote else nil
end

const function bindHint(
	context: MenuTypes.BindContext,
	tooltip: Tooltip?,
	target: Instance?,
	text: () -> string?,
	leaving: (() -> string?)?
): ()
	if tooltip == nil or target == nil or not target:IsA("GuiObject") then
		return
	end
	context.ownConnection(target.MouseEnter:Connect(function()
		const shown = text()
		if shown ~= nil and shown ~= "" then
			tooltip.show(shown)
		end
	end))
	context.ownConnection(target.MouseLeave:Connect(function()
		const back = if leaving ~= nil then leaving() else nil
		if back ~= nil and back ~= "" then
			tooltip.show(back)
		else
			tooltip.hide()
		end
	end))
end

const function bindRowVisibility(
	context: MenuTypes.BindContext,
	row: Frame,
	config: ButtonConfig
): ()
	const function updateVisibility(): ()
		row.Visible = UserInputService.KeyboardEnabled
			or UserInputService.MouseEnabled
			or (config.controller == true and UserInputService.GamepadEnabled)
	end
	updateVisibility()
	for _, property in
		{
			"PreferredInput",
			"KeyboardEnabled",
			"MouseEnabled",
			"GamepadEnabled",
		}
	do
		context.ownConnection(
			UserInputService:GetPropertyChangedSignal(property):Connect(updateVisibility)
		)
	end
end

const function bindResetAndClear(
	context: MenuTypes.BindContext,
	row: Frame,
	config: ButtonConfig,
	handle: BoundRow,
	onBound: (BoundRow, Binding, Platform?) -> (),
	cancelCapture: () -> (),
	tooltip: Tooltip?,
	isEmote: boolean?
): ()
	const resetButton = Instances.findButton(row, "ResetButton")
	if resetButton ~= nil then
		context.ownConnection(resetButton.Activated:Connect(function()
			cancelCapture()
			MenuUI.playClick()
			const platform: Platform? = getCurrentPlatform()
			handle.reset(platform)
			const binding = config.getBinding(platform)
			if binding ~= nil then
				onBound(handle, binding, platform)
			end
		end))
	end
	const clearButton = Instances.findButton(row, "ClearButton")
	if clearButton ~= nil then
		context.ownConnection(clearButton.Activated:Connect(function()
			cancelCapture()
			MenuUI.playClick()
			handle.clear(getCurrentPlatform())
		end))
	end

	const function rowHint(): string?
		return hintFor(config.name, isEmote)
	end
	bindHint(context, tooltip, row, rowHint)
	bindHint(context, tooltip, resetButton, function()
		const template = MessagesConfig.settingsMenu.resetKeyHint
		const default = config.getDefault(getCurrentPlatform())
		if template == nil or default == nil or default == Enum.KeyCode.None then
			return nil
		end
		return Formatting.fill(template, { Key = describe(default) })
	end, rowHint)
	bindHint(context, tooltip, clearButton, function()
		return MessagesConfig.settingsMenu.clearKeyHint
	end, rowHint)
end

const function setupKeybindButton(
	config: ButtonConfig,
	context: MenuTypes.BindContext,
	onBound: (BoundRow, Binding, Platform?) -> (),
	tooltip: Tooltip?,
	isEmote: boolean?
): BoundRow?
	const parts = resolveKeybindRow(context.settingsMenu, config.name)
	if parts == nil then
		return nil
	end
	const controlsFrame, row, button, label =
		parts.controlsFrame, parts.row, parts.button, parts.label
	const titleLabel = row:FindFirstChild("SettingsName")
	const title = if titleLabel ~= nil and titleLabel:IsA("TextLabel")
		then titleLabel.Text
		else config.name

	local editing = false
	local releaseInput: InputObject? = nil
	const icon = Instances.findImage(button, "KeybindIcon")
	const function showIcon(image: string): ()
		if icon ~= nil then
			icon.Image = image
			icon.Visible = image ~= ""
		end
	end
	const function refreshDisplay(): ()
		const binding = config.getBinding(getCurrentPlatform())
		if binding == nil then
			return
		end
		const image = if icon ~= nil
				and binding.EnumType == Enum.KeyCode
				and InputActions.isGamepadKey(binding :: Enum.KeyCode)
			then UserInputService:GetImageForKeyCode(binding :: Enum.KeyCode)
			else ""
		showIcon(image)
		label.Text = if image ~= "" then "" else describe(binding)
	end

	const function apply(binding: Binding, platform: Platform?): boolean
		if not config.setBinding(binding, platform) then
			return false
		end
		config.onUpdate(binding.Name, platform)
		refreshDisplay()
		return true
	end
	const handle: BoundRow = {
		title = title,
		refresh = refreshDisplay,
		binding = config.getBinding,
		reset = function(platform: Platform?)
			apply(config.getDefault(platform) or Enum.KeyCode.None, platform)
		end,
		clear = function(platform: Platform?)
			apply(Enum.KeyCode.None, platform)
		end,
	}

	bindRowVisibility(context, row, config)
	refreshDisplay()
	context.ownConnection(
		UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshDisplay)
	)

	context.ownConnection(UserInputService.InputBegan:Connect(function(input, processed)
		if not editing then
			return
		end
		if processed and MOUSE_INPUT_TYPES[input.UserInputType] == true then
			return
		end

		const platform: Platform? = getInputPlatform(input)
		const binding, cancelled = captureBinding(input, config.allowUserInputType)
		if cancelled then
			editing = false
			releaseInput = input
			refreshDisplay()
			return
		end
		if binding == nil or not apply(binding, platform) then
			return
		end

		editing = false
		releaseInput = input
		onBound(handle, binding, platform)
	end))
	context.ownConnection(UserInputService.InputEnded:Connect(function(input)
		if input == releaseInput then
			releaseInput = nil
			InputActions.setCapturing(false)
		end
	end))
	const function cancelCapture(): ()
		if editing or releaseInput ~= nil then
			editing = false
			releaseInput = nil
			InputActions.setCapturing(false)
			refreshDisplay()
		end
	end
	if controlsFrame:IsA("GuiObject") then
		context.ownConnection(
			controlsFrame:GetPropertyChangedSignal("Visible"):Connect(cancelCapture)
		)
	end
	context.ownConnection(
		context.settingsMenu:GetPropertyChangedSignal("Visible"):Connect(cancelCapture)
	)
	context.ownConnection(button.Destroying:Connect(cancelCapture))

	context.ownConnection(button.Activated:Connect(function()
		if InputActions.isCapturing() or not row.Visible then
			return
		end
		showIcon("")
		label.Text = if getCurrentPlatform() == "Controller"
			then MessagesConfig.settingsMenu.waitingForButton
			else MessagesConfig.settingsMenu.waitingForKey
		editing = true
		InputActions.setCapturing(true)
	end))

	bindResetAndClear(context, row, config, handle, onBound, cancelCapture, tooltip, isEmote)
	return handle
end

const function emoteRowName(emote: string): string
	return string.upper(string.sub(emote, 1, 1)) .. string.sub(emote, 2)
end

const function emoteButton(emote: string): ButtonConfig
	return {
		name = emoteRowName(emote),
		getBinding = function(_platform: Platform?)
			return InputActions.getEmoteKey(emote)
		end,
		getDefault = function(_platform: Platform?)
			return InputActions.getDefaultEmoteKey(emote)
		end,
		setBinding = function(binding: Binding, _platform: Platform?)
			if binding.EnumType ~= Enum.KeyCode then
				return false
			end
			return InputActions.setEmoteKey(emote, binding.Name)
		end,
		onUpdate = function(inputName: string, _platform: Platform?)
			SettingsController.setEmoteKeybind(emote, inputName)
		end,
	}
end

const function actionButton(entry: ActionRow): ButtonConfig
	const controllerSetting: KeybindAction? = entry.controllerSetting
	const function platformFor(platform: Platform?): Platform
		return if platform == "Controller" and controllerSetting ~= nil
			then "Controller"
			else "Keyboard"
	end
	return {
		name = entry.row,
		controller = controllerSetting ~= nil,
		getBinding = function(platform: Platform?)
			return InputActions.getKey(entry.action, platformFor(platform))
		end,
		getDefault = function(platform: Platform?)
			return InputActions.getDefaultKey(entry.action, platformFor(platform))
		end,
		setBinding = function(binding: Binding, platform: Platform?)
			if binding.EnumType ~= Enum.KeyCode then
				return false
			end
			return InputActions.setKey(entry.action, binding.Name, platformFor(platform))
		end,
		onUpdate = function(inputName: string, platform: Platform?)
			if controllerSetting ~= nil and platformFor(platform) == "Controller" then
				SettingsController.setKeybind(controllerSetting, inputName)
			else
				SettingsController.setKeybind(entry.setting, inputName)
			end
		end,
	}
end

const function cornerFlipButton(): ButtonConfig
	return {
		name = "CornerFlip",
		allowUserInputType = true,
		controller = true,
		getBinding = function(platform: Platform?)
			return if platform == nil then nil else flipBinds[platform]
		end,
		getDefault = function(platform: Platform?)
			if platform == "Keyboard" then
				return configBinding(SettingsConfig.keybinds.cornerFlipKeyboard)
			elseif platform == "Controller" then
				return configBinding(SettingsConfig.keybinds.cornerFlipController)
			end
			return nil
		end,
		setBinding = function(binding: Binding, platform: Platform?)
			if platform == nil then
				return false
			end
			flipBinds[platform] = binding
			return true
		end,
		onUpdate = function(inputName: string, platform: Platform?)
			if platform == "Keyboard" then
				SettingsController.setKeybind("cornerFlipKeyboard", inputName)
			elseif platform == "Controller" then
				SettingsController.setKeybind("cornerFlipController", inputName)
			end
		end,
	}
end

const function applySavedKeys(rawBinds: unknown): ()
	const cornerFlipKeyboard = getSavedBinding(rawBinds, "cornerFlipKeyboard")
	const cornerFlipController = getSavedBinding(rawBinds, "cornerFlipController")
	if cornerFlipKeyboard ~= nil then
		flipBinds.Keyboard = cornerFlipKeyboard
	end
	if cornerFlipController ~= nil then
		flipBinds.Controller = cornerFlipController
	end

	for _, entry in ACTION_ROWS do
		if
			entry.checkpointOnly
			and not (ProjectConfig.allJumpsEnabled or ProjectConfig.practiceEnabled)
		then
			continue
		end
		const binding = getSavedBinding(rawBinds, entry.setting)
		if binding ~= nil and binding.EnumType == Enum.KeyCode then
			InputActions.setKey(entry.action, binding.Name)
		end
		const button = if entry.controllerSetting ~= nil
			then getSavedBinding(rawBinds, entry.controllerSetting)
			else nil
		if button ~= nil and button.EnumType == Enum.KeyCode then
			InputActions.setKey(entry.action, button.Name, "Controller")
		end
	end

	const savedEmotes = if type(rawBinds) == "table"
		then (rawBinds :: { [string]: unknown }).emotes
		else nil
	if type(savedEmotes) ~= "table" then
		return
	end
	for _, emote in ProjectConfig.emotes do
		const binding = getSavedBinding(savedEmotes, emote)
		if binding ~= nil and binding.EnumType == Enum.KeyCode then
			InputActions.setEmoteKey(emote, binding.Name)
		end
	end
end

const function bindResetAll(
	context: MenuTypes.BindContext,
	controlsFrame: Instance?,
	rows: { BoundRow },
	tooltip: Tooltip?
): ()
	const resetRow = Instances.findGuiObject(controlsFrame, "ResetKeybinds", true)
	bindHint(context, tooltip, resetRow, function()
		return hintFor("ResetKeybinds")
	end)
	const resetAll = Instances.findButton(resetRow, "Button")
	if resetRow == nil or resetAll == nil then
		return
	end
	const function updateVisibility(): ()
		resetRow.Visible = UserInputService.KeyboardEnabled
			or UserInputService.MouseEnabled
			or UserInputService.GamepadEnabled
	end
	updateVisibility()
	context.ownConnection(
		UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateVisibility)
	)
	context.ownConnection(resetAll.Activated:Connect(function()
		MenuUI.playClick()
		const platform: Platform? = getCurrentPlatform()
		for _, row in rows do
			row.reset(platform)
		end
	end))
end

const function setupControls(context: MenuTypes.BindContext): ()
	const rows: { BoundRow } = {}
	-- Two actions may share a key, and both run. The player is only told, so a
	-- shared key is never an accident.
	const function takeKey(owner: BoundRow, binding: Binding, platform: Platform?): ()
		if binding == Enum.KeyCode.None then
			return
		end
		const shared = MessagesConfig.settingsMenu.keybindShared
		if shared == nil or shared == "" then
			return
		end
		for _, other in rows do
			const held: Binding? = other.binding(platform)
			if other == owner or held == nil or held.Name ~= binding.Name then
				continue
			end
			Notification.show(Formatting.fill(shared, { Key = binding.Name, Action = other.title }))
		end
	end
	const function track(row: BoundRow?): ()
		if row ~= nil then
			table.insert(rows, row)
		end
	end
	const hover = Instances.findLabel(context.settingsMenu, "ControlsHover", true)
	const tooltip = if hover ~= nil then Tooltip.new(hover) else nil
	if tooltip ~= nil then
		context.ownCleanup(tooltip.destroy)
		context.ownConnection(
			context.settingsMenu:GetPropertyChangedSignal("Visible"):Connect(tooltip.hide)
		)
	end

	track(setupKeybindButton(cornerFlipButton(), context, takeKey, tooltip))
	const controlsFrame = context.settingsMenu:FindFirstChild("ControlsFrame", true)
	for _, entry in ACTION_ROWS do
		if
			entry.checkpointOnly
			and not (ProjectConfig.allJumpsEnabled or ProjectConfig.practiceEnabled)
		then
			const row = if controlsFrame ~= nil
				then controlsFrame:FindFirstChild(entry.row, true)
				else nil
			if row ~= nil then
				row:Destroy()
			end
			continue
		end
		track(setupKeybindButton(actionButton(entry), context, takeKey, tooltip))
	end

	for _, emote in ProjectConfig.emotes do
		track(setupKeybindButton(emoteButton(emote), context, takeKey, tooltip, true))
	end

	bindResetAll(context, controlsFrame, rows, tooltip)
	context.register("keybinds", function(rawBinds: unknown)
		applySavedKeys(rawBinds)
		for _, row in rows do
			row.refresh()
		end
	end)
end

const function resetLayout(): ()
	const confirmations = MessagesConfig.confirmations
	const question = if confirmations ~= nil then confirmations.resetLayout else nil
	if confirmations == nil or question == nil or not Confirmations.enabled() then
		EditUILayoutController.reset()
		return
	end
	const asked = PromptDialog.show({
		title = question.title,
		body = question.body,
		confirm = question.confirm,
		cancel = confirmations.cancel,
		danger = true,
		onAnswer = function(confirmed)
			if confirmed then
				EditUILayoutController.reset()
			end
		end,
	})
	if not asked then
		EditUILayoutController.reset()
	end
end

const function setupLayoutButtons(context: MenuTypes.BindContext): ()
	const rows: { { frame: string, run: () -> () } } = {
		{ frame = "EditUILayout", run = EditUILayoutController.open },
		{ frame = "ResetUILayout", run = resetLayout },
	}

	for _, row in rows do
		const settingFrame = context.settingsMenu:FindFirstChild(row.frame, true)
		if settingFrame == nil or not settingFrame:IsA("Frame") then
			continue
		end

		const function updateVisibility(): ()
			settingFrame.Visible = UserInputService.PreferredInput ~= Enum.PreferredInput.Gamepad
		end
		updateVisibility()
		context.ownConnection(
			UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateVisibility)
		)

		const button = settingFrame:FindFirstChild("Button")
		if button ~= nil and button:IsA("TextButton") then
			context.ownConnection(button.Activated:Connect(function()
				row.run()
			end))
		end
	end
end

const Controls: { MenuTypes.SettingDef } = {
	{ type = "custom", setup = setupControls },
	{ type = "custom", setup = setupLayoutButtons },
	{
		type = "choice",
		frame = "MobileDPad",
		key = "mobileDPad",
		mobileOnly = true,
		options = Schema.mobileDPadModes,
		onSelected = function(value)
			MobileDPad.apply(value :: ConfigTypes.MobileDPadMode)
		end,
	},
}

return Controls
