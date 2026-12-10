const Players = game:GetService("Players")

const BlinkServer = require("@ServerNetwork/BlinkServer")
const Formatting = require("@Shared/Formatting")
const MessagesConfig = require("@Config/Messages")
const TeleportService = require("@Server/Teleport/TeleportService")

type FriendJoin = BlinkServer.FriendJoin

const MAX_JOB_ID_LENGTH = 64
const MAX_NAME_LENGTH = 64

const ARRIVAL_GRACE = 5

const Friends = {}
local started = false

-- Notifications are rich text, and the name came from a client.
const function couldNotJoinMessage(displayName: string): string
	return Formatting.fill(
		MessagesConfig.friends.couldNotJoin,
		{ Name = Formatting.escapeRichText(displayName) }
	)
end

const function joinAsync(player: Player, request: FriendJoin): ()
	if #request.jobId == 0 or #request.jobId > MAX_JOB_ID_LENGTH then
		TeleportService.notifyError(player, MessagesConfig.friends.notJoinable)
		return
	end
	if request.jobId == game.JobId then
		TeleportService.notifyError(player, MessagesConfig.friends.alreadyHere)
		return
	end

	const world, area = TeleportService.findDestination(player, request.worldId, request.areaId)
	if world == nil or area == nil then
		return
	end
	if not TeleportService.canEnter(player, world, area) then
		return
	end

	const displayName = string.sub(request.displayName, 1, MAX_NAME_LENGTH)
	const options = Instance.new("TeleportOptions")
	options.ServerInstanceId = request.jobId
	options:SetTeleportData({
		joinedFriendUserId = request.userId,
		joinedFriendName = displayName,
	})
	TeleportService.teleportAsync(
		player,
		area.placeId,
		options,
		nil,
		couldNotJoinMessage(displayName),
		area.name
	)
end

const function inspectArrivalAsync(player: Player): ()
	const teleportData = player:GetJoinData().TeleportData
	if typeof(teleportData) ~= "table" then
		return
	end

	const values = (teleportData :: unknown) :: { [string]: unknown }
	const userId = values.joinedFriendUserId
	const displayName = values.joinedFriendName
	if type(userId) ~= "number" or type(displayName) ~= "string" then
		return
	end

	task.wait(ARRIVAL_GRACE)
	if player.Parent ~= Players or Players:GetPlayerByUserId(userId) ~= nil then
		return
	end
	TeleportService.notifyError(player, couldNotJoinMessage(displayName))
end

function Friends.start(): ()
	if started then
		return
	end
	started = true

	BlinkServer.RequestFriendTeleport.On(function(player, request)
		TeleportService.runRequest(player, function()
			joinAsync(player, request)
		end)
	end)

	Players.PlayerAdded:Connect(function(player)
		task.spawn(inspectArrivalAsync, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(inspectArrivalAsync, player)
	end
end

return Friends
