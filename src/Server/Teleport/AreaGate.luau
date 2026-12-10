const LogService = game:GetService("LogService")
const Players = game:GetService("Players")
const RunService = game:GetService("RunService")

const AccountData = require("@Shared/Accounts/AccountData")
const AccountTypes = require("@Shared/Accounts/AccountTypes")
const AreaBadges = require("@Server/Teleport/AreaBadges")
const Authorization = require("@Shared/Commands/Authorization")
const BlinkServer = require("@ServerNetwork/BlinkServer")
const Formatting = require("@Shared/Formatting")
const MessagesConfig = require("@Config/Messages")
const TeleportRequirements = require("@Shared/Teleport/TeleportRequirements")
const TeleportService = require("@Server/Teleport/TeleportService")
const WorldsConfig = require("@Config/Worlds")

type PlayerData = AccountTypes.PlayerData

const NOTICE_SECONDS = 4

const AreaGate = {}
local started = false

const function sendBackAsync(player: Player, lock: TeleportRequirements.Progress): ()
	const template = MessagesConfig.teleports.areaLocked
	const message = Formatting.fill(template, { Reason = lock.text })
	BlinkServer.ClientNotification.Fire(
		player,
		Formatting.fill(template, { Reason = lock.richText }),
		NOTICE_SECONDS,
		"Error"
	)
	task.wait(NOTICE_SECONDS)
	if player.Parent ~= Players then
		return
	end

	if WorldsConfig.hubPlaceId <= 0 then
		player:Kick(message)
		return
	end
	TeleportService.teleportAsync(player, WorldsConfig.hubPlaceId, nil, function()
		if player.Parent == Players then
			player:Kick(message)
		end
	end)
end

const function checkAsync(player: Player): ()
	const world, area = TeleportRequirements.findAreaByPlaceId(game.PlaceId)
	if world == nil or area == nil or area.requirements == nil then
		return
	end

	const accessor = AccountData.waitForDataAsync(player)
	if accessor == nil or player.Parent ~= Players then
		return
	end
	if Authorization.isAuthorizedAsync(player) then
		return
	end

	const badgesKnown = AreaBadges.waitForPlayerAsync(player)
	const data = (accessor.Get() :: unknown) :: PlayerData
	const lock = TeleportRequirements.getLock(player, data, world, area, not badgesKnown)
	if lock ~= nil and player.Parent == Players then
		LogService:Warn(
			"{player} arrived in {area} without unlocking it, and was sent back: {lock}",
			{ player = player.Name, userId = player.UserId, area = area.id, lock = lock.text }
		)
		sendBackAsync(player, lock)
	end
end

function AreaGate.start(): ()
	if started then
		return
	end
	started = true
	if RunService:IsStudio() then
		return
	end

	Players.PlayerAdded:Connect(function(player)
		task.spawn(checkAsync, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(checkAsync, player)
	end
end

return AreaGate
