const UserInputService = game:GetService("UserInputService")

const AdminConfig = require("@Config/Admin")
const InputActions = require("@Client/Settings/InputActions")
const TopbarPlus = require("@Packages/topbarplus")

const ICON_IMAGE = AdminConfig.consoleIcon or "rbxassetid://93127873735815"

local icon: TopbarPlus.Icon? = nil

const ConsoleButton = {}

function ConsoleButton.start(onToggle: () -> ()): ()
	if icon ~= nil then
		return
	end

	const button = TopbarPlus.new()
	icon = button
	button:setImage(ICON_IMAGE)
	button:setCaption("Console")
	button:align("Right")
	button:oneClick(true)
	button:bindEvent("selected", onToggle)

	const function update(): ()
		button:setEnabled(not InputActions.isKeyboard())
	end
	update()
	button:addToJanitor(UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(update))
end

function ConsoleButton.destroy(): ()
	if icon ~= nil then
		icon:destroy()
		icon = nil
	end
end

return ConsoleButton
