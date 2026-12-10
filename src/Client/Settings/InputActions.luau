const ContextActionService = game:GetService("ContextActionService")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const UserInputService = game:GetService("UserInputService")

const Instances = require("@Shared/Instances")
const ProjectConfig = require("@Config/Project")
const SettingsConfig = require("@Config/Settings")
const Trove = require("@Packages/trove")

export type ActionName =
	"QuickRestart"
	| "AllJumpsPlace"
	| "AllJumpsRemove"
	| "AllJumpsTeleport"
	| "FpsIncrease"
	| "FpsDecrease"
	| "ToggleMenu"
	| "ToggleSpectate"
	| "ToggleCheckpoints"
	| "ResetObjects"
	| "SpectatePrevious"
	| "SpectateNext"

export type Platform = "Keyboard" | "Controller"

type ConfiguredKey = { action: string, key: string }

const DEFAULT_KEY_BY_ACTION: { [ActionName]: string? } = {
	QuickRestart = SettingsConfig.keybinds.quickRestart,
	AllJumpsPlace = SettingsConfig.keybinds.allJumpsPlace,
	AllJumpsRemove = SettingsConfig.keybinds.allJumpsRemove,
	AllJumpsTeleport = SettingsConfig.keybinds.allJumpsTeleport,
	FpsIncrease = SettingsConfig.keybinds.fpsIncrease,
	FpsDecrease = SettingsConfig.keybinds.fpsDecrease,
	ToggleMenu = SettingsConfig.keybinds.menu,
	ToggleSpectate = SettingsConfig.keybinds.spectate,
	ToggleCheckpoints = SettingsConfig.keybinds.checkpoints,
	ResetObjects = SettingsConfig.keybinds.resetObjects,
	SpectatePrevious = SettingsConfig.keybinds.spectatePrevious,
	SpectateNext = SettingsConfig.keybinds.spectateNext,
}

const CONTROLLER_ACTIONS: { ActionName } = {
	"QuickRestart",
	"AllJumpsPlace",
	"AllJumpsRemove",
	"AllJumpsTeleport",
	"SpectatePrevious",
	"SpectateNext",
}
const DEFAULT_BUTTON_BY_ACTION: { [string]: string? } = {
	QuickRestart = SettingsConfig.keybinds.quickRestartController,
	AllJumpsPlace = SettingsConfig.keybinds.allJumpsPlaceController,
	AllJumpsRemove = SettingsConfig.keybinds.allJumpsRemoveController,
	AllJumpsTeleport = SettingsConfig.keybinds.allJumpsTeleportController,
	SpectatePrevious = SettingsConfig.keybinds.spectatePreviousController,
	SpectateNext = SettingsConfig.keybinds.spectateNextController,
}

const SPECTATE_ACTIONS: { ActionName } = { "SpectatePrevious", "SpectateNext" }

const EMOTE_ACTION_PREFIX = "Emote_"

const MOVEMENT_BLOCK_PRIORITY = Enum.ContextActionPriority.High.Value + 1000
-- The engine accepts PlayerActions here, although its binding types omit them.
const MOVEMENT_ACTIONS = (
	{
		Enum.PlayerActions.CharacterForward,
		Enum.PlayerActions.CharacterBackward,
		Enum.PlayerActions.CharacterLeft,
		Enum.PlayerActions.CharacterRight,
		Enum.PlayerActions.CharacterJump,
	} :: unknown
) :: { Enum.KeyCode }

local context: InputContext?
local spectateContext: InputContext?
local spectating = false
local capturing = false
const actions: { [string]: InputAction? } = {}
const bindings: { [string]: InputBinding? } = {}
const buttons: { [string]: InputBinding? } = {}

const function waitForClassAsync(parent: Instance, name: string, className: string): Instance
	const child = Instances.waitForChildAsync(parent, name)
	if child.ClassName ~= className then
		error(`{child:GetFullName()} must be a {className}`)
	end
	return child
end

const function registerActionAsync(inputContext: InputContext, actionName: ActionName): ()
	const action = (
		waitForClassAsync(inputContext, actionName, "InputAction") :: unknown
	) :: InputAction
	const binding = (
		waitForClassAsync(action, "Keyboard", "InputBinding") :: unknown
	) :: InputBinding
	actions[actionName] = action
	bindings[actionName] = binding

	if table.find(CONTROLLER_ACTIONS, actionName) ~= nil then
		const button = (
			waitForClassAsync(action, "Gamepad", "InputBinding") :: unknown
		) :: InputBinding
		buttons[actionName] = button
		const defaultButton = DEFAULT_BUTTON_BY_ACTION[actionName]
		const buttonCode = if defaultButton ~= nil and defaultButton ~= ""
			then Enum.KeyCode:FromName(defaultButton)
			else nil
		if buttonCode ~= nil then
			button.KeyCode = buttonCode
		elseif defaultButton ~= nil and defaultButton ~= "" then
			warn(
				`Config > Settings.keybinds names "{defaultButton}" for {actionName} on a controller, `
					.. "which is not a button."
			)
		end
	end

	const defaultKey = DEFAULT_KEY_BY_ACTION[actionName]
	if defaultKey == nil or defaultKey == "" then
		return
	end
	const keyCode = Enum.KeyCode:FromName(defaultKey)
	if keyCode == nil then
		warn(
			`Config > Settings.keybinds names "{defaultKey}" for {actionName}, which is not a key.`
		)
		return
	end
	binding.KeyCode = keyCode
end

const function registerEmoteActions(inputContext: InputContext): ()
	for _, emote in ProjectConfig.emotes do
		const name = EMOTE_ACTION_PREFIX .. emote
		if actions[name] ~= nil then
			continue
		end

		const action = inputContext:FindFirstChild(name)
		const binding = if action ~= nil then action:FindFirstChild("Keyboard") else nil
		if action == nil or not action:IsA("InputAction") or binding == nil then
			warn(
				`Config > Project.emotes names "{emote}", which has no action. Add an `
					.. `InputAction named "{name}" with a Keyboard InputBinding under `
					.. `ReplicatedStorage > AscentInputs > Gameplay.`
			)
			continue
		end
		actions[name] = action :: InputAction
		bindings[name] = binding :: InputBinding

		const defaultKey = SettingsConfig.keybinds.emotes[emote]
		if defaultKey == nil then
			continue
		end
		const keyCode = Enum.KeyCode:FromName(defaultKey)
		if keyCode == nil then
			warn(
				`Config > Settings.keybinds.emotes names "{defaultKey}" for {emote}, which is not a key.`
			)
			continue
		end
		(binding :: InputBinding).KeyCode = keyCode
	end
end

const function warnAboutSharedKeys(): ()
	const actionByKey: { [string]: string } = {}
	const configuredKeys: { ConfiguredKey } = {
		{ action = "CornerFlip", key = SettingsConfig.keybinds.cornerFlipKeyboard },
		{
			action = "CornerFlip on a controller",
			key = SettingsConfig.keybinds.cornerFlipController,
		},
	}
	for actionName, key in DEFAULT_KEY_BY_ACTION do
		if key ~= nil and key ~= "" and table.find(SPECTATE_ACTIONS, actionName) == nil then
			table.insert(configuredKeys, { action = actionName, key = key })
		end
	end
	for _, actionName in CONTROLLER_ACTIONS do
		const button = DEFAULT_BUTTON_BY_ACTION[actionName]
		if button ~= nil and button ~= "" and table.find(SPECTATE_ACTIONS, actionName) == nil then
			table.insert(configuredKeys, { action = `{actionName} on a controller`, key = button })
		end
	end
	for _, emote in ProjectConfig.emotes do
		const key = SettingsConfig.keybinds.emotes[emote]
		if key ~= nil then
			table.insert(configuredKeys, { action = emote, key = key })
		end
	end
	table.sort(configuredKeys, function(left: ConfiguredKey, right: ConfiguredKey): boolean
		return left.action < right.action
	end)

	for _, entry in configuredKeys do
		const owner = actionByKey[entry.key]
		if owner ~= nil then
			warn(
				`Config > Settings.keybinds gives {owner} and {entry.action} the same key ({entry.key}); both will fire.`
			)
		else
			actionByKey[entry.key] = entry.action
		end
	end
end

const InputActions = {}

function InputActions.startAsync(): ()
	if context ~= nil then
		return
	end

	const inputs = (
		waitForClassAsync(ReplicatedStorage, "AscentInputs", "Folder") :: unknown
	) :: Folder
	const gameplay = (
		waitForClassAsync(inputs, "Gameplay", "InputContext") :: unknown
	) :: InputContext
	context = gameplay
	registerActionAsync(gameplay, "QuickRestart")
	registerActionAsync(gameplay, "AllJumpsPlace")
	registerActionAsync(gameplay, "AllJumpsRemove")
	registerActionAsync(gameplay, "AllJumpsTeleport")
	registerActionAsync(gameplay, "FpsIncrease")
	registerActionAsync(gameplay, "FpsDecrease")
	registerActionAsync(gameplay, "ToggleMenu")
	registerActionAsync(gameplay, "ToggleSpectate")
	registerActionAsync(gameplay, "ToggleCheckpoints")
	registerActionAsync(gameplay, "ResetObjects")
	registerEmoteActions(gameplay)

	const spectate = (
		waitForClassAsync(inputs, "Spectate", "InputContext") :: unknown
	) :: InputContext
	spectateContext = spectate
	registerActionAsync(spectate, "SpectatePrevious")
	registerActionAsync(spectate, "SpectateNext")

	warnAboutSharedKeys()
	gameplay.Enabled = true
	spectate.Enabled = false
end

const function applyEnabled(): ()
	if context ~= nil then
		context.Enabled = not capturing
	end
	if spectateContext ~= nil then
		spectateContext.Enabled = spectating and not capturing
	end
end

function InputActions.isCapturing(): boolean
	return capturing
end

function InputActions.setCapturing(value: boolean): ()
	capturing = value
	applyEnabled()
end

function InputActions.setSpectating(value: boolean): ()
	spectating = value
	applyEnabled()
end

function InputActions.blockMovement(trove: Trove.Trove, actionName: string): ()
	ContextActionService:BindActionAtPriority(actionName, function()
		return Enum.ContextActionResult.Sink
	end, false, MOVEMENT_BLOCK_PRIORITY, table.unpack(MOVEMENT_ACTIONS))
	trove:Add(function()
		ContextActionService:UnbindAction(actionName)
	end)
end

function InputActions.get(actionName: ActionName): InputAction
	const action = actions[actionName]
	assert(action ~= nil, "Input actions must be started before use")
	return action
end

function InputActions.getKey(actionName: ActionName, platform: Platform?): Enum.KeyCode
	if platform == "Controller" then
		const button = buttons[actionName]
		return if button ~= nil then button.KeyCode else Enum.KeyCode.None
	end
	const binding = bindings[actionName]
	assert(binding ~= nil, "Input actions must be started before use")
	return binding.KeyCode
end

function InputActions.setKey(actionName: ActionName, keyName: string, platform: Platform?): boolean
	const binding = if platform == "Controller" then buttons[actionName] else bindings[actionName]
	if binding == nil then
		return false
	end
	if keyName == "" then
		binding.KeyCode = Enum.KeyCode.None
		return true
	end
	const keyCode = Enum.KeyCode:FromName(keyName)
	if keyCode == nil then
		return false
	end

	binding.KeyCode = keyCode
	return true
end

function InputActions.getDefaultKey(actionName: ActionName, platform: Platform?): Enum.KeyCode
	const name = if platform == "Controller"
		then DEFAULT_BUTTON_BY_ACTION[actionName]
		else DEFAULT_KEY_BY_ACTION[actionName]
	const keyCode = if name ~= nil and name ~= "" then Enum.KeyCode:FromName(name) else nil
	return keyCode or Enum.KeyCode.None
end

function InputActions.keyChanged(actionName: ActionName, platform: Platform?): RBXScriptSignal?
	if platform == "Controller" then
		const button = buttons[actionName]
		return if button ~= nil then button:GetPropertyChangedSignal("KeyCode") else nil
	end
	const binding = bindings[actionName]
	assert(binding ~= nil, "Input actions must be started before use")
	return binding:GetPropertyChangedSignal("KeyCode")
end

function InputActions.bindButton(
	actionName: ActionName,
	button: GuiButton,
	onSelected: (() -> ())?
): () -> ()
	const action = actions[actionName]
	assert(action ~= nil, "Input actions must be started before use")
	const binding = Instance.new("InputBinding")
	binding.Name = "Button"
	binding.UIButton = button
	binding.Parent = action
	const connection = button.Activated:Connect(function(input)
		const kind = input.UserInputType
		if
			onSelected == nil
			or kind == Enum.UserInputType.MouseButton1
			or kind == Enum.UserInputType.Touch
		then
			return
		end
		onSelected()
	end)
	return function()
		connection:Disconnect()
		binding:Destroy()
	end
end

function InputActions.isGamepadKey(key: Enum.KeyCode): boolean
	const name = key.Name
	return string.find(name, "Button", 1, true) == 1
		or string.find(name, "DPad", 1, true) == 1
		or string.find(name, "Thumbstick", 1, true) == 1
end

function InputActions.getEmote(emote: string): InputAction?
	return actions[EMOTE_ACTION_PREFIX .. emote]
end

function InputActions.getEmoteKey(emote: string): Enum.KeyCode?
	const binding = bindings[EMOTE_ACTION_PREFIX .. emote]
	return if binding ~= nil then binding.KeyCode else nil
end

function InputActions.getDefaultEmoteKey(emote: string): Enum.KeyCode
	const name = SettingsConfig.keybinds.emotes[emote]
	const keyCode = if name ~= nil then Enum.KeyCode:FromName(name) else nil
	return keyCode or Enum.KeyCode.None
end

function InputActions.setEmoteKey(emote: string, keyName: string): boolean
	const keyCode = Enum.KeyCode:FromName(keyName)
	const binding = bindings[EMOTE_ACTION_PREFIX .. emote]
	if keyCode == nil or binding == nil then
		return false
	end

	binding.KeyCode = keyCode
	return true
end

function InputActions.isGamepad(inputType: Enum.UserInputType): boolean
	return string.find(inputType.Name, "Gamepad", 1, true) == 1
end

function InputActions.isTouch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

function InputActions.isKeyboard(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
end

return InputActions
