const LogService = game:GetService("LogService")
const Players = game:GetService("Players")
-- Bound under a distinct name because this module is also called
-- TeleportService and would otherwise shadow it.
const RobloxTeleportService = game:GetService("TeleportService")

const AccountData = require("@Shared/Accounts/AccountData")
const AccountTypes = require("@Shared/Accounts/AccountTypes")
const BlinkServer = require("@ServerNetwork/BlinkServer")
const ConfigTypes = require("@Shared/ConfigTypes")
const Cooldown = require("@Server/Cooldown")
const MessagesConfig = require("@Config/Messages")
const ProjectConfig = require("@Config/Project")
const TeleportRequirements = require("@Shared/Teleport/TeleportRequirements")
const WorldsConfig = require("@Config/Worlds")

type PlayerData = AccountTypes.PlayerData
type Area = ConfigTypes.TeleportArea
type World = ConfigTypes.TeleportWorld
type PendingTeleport = {
	onFailed: (() -> ())?,
	failedMessage: string?,
}

const REQUEST_COOLDOWN = ProjectConfig.timings.teleportCooldown
const TELEPORT_TIMEOUT = ProjectConfig.timings.teleportTimeout

const busyPlayers: { [Player]: boolean? } = {}
const requests = Cooldown.every(REQUEST_COOLDOWN)
const pendingTeleports: { [Player]: PendingTeleport? } = {}
local reservedServerId: string? = nil

const TeleportService = {}
local started = false

function TeleportService.isReservedServer(): boolean
	return game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
end

const function send(player: Player, message: string, duration: number?, kind: "Error"?): ()
	if player.Parent ~= Players then
		return
	end
	BlinkServer.ClientNotification.Fire(player, message, duration, kind)
end

function TeleportService.notify(player: Player, message: string, duration: number?): ()
	send(player, message, duration, nil)
end

function TeleportService.notifyError(player: Player, message: string, duration: number?): ()
	send(player, message, duration, "Error")
end

const function failTeleport(player: Player, message: string): ()
	const pending = pendingTeleports[player]
	if pending == nil then
		return
	end

	pendingTeleports[player] = nil
	if pending.onFailed ~= nil then
		task.spawn(pending.onFailed)
	end
	if player.Parent == Players then
		BlinkServer.TeleportProgress.Fire(player, { stage = "Failed" })
	end
	TeleportService.notifyError(player, pending.failedMessage or message)
end

const function placeName(placeId: number): string?
	if placeId == WorldsConfig.hubPlaceId then
		return MessagesConfig.loading.hub
	end
	local found: string? = nil
	for _, world in WorldsConfig.worlds do
		for _, area in world.areas do
			if area.placeId == placeId then
				if found ~= nil then
					return nil
				end
				found = area.name
			end
		end
	end
	return found
end

function TeleportService.teleportAsync(
	player: Player,
	placeId: number,
	options: TeleportOptions?,
	onFailed: (() -> ())?,
	failedMessage: string?,
	destination: string?
): ()
	if pendingTeleports[player] ~= nil then
		return
	end

	const pending: PendingTeleport = { onFailed = onFailed, failedMessage = failedMessage }
	pendingTeleports[player] = pending
	if player.Parent == Players then
		BlinkServer.TeleportProgress.Fire(player, {
			stage = "Starting",
			destination = destination or placeName(placeId),
		})
	end
	const success, errorMessage = pcall(function()
		RobloxTeleportService:TeleportAsync(placeId, { player }, options)
	end)
	if not success then
		LogService:Warn("Could not teleport {player} to place {placeId}: {reason}", {
			player = player.Name,
			userId = player.UserId,
			placeId = placeId,
			reason = tostring(errorMessage),
		})
		failTeleport(player, MessagesConfig.teleports.failed)
		return
	end

	task.delay(TELEPORT_TIMEOUT, function()
		if pendingTeleports[player] == pending and player.Parent == Players then
			failTeleport(player, MessagesConfig.teleports.timedOut)
		end
	end)
end

const function getPlayerData(player: Player): PlayerData?
	const data = AccountData.read(player)
	if data == nil then
		TeleportService.notifyError(player, MessagesConfig.teleports.dataStillLoading)
	end
	return data
end

function TeleportService.findDestination(
	player: Player,
	worldId: string,
	areaId: string
): (World?, Area?)
	if #worldId > 64 or #areaId > 64 then
		return nil, nil
	end

	const world, area = TeleportRequirements.findArea(worldId, areaId)
	if world == nil or area == nil then
		TeleportService.notifyError(player, MessagesConfig.teleports.unknownDestination)
		return nil, nil
	end
	return world, area
end

function TeleportService.canEnter(player: Player, world: World, area: Area): boolean
	const data = getPlayerData(player)
	if data == nil then
		return false
	end

	const lock = TeleportRequirements.getLock(player, data, world, area)
	if lock ~= nil then
		TeleportService.notifyError(player, lock.richText)
		return false
	end
	return true
end

function TeleportService.runRequest(player: Player, callback: () -> ()): ()
	if busyPlayers[player] == true or pendingTeleports[player] ~= nil then
		return
	end
	if not requests.allow(player) then
		return
	end

	busyPlayers[player] = true
	task.spawn(function()
		local errorMessage = "Unknown error"
		const success = xpcall(callback, function(message: unknown): string
			errorMessage = debug.traceback(tostring(message), 2)
			return errorMessage
		end)
		busyPlayers[player] = nil
		if not success then
			LogService:Warn(
				"Teleport request failed for {player}: {reason}",
				{ player = player.Name, userId = player.UserId, reason = errorMessage }
			)
			TeleportService.notifyError(player, MessagesConfig.teleports.requestFailed)
		end
	end)
end

function TeleportService.setReservedServerId(id: string?): ()
	reservedServerId = id
end

const function rejoin(player: Player): ()
	TeleportService.runRequest(player, function()
		local options: TeleportOptions? = nil
		if TeleportService.isReservedServer() then
			if reservedServerId == nil then
				TeleportService.notifyError(player, MessagesConfig.teleports.cannotRejoin)
				return
			end
			const reserved = Instance.new("TeleportOptions")
			reserved.ReservedServerId = reservedServerId
			options = reserved
		elseif game.JobId ~= "" then
			const sameServer = Instance.new("TeleportOptions")
			sameServer.ServerInstanceId = game.JobId
			options = sameServer
		end
		TeleportService.teleportAsync(player, game.PlaceId, options, nil)
	end)
end

function TeleportService.start(): ()
	if started then
		return
	end
	started = true

	BlinkServer.RequestRejoin.On(rejoin)
	BlinkServer.RequestReturnToHub.On(function(player)
		TeleportService.runRequest(player, function()
			if WorldsConfig.hubPlaceId <= 0 then
				TeleportService.notifyError(player, MessagesConfig.teleports.hubNotConfigured)
				return
			end
			TeleportService.teleportAsync(player, WorldsConfig.hubPlaceId, nil, nil)
		end)
	end)
	BlinkServer.RequestPlaceTeleport.On(function(player, worldId, areaId)
		TeleportService.runRequest(player, function()
			const world, area = TeleportService.findDestination(player, worldId, areaId)
			if world == nil or area == nil or not TeleportService.canEnter(player, world, area) then
				return
			end

			if TeleportService.isReservedServer() then
				TeleportService.notify(player, MessagesConfig.personalServers.leavingOnAreaChange)
			end

			TeleportService.teleportAsync(player, area.placeId, nil, nil, nil, area.name)
		end)
	end)

	RobloxTeleportService.TeleportInitFailed:Connect(
		function(
			player: Player,
			teleportResult: Enum.TeleportResult,
			errorMessage: string,
			placeId: number
		)
			if pendingTeleports[player] == nil then
				return
			end
			LogService:Warn("Could not teleport {player} to place {placeId} ({result}): {reason}", {
				player = player.Name,
				userId = player.UserId,
				placeId = placeId,
				result = teleportResult.Name,
				reason = errorMessage,
			})
			failTeleport(player, MessagesConfig.teleports.failed)
		end
	)

	Players.PlayerRemoving:Connect(function(player)
		busyPlayers[player] = nil
		pendingTeleports[player] = nil
	end)
end

return TeleportService
