const UserInputService = game:GetService("UserInputService")

const InputActions = require("@Client/Settings/InputActions")
const Instances = require("@Shared/Instances")
const Trove = require("@Packages/trove")

const KeyHint = {}

const function keyText(key: Enum.KeyCode): string
	const printed = UserInputService:GetStringForKeyCode(key)
	return if printed ~= "" then string.upper(printed) else key.Name
end

function KeyHint.bind(
	trove: Trove.Trove,
	button: Instance?,
	actionName: InputActions.ActionName
): ()
	const hint = if button ~= nil then button:FindFirstChild("KeyHint") else nil
	if hint == nil or not hint:IsA("TextLabel") then
		return
	end
	const icon = Instances.findImage(hint, "Icon")
	const action = InputActions.get(actionName)

	const function refresh(): ()
		const binding: InputBinding? = action.PreferredBinding
		const key = if binding ~= nil then binding.KeyCode else Enum.KeyCode.None
		const onController = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
		const shown = key ~= Enum.KeyCode.None
			and not InputActions.isTouch()
			and InputActions.isGamepadKey(key) == onController
		const image = if shown and onController
			then UserInputService:GetImageForKeyCode(key)
			else ""
		if icon ~= nil then
			icon.Image = image
			icon.Visible = image ~= ""
		end
		hint.Text = if shown and (image == "" or icon == nil) then keyText(key) else ""
		hint.Visible = shown
	end
	trove:Add(action:GetPropertyChangedSignal("PreferredBinding"):Connect(refresh))
	trove:Add((InputActions.keyChanged(actionName) :: RBXScriptSignal):Connect(refresh))
	const buttonChanged = InputActions.keyChanged(actionName, "Controller")
	if buttonChanged ~= nil then
		trove:Add(buttonChanged:Connect(refresh))
	end
	trove:Add(UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh))
	refresh()
end

return KeyHint
