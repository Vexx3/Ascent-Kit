const UserInputService = game:GetService("UserInputService")

const TopbarPlus = require("@Packages/topbarplus")

const BackpackIcon = {}

function BackpackIcon.follow(icon: TopbarPlus.Icon): ()
	const function apply(): ()
		icon:setEnabled(UserInputService.PreferredInput ~= Enum.PreferredInput.KeyboardAndMouse)
	end

	apply()
	icon:addToJanitor(UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(apply))
end

return BackpackIcon
