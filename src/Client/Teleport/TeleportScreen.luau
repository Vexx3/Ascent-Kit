const LogService = game:GetService("LogService")
const Players = game:GetService("Players")
const TeleportService = game:GetService("TeleportService")

const Formatting = require("@Shared/Formatting")
const MessagesConfig = require("@Config/Messages")

const SCREEN_NAME = "AscentTeleportScreen"

const GUI_STYLED = { "BackgroundColor3", "BackgroundTransparency", "BorderSizePixel" }
const TEXT_STYLED = {
	"FontFace",
	"TextColor3",
	"TextSize",
	"TextStrokeColor3",
	"TextStrokeTransparency",
	"TextTransparency",
}
const IMAGE_STYLED = { "ImageColor3", "ImageTransparency" }

const localPlayer = Players.LocalPlayer
local carried: ScreenGui? = nil

const TeleportScreen = {}

const function styledOf(instance: Instance): { string }
	if not instance:IsA("GuiObject") then
		return {}
	end
	const properties = table.clone(GUI_STYLED)
	const extra = if instance:IsA("TextLabel")
			or instance:IsA("TextButton")
			or instance:IsA("TextBox")
		then TEXT_STYLED
		elseif instance:IsA("ImageLabel") or instance:IsA("ImageButton") then IMAGE_STYLED
		else {}
	table.move(extra, 1, #extra, #properties + 1, properties)
	return properties
end

const function bake(source: Instance, copy: Instance): ()
	const writable = (copy :: unknown) :: { [string]: unknown }
	for _, property in styledOf(source) do
		writable[property] = source:GetStyled(property)
	end
	const copies = copy:GetChildren()
	for index, child in source:GetChildren() do
		const twin: Instance? = copies[index]
		if twin ~= nil then
			bake(child, twin)
		end
	end
end

function TeleportScreen.line(destination: string?): string
	if destination == nil or destination == "" then
		return MessagesConfig.loading.teleporting
	end
	return Formatting.fill(MessagesConfig.loading.teleportingTo, { Destination = destination })
end

function TeleportScreen.drop(): ()
	const screen = carried
	carried = nil
	if screen ~= nil then
		screen:Destroy()
	end
end

function TeleportScreen.carry(frame: GuiObject): GuiObject
	TeleportScreen.drop()

	const screen = Instance.new("ScreenGui")
	screen.Name = SCREEN_NAME
	screen.ResetOnSpawn = false
	if const source = frame:FindFirstAncestorOfClass("ScreenGui") then
		screen.IgnoreGuiInset = source.IgnoreGuiInset
		screen.ScreenInsets = source.ScreenInsets
		screen.ZIndexBehavior = source.ZIndexBehavior
		screen.DisplayOrder = source.DisplayOrder - 1
		for _, child in source:GetChildren() do
			if child:IsA("UIScale") then
				child:Clone().Parent = screen
			end
		end
	end

	const copy = frame:Clone()
	bake(frame, copy)
	copy.Visible = true
	if copy:IsA("CanvasGroup") then
		copy.GroupTransparency = 0
	end
	copy.Parent = screen

	-- In PlayerGui as well as handed over, which is how Roblox's own example
	-- does it.
	screen.Parent = localPlayer:FindFirstChildOfClass("PlayerGui")
	carried = screen
	const ok, problem = pcall(function()
		-- Typed as taking a GuiObject; Roblox's own example hands it a ScreenGui.
		TeleportService:SetTeleportGui((screen :: unknown) :: GuiObject)
	end)
	if not ok then
		LogService:Warn(
			"Could not set the teleport screen: {reason}",
			{ reason = tostring(problem) }
		)
	end
	return copy
end

return TeleportScreen
