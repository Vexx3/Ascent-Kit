const LogService = game:GetService("LogService")
const MessagingService = game:GetService("MessagingService")
const Players = game:GetService("Players")

const BlinkServer = require("@ServerNetwork/BlinkServer")

const TOPIC = `AscentPlaceVersion_{game.PlaceId}`

const PUBLISH_ATTEMPTS = 3
const PUBLISH_RETRY_SECONDS = 5

const version = game.PlaceVersion
local latest = version
local started = false

const PlaceVersion = {}

const function isOutdated(): boolean
	return latest > version
end

const function tell(player: Player): ()
	BlinkServer.UpdatePlaceVersion.Fire(player, version, isOutdated())
end

const function heard(reported: unknown): ()
	if type(reported) ~= "number" or not math.isfinite(reported) or reported <= latest then
		return
	end
	latest = reported
	BlinkServer.UpdatePlaceVersion.FireAll(version, isOutdated())
end

const function announceAsync(): ()
	for attempt = 1, PUBLISH_ATTEMPTS do
		const success, message = pcall(function()
			MessagingService:PublishAsync(TOPIC, version)
		end)
		if success then
			return
		end
		if attempt == PUBLISH_ATTEMPTS then
			LogService:Warn(
				"Could not tell other servers this place is version {version}: {reason}",
				{ version = version, reason = tostring(message) }
			)
			return
		end
		task.wait(PUBLISH_RETRY_SECONDS)
	end
end

function PlaceVersion.start(): ()
	if started then
		return
	end
	started = true

	Players.PlayerAdded:Connect(tell)
	for _, player in Players:GetPlayers() do
		tell(player)
	end

	task.spawn(function()
		const success, message = pcall(function()
			MessagingService:SubscribeAsync(TOPIC, function(received: { Data: unknown })
				heard(received.Data)
			end)
		end)
		if not success then
			LogService:Warn(
				"Could not listen for newer versions of this place: {reason}",
				{ reason = tostring(message) }
			)
			return
		end
		announceAsync()
	end)
end

return PlaceVersion
