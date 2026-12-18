const MenuTypes = require("@Client/Settings/Menu/MenuTypes")
const SettingsEffects = require("@Client/Settings/Menu/SettingsEffects")

const Chat: { MenuTypes.SettingDef } = {
	{
		type = "toggle",
		frame = "BubbleChat",
		key = "hideBubbleChat",
		invert = true,
		onChanged = SettingsEffects.applyBubbleChat,
	},
	{ type = "toggle", frame = "WinMessages", key = "winMessages" },
	{ type = "toggle", frame = "DisableProgress", key = "disableProgress" },
	{
		type = "custom",
		setup = function(context)
			const tab = context.settingsMenu:FindFirstChild("ChatFrame")
			const retired = if tab ~= nil then tab:FindFirstChild("LegitWinMessages", true) else nil
			if retired ~= nil then
				retired:Destroy()
			end
		end,
	},
}

return Chat
