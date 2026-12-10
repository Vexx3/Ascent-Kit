const Players = game:GetService("Players")

const MessagesConfig = require("@Config/Messages")
const ShutdownService = require("@Server/Shutdown/ShutdownService")

const MAX_DELAY_SECONDS = 30 * 60

const function closeNow(): ()
	for _, player in Players:GetPlayers() do
		player:Kick(MessagesConfig.shutdownKick)
	end
end

const function run(_: unknown, confirmed: boolean, seconds: number, reason: string): string
	if not confirmed then
		return "Shutdown cancelled. Run shutdown true to confirm."
	end

	const delay = math.clamp(math.floor(seconds), 0, MAX_DELAY_SECONDS)
	if delay <= 0 then
		task.defer(closeNow)
		return "Closing the current server."
	end

	ShutdownService.announce(os.time() + delay, if reason ~= "" then reason else nil)
	task.delay(delay, closeNow)
	return `Closing the current server in {delay}s. Everyone has been told.`
end

return run
