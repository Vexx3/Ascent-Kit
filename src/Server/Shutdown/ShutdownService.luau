const Players = game:GetService("Players")

const BlinkServer = require("@ServerNetwork/BlinkServer")
const Formatting = require("@Shared/Formatting")
const MessagesConfig = require("@Config/Messages")
const ProjectConfig = require("@Config/Project")

const WARN_AT_SECONDS = ProjectConfig.timings.shutdownWarnings or { 300, 120, 60, 30, 15 }

const NOTICE_SECONDS = ProjectConfig.timings.shutdownNotice or 8

local started = false
local announcing = false
local currentCloseAt = 0
local currentReason: string? = nil

const ShutdownService = {}

const function minutesAndSeconds(seconds: number): string
	const whole = math.max(math.floor(seconds + 0.5), 0)
	if whole < 60 then
		return `{whole}s`
	end
	const minutes = math.floor(whole / 60)
	const rest = whole % 60
	return if rest == 0 then `{minutes}m` else `{minutes}m {rest}s`
end

const function noticeFor(remaining: number, reason: string?): string
	const template = if reason ~= nil and reason ~= ""
		then MessagesConfig.shutdown.withReason
		else MessagesConfig.shutdown.scheduled
	return Formatting.fill(template, {
		time = minutesAndSeconds(remaining),
		message = reason or "",
	})
end

const function tellEveryone(): ()
	const remaining = currentCloseAt - os.time()
	if remaining <= 0 then
		return
	end
	BlinkServer.ClientNotification.FireAll(noticeFor(remaining, currentReason), NOTICE_SECONDS)
end

function ShutdownService.announce(closeAt: number, reason: string?): ()
	if ShutdownService.pending() and closeAt >= currentCloseAt then
		return
	end
	announcing = true
	currentCloseAt = closeAt
	currentReason = reason

	tellEveryone()

	const remaining = closeAt - os.time()
	for _, mark in WARN_AT_SECONDS do
		if mark < remaining then
			task.delay(remaining - mark, function()
				if currentCloseAt == closeAt then
					tellEveryone()
				end
			end)
		end
	end
end

function ShutdownService.pending(): boolean
	return announcing and currentCloseAt > os.time()
end

function ShutdownService.cancel(closeAt: number): ()
	if not announcing or currentCloseAt ~= closeAt then
		return
	end
	announcing = false
	currentCloseAt = 0
	currentReason = nil
end

const function tellLateArrival(player: Player): ()
	if not ShutdownService.pending() then
		return
	end
	BlinkServer.ClientNotification.Fire(
		player,
		noticeFor(currentCloseAt - os.time(), currentReason),
		NOTICE_SECONDS
	)
end

const function onScheduled(
	restartTime: DateTime,
	_source: Enum.CloseReason,
	attributes: unknown
): ()
	local reason: string? = nil
	if type(attributes) == "table" then
		const message = (attributes :: { [string]: unknown }).message
		if type(message) == "string" and message ~= "" then
			reason = message
		end
	end
	ShutdownService.announce(math.floor(restartTime.UnixTimestamp), reason)
end

function ShutdownService.start(): ()
	if started then
		return
	end
	started = true

	Players.PlayerAdded:Connect(tellLateArrival)
	game.ServerRestartScheduled:Connect(onScheduled)
end

return ShutdownService
