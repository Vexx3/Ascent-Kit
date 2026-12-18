const BadgeService = game:GetService("BadgeService")
const LogService = game:GetService("LogService")
const Players = game:GetService("Players")

const TeleportRequirements = require("@Shared/Teleport/TeleportRequirements")

const BATCH = 10
const LOOKUP_TIMEOUT = 30

const AreaBadges = {}
local started = false
const answered: { [Player]: boolean? } = {}

const function publish(player: Player, badgeId: number, owned: boolean): ()
	player:SetAttribute(TeleportRequirements.badgeAttribute(badgeId), owned)
end

const function refreshAsync(player: Player): ()
	const ids = TeleportRequirements.badgeIds()
	if #ids == 0 then
		answered[player] = true
		return
	end

	local allAnswered = true
	const owned: { [number]: boolean } = {}
	for start = 1, #ids, BATCH do
		const batch: { number } = {}
		for index = start, math.min(start + BATCH - 1, #ids) do
			table.insert(batch, ids[index])
		end

		const ok, result = pcall(function()
			return BadgeService:GetUserBadgesAsync(player.UserId, batch)
		end)
		if not ok then
			LogService:Warn(
				"Could not check Area badges for {player}: {reason}",
				{ player = player.Name, userId = player.UserId, reason = tostring(result) }
			)
			allAnswered = false
			continue
		end
		for _, badge in result :: { { BadgeId: number } } do
			owned[badge.BadgeId] = true
		end
	end

	for _, badgeId in ids do
		publish(player, badgeId, owned[badgeId] == true)
	end
	if player.Parent == Players then
		answered[player] = allAnswered
	end
end

function AreaBadges.waitForPlayerAsync(player: Player): boolean
	const deadline = os.clock() + LOOKUP_TIMEOUT
	while answered[player] == nil and player.Parent == Players and os.clock() < deadline do
		task.wait(0.5)
	end
	return answered[player] == true
end

function AreaBadges.awarded(player: Player, badgeId: number): ()
	if table.find(TeleportRequirements.badgeIds(), badgeId) ~= nil then
		publish(player, badgeId, true)
	end
end

function AreaBadges.start(): ()
	if started then
		return
	end
	started = true

	Players.PlayerAdded:Connect(function(player)
		task.spawn(refreshAsync, player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		answered[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(refreshAsync, player)
	end
end

return AreaBadges
