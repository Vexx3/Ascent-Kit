const Players = game:GetService("Players")
const UserInputService = game:GetService("UserInputService")
const Workspace = game:GetService("Workspace")

const ConfigTypes = require("@Shared/ConfigTypes")
const Confirmations = require("@Client/Settings/Confirmations")
const FpsCap = require("@Client/Settings/FpsCap")
const Framework = require("@Client/ClientObjects/Framework")
const InputActions = require("@Client/Settings/InputActions")
const Instances = require("@Shared/Instances")
const InvisiblePlayers = require("@Client/Settings/InvisiblePlayers")
const MenuTypes = require("@Client/Settings/Menu/MenuTypes")
const MenuUI = require("@Client/UI/Components/MenuUI")
const MessagesConfig = require("@Config/Messages")
const ProjectConfig = require("@Config/Project")
const Schema = require("@Shared/Settings/Schema")
const Screens = require("@Client/UI/Screens")
const SettingsController = require("@Client/Settings/Menu/SettingsController")
const SettingsEffects = require("@Client/Settings/Menu/SettingsEffects")
const Tags = require("@Shared/Tags")
const Tooltip = require("@Client/UI/Components/Tooltip")

const GuiManager = Framework.GuiManager

const KEY_DISPLAY_ALL = 1000

const HEADING_EPSILON = 0.00001

const function panCamera(units: number): ()
	const camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end

	const look = camera.CFrame.LookVector
	const yaw = math.atan2(-look.X, -look.Z)
	const step = math.pi / 4
	const heading = yaw / step
	const target = if units > 0
		then math.floor(heading + HEADING_EPSILON) + 1
		else math.ceil(heading - HEADING_EPSILON) - 1
	const focusPosition = camera.Focus.Position
	const aroundFocus = CFrame.new(focusPosition)
		* CFrame.Angles(0, target * step - yaw, 0)
		* CFrame.new(-focusPosition)
	camera.CFrame = aroundFocus * camera.CFrame
end

const function playEmote(emote: string): ()
	const character = Players.LocalPlayer.Character
	const animateScript = if character ~= nil then character:FindFirstChild("Animate") else nil
	const play = if animateScript ~= nil then animateScript:FindFirstChild("PlayEmote") else nil
	if play ~= nil and play:IsA("BindableFunction") then
		play:Invoke(emote)
	end
end

const function bindEmoteKeys(context: MenuTypes.BindContext): ()
	for _, emote in ProjectConfig.emotes do
		const action = InputActions.getEmote(emote)
		if action == nil then
			continue
		end
		context.ownConnection(action.Pressed:Connect(function()
			if UserInputService:GetFocusedTextBox() == nil then
				playEmote(emote)
			end
		end))
	end
end

const function bindAlignmentArrows(context: MenuTypes.BindContext, alignmentFrame: GuiObject): ()
	const leftButton = Instances.findButton(alignmentFrame, "left")
	const rightButton = Instances.findButton(alignmentFrame, "right")
	if leftButton ~= nil then
		context.ownConnection(leftButton.Activated:Connect(function()
			panCamera(1)
		end))
	end
	if rightButton ~= nil then
		context.ownConnection(rightButton.Activated:Connect(function()
			panCamera(-1)
		end))
	end
end

const function bindEmotePicker(
	context: MenuTypes.BindContext,
	emoteFrame: GuiObject,
	emotes: { string }
): ()
	const emoteButton = Instances.findTextButton(emoteFrame, "emote")
	if emoteButton == nil or #emotes == 0 then
		return
	end
	local index = 1
	const function step(by: number): ()
		index = (index - 1 + by) % #emotes + 1
		emoteButton.Text = emotes[index]
	end

	step(0)
	context.ownConnection(emoteButton.Activated:Connect(function()
		playEmote(emotes[index])
	end))
	if const leftButton = Instances.findButton(emoteFrame, "left") then
		context.ownConnection(leftButton.Activated:Connect(function()
			step(-1)
		end))
	end
	if const rightButton = Instances.findButton(emoteFrame, "right") then
		context.ownConnection(rightButton.Activated:Connect(function()
			step(1)
		end))
	end
end

const function bindFrameToggle(
	context: MenuTypes.BindContext,
	rowName: string,
	key: ConfigTypes.SettingKey,
	frame: GuiObject?,
	touchOnly: boolean,
	hiddenWhile: GuiObject?
): ()
	const settingFrame = context.settingsMenu:FindFirstChild(rowName, true)
	if settingFrame == nil or not settingFrame:IsA("Frame") then
		return
	end

	const function isAllowedHere(): boolean
		return not touchOnly or InputActions.isTouch()
	end

	local wanted = false

	const function apply(enabled: boolean): ()
		wanted = enabled
		if frame ~= nil then
			frame.Visible = enabled
				and isAllowedHere()
				and not (hiddenWhile ~= nil and hiddenWhile.Visible)
		end
	end
	if hiddenWhile ~= nil then
		context.ownConnection(hiddenWhile:GetPropertyChangedSignal("Visible"):Connect(function()
			apply(wanted)
		end))
	end

	if touchOnly then
		const function updateForInput(): ()
			settingFrame.Visible = isAllowedHere()
			apply(wanted)
		end
		updateForInput()
		context.ownConnection(
			UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateForInput)
		)
	end

	const button = settingFrame:FindFirstChild("ToggleButton", true)
	if button == nil or not button:IsA("TextButton") then
		return
	end

	const setter = context.bindToggle(button, function(enabled)
		apply(enabled)
		SettingsController.set(key, enabled)
	end)
	if setter == nil then
		return
	end

	context.register(key, function(rawValue: unknown)
		if type(rawValue) ~= "boolean" then
			return
		end
		setter(rawValue)
		apply(rawValue)
	end)
end

const function setupUtilityFrames(context: MenuTypes.BindContext): ()
	bindEmoteKeys(context)

	const hud = Screens.find("HUD")
	const alignmentFrame = Instances.findGuiObject(hud, "AlignmentFrame", true)
	const emoteFrame = Instances.findGuiObject(hud, "EmoteFrame", true)
	if alignmentFrame ~= nil then
		bindAlignmentArrows(context, alignmentFrame)
	end
	if emoteFrame ~= nil then
		bindEmotePicker(context, emoteFrame, ProjectConfig.emotes)
	end

	const spectateFrame = Instances.findGuiObject(hud, "SpectateFrame", true)
	bindFrameToggle(
		context,
		"AlignmentButton",
		"alignmentButtons",
		alignmentFrame,
		true,
		spectateFrame
	)
	bindFrameToggle(context, "EmoteButton", "emoteButtons", emoteFrame, false)
end

const function setupAlignmentDot(context: MenuTypes.BindContext): ()
	const settingFrame = context.settingsMenu:FindFirstChild("AlignmentDot", true)
	if settingFrame == nil or not settingFrame:IsA("Frame") then
		return
	end

	const function updateVisibility(): ()
		settingFrame.Visible = InputActions.isTouch()
	end
	updateVisibility()
	context.ownConnection(
		UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateVisibility)
	)

	const button = settingFrame:FindFirstChild("ToggleButton")
	if button == nil or not button:IsA("TextButton") then
		return
	end

	const hud = Screens.find("HUD")
	const dotFrame = Instances.findGuiObject(hud, "dot")
	const effect = SettingsEffects.setupAlignmentDot(dotFrame)

	const setter = context.bindToggle(button, function(enabled)
		effect(enabled)
		SettingsController.set("alignmentDot", enabled)
	end)
	context.register("alignmentDot", function(rawValue: unknown)
		if setter == nil or type(rawValue) ~= "boolean" then
			return
		end
		setter(rawValue)
		effect(rawValue)
	end)
end

const function setupFpsCapSkips(context: MenuTypes.BindContext): ()
	const row = context.settingsMenu:FindFirstChild("FPSCap", true)
	const label = if row ~= nil then row:FindFirstChild("CurrentSelected", true) else nil
	const button = if row ~= nil then row:FindFirstChild("SkipButton", true) else nil
	if
		label == nil
		or not label:IsA("TextLabel")
		or button == nil
		or not button:IsA("GuiButton")
	then
		return
	end
	const hover = context.settingsMenu:FindFirstChild("FpsCapHover", true)
	const tooltip = if hover ~= nil and hover:IsA("TextLabel") then Tooltip.new(hover) else nil
	local skipped: { string } = {}

	const function isSkipped(): boolean
		return table.find(skipped, label.Text) ~= nil
	end
	const function showHint(): ()
		const menu = MessagesConfig.settingsMenu
		const text = if isSkipped() then menu.fpsCapSkippedHint else menu.fpsCapSkipHint
		if tooltip ~= nil and text ~= nil then
			tooltip.show(text)
		end
	end
	const function refresh(): ()
		Instances.setTag(label, Tags.skipped, isSkipped())
		Instances.setTag(button, Tags.on, isSkipped())
		button.Visible = Schema.allows(Schema.fpsCaps, label.Text)
	end

	context.register("fpsCapSkipped", function(value)
		skipped = if type(value) == "table" then Schema.fpsCapSkips(value :: { string }) else {}
		refresh()
	end)
	context.ownConnection(label:GetPropertyChangedSignal("Text"):Connect(refresh))
	context.ownConnection(button.Activated:Connect(function()
		const rate = label.Text
		if not Schema.allows(Schema.fpsCaps, rate) then
			return
		end
		MenuUI.playClick()
		if const index = table.find(skipped, rate) then
			table.remove(skipped, index)
		else
			table.insert(skipped, rate)
		end
		skipped = Schema.fpsCapSkips(skipped)
		refresh()
		FpsCap.setSkipped(skipped)
		SettingsController.set("fpsCapSkipped", table.clone(skipped))
		showHint()
	end))
	if tooltip ~= nil then
		context.ownCleanup(tooltip.destroy)
		context.ownConnection(
			context.settingsMenu:GetPropertyChangedSignal("Visible"):Connect(tooltip.hide)
		)
		context.ownConnection(button.MouseEnter:Connect(showHint))
		context.ownConnection(button.MouseLeave:Connect(function()
			tooltip.hide()
		end))
	end
end

const Gameplay: { MenuTypes.SettingDef } = {
	{
		type = "toggle",
		frame = "RestartonDeath",
		key = "restartOnDeath",
	},
	{
		type = "toggle",
		frame = "ConfirmActions",
		key = "confirmActions",
		onChanged = Confirmations.setEnabled,
	},
	{ type = "toggle", frame = "PhysicsFix", key = "highFPSPhysicsFix" },
	{
		type = "choice",
		frame = "FPSCap",
		key = "fpsCap",
		options = Schema.fpsCaps,
		onSelected = function(value)
			FpsCap.apply(value)
		end,
	},
	{ type = "custom", setup = setupFpsCapSkips },
	{
		type = "choice",
		frame = "LoadingBehavior",
		key = "towerLoadingBehavior",
		options = Schema.towerLoadingBehaviors,
	},
	{
		type = "choice",
		frame = "InvisiblePlayers",
		key = "invisiblePlayers",
		options = Schema.invisiblePlayerModes,
		onSelected = function(value)
			InvisiblePlayers.applyMode(value)
		end,
	},
	{
		type = "choice",
		frame = "RestartMode",
		key = "restartMode",
		options = Schema.restartModes,
		onSelected = function(mode)
			const menu = Screens.find("MainMenu")
			const holdRow = if menu ~= nil
				then menu:FindFirstChild("QuickResetDelay", true)
				else nil
			if holdRow ~= nil and holdRow:IsA("GuiObject") then
				holdRow.Visible = mode == "Hold"
			end
		end,
	},
	{
		type = "slider",
		frame = "QuickResetDelay",
		key = "quickResetDelay",
		min = Schema.quickResetDelay.min,
		max = Schema.quickResetDelay.max,
		increment = Schema.quickResetStep,
		defaultValue = 1,
		formatValue = function(value)
			if value == 0 then
				return "Instant"
			end
			return tostring(value) .. "s"
		end,
	},
	{
		type = "slider",
		frame = "KeyDisplayLimit",
		key = "keyDisplayLimit",
		min = 0,
		max = 11,
		increment = 1,
		defaultValue = 0,
		formatValue = function(value)
			if value == 0 then
				return "Off"
			end
			if value > 10 then
				return "All"
			end
			return tostring(value) .. " Keys"
		end,
		onChanged = function(value: number)
			GuiManager.KeyDisplayLimit = if value > 10 then KEY_DISPLAY_ALL else value
		end,
	},
	{ type = "custom", setup = setupUtilityFrames },
	{ type = "custom", setup = setupAlignmentDot },
}

return Gameplay
