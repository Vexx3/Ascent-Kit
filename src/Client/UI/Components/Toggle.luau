const Instances = require("@Shared/Instances")
const MenuUI = require("@Client/UI/Components/MenuUI")
const Tags = require("@Shared/Tags")

const function Toggle(
	button: TextButton,
	onChanged: (boolean) -> (),
	quiet: boolean?
): ((boolean) -> (), () -> ())
	local enabled = false

	const function refresh(shouldNotify: boolean): ()
		Instances.setTag(button, Tags.on, enabled)
		if shouldNotify then
			onChanged(enabled)
		end
	end

	refresh(false)

	const activatedConnection = button.Activated:Connect(function()
		if quiet ~= true then
			MenuUI.playClick()
		end
		enabled = not enabled
		refresh(true)
	end)

	const hoverConnection = button.MouseEnter:Connect(function()
		if quiet ~= true then
			MenuUI.playHover()
		end
	end)

	const function setValue(value: boolean): ()
		enabled = value
		refresh(false)
	end
	const function destroy(): ()
		activatedConnection:Disconnect()
		hoverConnection:Disconnect()
	end
	return setValue, destroy
end

return Toggle
