const UserInputService = game:GetService("UserInputService")

const TopbarPlus = require("@Packages/topbarplus")

const BackpackIcon = {}

const function hasKeyboard(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
end

function BackpackIcon.follow(icon: TopbarPlus.Icon): ()
	const function apply(): ()
		icon:setEnabled(not hasKeyboard())
	end

	apply()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(apply)
end

return BackpackIcon
