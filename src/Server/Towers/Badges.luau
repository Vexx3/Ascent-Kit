const BadgeService = game:GetService("BadgeService")
const LogService = game:GetService("LogService")

const AreaBadges = require("@Server/Teleport/AreaBadges")
const Retry = require("@Server/Retry")

const ATTEMPTS = 3
const FIRST_RETRY = 2

const Badges = {}

function Badges.awardAsync(player: Player, badgeId: number?): boolean
	if badgeId == nil or badgeId == 0 then
		return false
	end

	const success, result = Retry.withBackoffAsync(ATTEMPTS, FIRST_RETRY, function()
		return BadgeService:AwardBadgeAsync(player.UserId, badgeId)
	end)
	if not success then
		LogService:Warn(
			"Failed to award badge {badgeId} to {player} after {attempts} attempts: {reason}",
			{
				badgeId = badgeId,
				player = player.Name,
				userId = player.UserId,
				attempts = ATTEMPTS,
				reason = tostring(result),
			}
		)
		return false
	end

	if result == true then
		AreaBadges.awarded(player, badgeId)
	end
	return result == true
end

function Badges.award(player: Player, badgeId: number?): ()
	if badgeId == nil or badgeId == 0 then
		return
	end
	task.spawn(Badges.awardAsync, player, badgeId)
end

return Badges
