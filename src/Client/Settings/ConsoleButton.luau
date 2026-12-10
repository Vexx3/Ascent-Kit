const UserInputService = game:GetService("UserInputService")

const AdminConfig = require("@Config/Admin")
const InputActions = require("@Client/Settings/InputActions")
const TopbarPlus = require("@Packages/topbarplus")

const ICON_IMAGE = AdminConfig.consoleIcon or "rbxassetid://93127873735815"

local icon: typeof(TopbarPlus.new())? = nil
local toggle: (() -> ())? = nil
local connection: RBXScriptConnection? = nil
local started = false

const ConsoleButton = {}

const function apply(): ()
	const wanted = not InputActions.isKeyboard()
	const current = icon
	if wanted == (current ~= nil) then
		return
	end

	if not wanted then
		if current ~= nil then
			current:destroy()
			icon = nil
		end
		return
	end

	const newIcon = TopbarPlus.new()
	newIcon:setImage(ICON_IMAGE)
	newIcon:setCaption("Console")
	newIcon:align("Right")
	newIcon:bindEvent("selected", function()
		newIcon:deselect()
		const open = toggle
		if open ~= nil then
			open()
		end
	end)
	icon = newIcon
end

function ConsoleButton.start(onToggle: () -> ()): ()
	if started then
		return
	end
	started = true
	toggle = onToggle

	apply()
	connection = UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(apply)
end

function ConsoleButton.destroy(): ()
	if not started then
		return
	end
	started = false
	toggle = nil
	if connection ~= nil then
		connection:Disconnect()
		connection = nil
	end
	if icon ~= nil then
		icon:destroy()
		icon = nil
	end
end

return ConsoleButton
