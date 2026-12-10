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
	{ type = "toggle", frame = "LegitWinMessages", key = "legitWinMessagesOnly" },
	{ type = "toggle", frame = "DisableProgress", key = "disableProgress" },
}

return Chat
