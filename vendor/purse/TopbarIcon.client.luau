--!strict

const BackpackScript = require(script.Parent)
--#region Ascent
const BackpackIcon = require("@Client/BackpackIcon")
-- Purse depends on its own TopbarPlus fork; the kit already ships one, so
-- this points at that rather than installing a second copy. Every method used
-- below exists in 1foreverhd/topbarplus@3.5.0.
const Icon = require("@Packages/topbarplus")
--#endregion

const icon = Icon.new()
icon:modifyTheme({
	{ "IconLabelContainer", "TargetWidth", 0 }, -- Force minimum width
	{ "IconLabel", "AutoLocalize", false }, -- Don't translate font icon
})
icon:setLabel("backpack")
icon:setOrder(-1)
icon:setTextSize(24)
icon:setTextFont(
	"rbxasset://LuaPackages/Packages/_Index/BuilderIcons/BuilderIcons/BuilderIcons.json",
	Enum.FontWeight.Bold,
	Enum.FontStyle.Normal,
	"Selected"
)
icon:setTextFont(
	"rbxasset://LuaPackages/Packages/_Index/BuilderIcons/BuilderIcons/BuilderIcons.json",
	Enum.FontWeight.Regular,
	Enum.FontStyle.Normal,
	"Deselected"
)
icon:bindToggleKey(Enum.KeyCode.Backquote)
icon:autoDeselect(false)
icon:setCaption("Inventory")
--#region Ascent
-- Shown only where there is no key to press. The backquote bound above
-- keeps working either way.
BackpackIcon.follow(icon)
--#endregion

BackpackScript.StateChanged.Event:Connect(function(isNowOpen)
	if isNowOpen then
		icon:select()
	else
		icon:deselect()
	end
end)

icon.toggled:Connect(function(_isSelected, fromSource)
	if fromSource == "User" then
		if BackpackScript.OpenClose then
			BackpackScript.OpenClose()
		end
	end
end)
