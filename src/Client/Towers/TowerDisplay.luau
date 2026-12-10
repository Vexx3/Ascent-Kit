const TextChatService = game:GetService("TextChatService")

const BlinkClient = require("@SharedNetwork/BlinkClient")
const ChatConfig = require("@Config/Chat")
const ConfigTypes = require("@Shared/ConfigTypes")
const Formatting = require("@Shared/Formatting")
const MenuUI = require("@Client/UI/Components/MenuUI")
const MessagesConfig = require("@Config/Messages")
const Time = require("@Shared/Towers/Time")

type ClientWinMessageInfo = BlinkClient.ClientWinMessageInfo

const function displayMessage(message: string, color: Color3, isFancyText: boolean?): ()
	message = Time.formatTimeSyntax(message)

	const channels = TextChatService:FindFirstChild("TextChannels")
	if channels == nil then
		error(
			"A win message could not be shown: TextChatService has no TextChannels. Set "
				.. "TextChatService.ChatVersion to TextChatService."
		)
	end

	const messages = ChatConfig.messages
	const textChannel = channels:FindFirstChild(messages.channel)
	if textChannel == nil or not textChannel:IsA("TextChannel") then
		error(
			`A win message could not be shown: there is no TextChannel named "{messages.channel}". `
				.. "Set messages.channel in Config > Chat to one of TextChatService > TextChannels."
		)
	end

	const finalMessage = Formatting.fill(
		"<font color='{FontColor}' size='{FontSize}' face='{FontFace}'>{Message}</font>",
		{
			FontColor = `#{color:ToHex()}`,
			FontFace = if isFancyText then messages.fancyFontFace else messages.fontFace,
			FontSize = tostring(if isFancyText then messages.fancyFontSize else messages.fontSize),
			Message = message,
		}
	)

	textChannel:DisplaySystemMessage(finalMessage, "AscentSystem")
end

local showWins = true
local legitWinsOnly = false

const function displayWinMessage(info: ClientWinMessageInfo): ()
	if not showWins or (legitWinsOnly and info.allJumps) then
		return
	end
	const boostList = Formatting.formatBoosts(info.boostsUsed)

	const messages = ChatConfig.messages
	const messageTemplate = if info.allJumps
		then messages.allJumpsWinMessage
		else messages.winMessage
	local message = Formatting.fill(messageTemplate, {
		PlayerName = info.playerName,
		EndingName = info.endingName,
		Time = "{Time:" .. tostring(info.time) .. "}",
	})

	if boostList ~= "" then
		const boostsMessage = Formatting.fill(messages.boostsUsedMessage, { BoostList = boostList })
		message = `{message}{boostsMessage}`
	end
	const modifierList = info.modifiers
	const modifiersMessage = messages.modifiersMessage
	if modifierList ~= nil and modifierList ~= "" and modifiersMessage ~= nil then
		message ..= Formatting.fill(modifiersMessage, { ModifierList = modifierList })
	end

	const serverPrefix = if info.global
		then MessagesConfig.wins.globalPrefix
		else MessagesConfig.wins.serverPrefix
	displayMessage(`{serverPrefix} {message}`, info.color, info.fancyFont)
end

const TowerDisplay = {}

function TowerDisplay.applySettings(settings: ConfigTypes.Settings): ()
	showWins = settings.winMessages ~= false
	legitWinsOnly = settings.legitWinMessagesOnly == true
end

function TowerDisplay.start(): ()
	BlinkClient.GameAnnouncement.On(function(message, color, isFancyText)
		displayMessage(message, color, isFancyText)
	end)

	BlinkClient.GameWinAnnouncement.On(function(info)
		displayWinMessage(info)
	end)

	BlinkClient.TowerWon.On(MenuUI.playVictory)
end

return TowerDisplay
