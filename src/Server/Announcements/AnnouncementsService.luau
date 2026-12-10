const HttpService = game:GetService("HttpService")
const LogService = game:GetService("LogService")
const MessagingService = game:GetService("MessagingService")
const Players = game:GetService("Players")

const BlinkServer = require("@ServerNetwork/BlinkServer")
const ChatConfig = require("@Config/Chat")
const Difficulty = require("@Shared/Towers/Difficulty")
const Formatting = require("@Shared/Formatting")
const ModifierRules = require("@Shared/Modifiers/ModifierRules")
const ProjectConfig = require("@Config/Project")
const Time = require("@Shared/Towers/Time")
const TowerTypes = require("@Shared/Towers/TowerTypes")
const Webhook = require("@Server/Announcements/Webhook")

const kickedPlayers: { [Player]: boolean? } = {}

type PlayerInfo = TowerTypes.PlayerInfo

type WinMessageInfo = {
	messageId: string,
	playerName: string,
	endingName: string,
	difficultyName: string,
	time: number,
	boostsUsed: { [string]: string },
	modifiers: string?,
	allJumps: boolean,
	global: boolean,
}

type ClientWinMessageInfo = BlinkServer.ClientWinMessageInfo

type Message = {
	Data: unknown,
	Sent: number,
}

const DEFAULT_WEBHOOK = "NORMAL_WEBHOOK"
const GLOBAL_WIN_TOPIC = "GlobalWin"

const ownMessageIds: { [string]: true? } = {}
local started = false

const function publishGlobalMessageAsync(topic: string, messageId: string, data: unknown): ()
	ownMessageIds[messageId] = true
	const success, errorMessage = pcall(function()
		MessagingService:PublishAsync(topic, data)
	end)

	if not success then
		ownMessageIds[messageId] = nil
		LogService:Warn(
			'Failed to publish MessagingService topic "{topic}": {reason}',
			{ topic = topic, reason = tostring(errorMessage) }
		)
	end
end

const function isOwnEcho(messageId: unknown): boolean
	if type(messageId) ~= "string" or ownMessageIds[messageId] == nil then
		return false
	end
	ownMessageIds[messageId] = nil
	return true
end

const function subscribeToGlobalMessageAsync(topic: string, callback: (Message) -> ()): ()
	const success, errorMessage = pcall(function()
		MessagingService:SubscribeAsync(topic, callback)
	end)

	if not success then
		LogService:Warn(
			'Failed to subscribe to MessagingService topic "{topic}": {reason}',
			{ topic = topic, reason = tostring(errorMessage) }
		)
	end
end

const function broadcastWinAnnouncement(info: WinMessageInfo): ()
	const difficultyInfo = Difficulty.getInfo(info.difficultyName)

	const clientInfo: ClientWinMessageInfo = {
		playerName = info.playerName,
		endingName = info.endingName,
		time = info.time,
		boostsUsed = info.boostsUsed,
		modifiers = info.modifiers,
		allJumps = info.allJumps,
		color = difficultyInfo.color,
		fancyFont = difficultyInfo.fancyFont,
		global = info.global,
	}

	BlinkServer.GameWinAnnouncement.FireAll(clientInfo)
end

const function onGlobalWinMessage(message: Message): ()
	if type(message.Data) ~= "table" then
		return
	end

	const info = (message.Data :: unknown) :: WinMessageInfo
	if isOwnEcho(info.messageId) then
		return
	end
	broadcastWinAnnouncement(info)
end

const function sendWebhookAsync(info: WinMessageInfo, towerCount: number?): ()
	if not ChatConfig.webhooks.enabled then
		return
	end

	const boostList = Formatting.formatBoosts(info.boostsUsed)
	const difficultyInfo = Difficulty.getInfo(info.difficultyName)
	const formattedTime = Time.formatTimer(info.time)

	const isAllJumps = info.allJumps
	local messageTemplate = if isAllJumps
		then ChatConfig.webhooks.allJumpsMessage
		else ChatConfig.webhooks.normalMessage
	if towerCount ~= nil then
		messageTemplate = if isAllJumps
			then ChatConfig.webhooks.allJumpsRushMessage
			else ChatConfig.webhooks.rushMessage
	end
	local message = Formatting.fill(messageTemplate, {
		PlayerName = info.playerName,
		EndingName = info.endingName,
		DifficultyEmoji = difficultyInfo.emoji or "",
		Time = formattedTime,
		TowerCount = if towerCount ~= nil then tostring(towerCount) else "",
	})
	if boostList ~= "" then
		message ..= Formatting.fill(
			ChatConfig.webhooks.boostsUsedMessage,
			{ BoostList = boostList }
		)
	end
	const modifiersMessage = ChatConfig.webhooks.modifiersMessage
	if info.modifiers ~= nil and info.modifiers ~= "" and modifiersMessage ~= nil then
		message ..= Formatting.fill(modifiersMessage, { ModifierList = info.modifiers })
	end

	local secretName = DEFAULT_WEBHOOK
	if isAllJumps then
		secretName = "ALL_JUMPS_WEBHOOK"
	else
		const category = Difficulty.getCategory(difficultyInfo.rating)
		if category ~= nil and category.webhook ~= nil then
			secretName = category.webhook
		end
	end

	Webhook.postAsync(secretName, { content = message })
end

const AnnouncementsService = {}

function AnnouncementsService.antiCheatKick(player: Player, reason: string): boolean
	if kickedPlayers[player] then
		return false
	end
	kickedPlayers[player] = true
	const messages = ChatConfig.antiCheatKickMessages
	if #messages > 0 then
		const kickMessage = Formatting.fill(messages[math.random(1, #messages)], {
			Player = if ProjectConfig.useDisplayName then player.DisplayName else player.Name,
		})
		BlinkServer.GameAnnouncement.FireAll(kickMessage, Color3.new(1, 0, 0))
	end
	player:Kick(reason)
	return true
end

function AnnouncementsService.winAnnouncement(
	session: PlayerInfo,
	endingName: string,
	difficultyName: string,
	timeOverride: number?,
	towerCount: number?
): ()
	const difficultyInfo = Difficulty.getInfo(difficultyName)
	const finalTime = timeOverride or session.towerTimer
	const playerName = if ProjectConfig.useDisplayName
		then session.player.DisplayName
		else session.player.Name

	const isAJ = session.mode == "AllJumps"
	const isGlobal = if isAJ
		then difficultyInfo.announceAllJumpsGlobally == true
		else difficultyInfo.announceGlobally

	const info: WinMessageInfo = {
		messageId = HttpService:GenerateGUID(false),
		playerName = playerName,
		endingName = endingName,
		difficultyName = difficultyName,
		time = finalTime,
		boostsUsed = table.clone(session.boostItemNames),
		modifiers = table.concat(ModifierRules.names(session.modifiers), ", "),
		allJumps = isAJ,
		global = isGlobal,
	}

	broadcastWinAnnouncement(info)
	if isGlobal then
		task.spawn(publishGlobalMessageAsync, GLOBAL_WIN_TOPIC, info.messageId, info)
	end
	task.spawn(sendWebhookAsync, info, towerCount)
end

function AnnouncementsService.start(): ()
	if started then
		return
	end
	started = true
	Players.PlayerRemoving:Connect(function(player)
		kickedPlayers[player] = nil
	end)

	task.spawn(subscribeToGlobalMessageAsync, GLOBAL_WIN_TOPIC, onGlobalWinMessage)
end

return AnnouncementsService
