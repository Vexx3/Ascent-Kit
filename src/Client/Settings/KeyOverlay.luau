const UserInputService = game:GetService("UserInputService")

const Framework = require("@Client/ClientObjects/Framework")
const Instances = require("@Shared/Instances")
const Screens = require("@Client/UI/Screens")
const Tags = require("@Shared/Tags")
const Trove = require("@Packages/trove")

const KEYS: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.W] = "W",
	[Enum.KeyCode.A] = "A",
	[Enum.KeyCode.S] = "S",
	[Enum.KeyCode.D] = "D",
	[Enum.KeyCode.LeftShift] = "Shift",
	[Enum.KeyCode.RightShift] = "Shift",
	[Enum.KeyCode.Space] = "Space",
	[Enum.KeyCode.Comma] = "Left",
	[Enum.KeyCode.Period] = "Right",
}
const BUTTONS: { [Enum.UserInputType]: string } = {
	[Enum.UserInputType.MouseButton1] = "LMB",
	[Enum.UserInputType.MouseButton2] = "RMB",
}
const LETTERS = { Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D }

const flipBinds = Framework.flipBinds
local overlay: GuiObject? = nil
const parts: { [string]: GuiObject? } = {}
const held: { [string]: number? } = {}
local enabled = false
local listening = false
local started = false
const liveTrove = Trove.new()

const KeyOverlay = {}

const function setHeld(name: string, change: number): ()
	const count = math.max((held[name] or 0) + change, 0)
	held[name] = count
	const part: GuiObject? = parts[name]
	if part ~= nil then
		Instances.setTag(part, Tags.active, count > 0)
	end
end

const function partsFor(input: InputObject): { string }
	const found: { string } = {}
	const key = KEYS[input.KeyCode] or BUTTONS[input.UserInputType]
	if key ~= nil then
		table.insert(found, key)
	end
	const flip = flipBinds.Keyboard
	if
		(flip.EnumType == Enum.KeyCode and input.KeyCode.Name == flip.Name)
		or (flip.EnumType == Enum.UserInputType and input.UserInputType.Name == flip.Name)
	then
		table.insert(found, "Flip")
	end
	return found
end

const function releaseAll(): ()
	for name in held do
		held[name] = 0
		const part: GuiObject? = parts[name]
		if part ~= nil then
			Instances.setTag(part, Tags.active, false)
		end
	end
end

const function label(): ()
	for _, key in LETTERS do
		const part: GuiObject? = parts[KEYS[key]]
		const printed = UserInputService:GetStringForKeyCode(key)
		if part ~= nil and part:IsA("TextLabel") and printed ~= "" then
			part.Text = string.upper(printed)
		end
	end
end

const function listen(): ()
	label()
	liveTrove:Add(UserInputService.InputBegan:Connect(function(input)
		if UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		for _, name in partsFor(input) do
			setHeld(name, 1)
		end
	end))
	liveTrove:Add(UserInputService.InputEnded:Connect(function(input)
		for _, name in partsFor(input) do
			setHeld(name, -1)
		end
	end))
	liveTrove:Add(UserInputService.WindowFocusReleased:Connect(releaseAll))
end

const function refresh(): ()
	const frame = overlay
	if frame == nil then
		return
	end
	const showing = enabled
		and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	frame.Visible = showing
	if showing == listening then
		return
	end
	listening = showing
	liveTrove:Clean()
	releaseAll()
	if showing then
		listen()
	end
end

function KeyOverlay.setEnabled(value: boolean): ()
	enabled = value
	refresh()
end

function KeyOverlay.startAsync(): ()
	if started then
		return
	end
	started = true
	const hud = Screens.waitForAsync("HUD")
	const found = if hud ~= nil then hud:FindFirstChild("KeyOverlay", true) else nil
	if found == nil or not found:IsA("GuiObject") then
		return
	end
	overlay = found
	found.Visible = false
	for _, descendant in found:GetDescendants() do
		if
			descendant:IsA("GuiObject")
			and (parts :: { [string]: GuiObject? })[descendant.Name] == nil
		then
			parts[descendant.Name] = descendant
		end
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)
	refresh()
end

return KeyOverlay
