const Instances = require("@Shared/Instances")
const Tags = require("@Shared/Tags")

const RingSelectUI = {}

function RingSelectUI.setSelected(button: GuiButton, selected: boolean): ()
	Instances.setTag(button, Tags.selected, selected)
end

--[=[
	Calls `changed` as the pointer enters and leaves `target`: `InputBegan`,
	since `MouseEnter` never fires on a phone.
]=]
function RingSelectUI.bindHover(
	target: GuiObject,
	changed: (boolean) -> ()
): { RBXScriptConnection }
	const function isHover(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch
	end

	return {
		target.InputBegan:Connect(function(input)
			if isHover(input) then
				changed(true)
			end
		end),
		target.InputEnded:Connect(function(input)
			if isHover(input) then
				changed(false)
			end
		end),
	}
end

return RingSelectUI
