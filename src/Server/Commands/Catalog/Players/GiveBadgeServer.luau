const Badges = require("@Server/Towers/Badges")

const function run(_: unknown, targets: { Player }, badgeId: number): string
	local awarded = 0
	for _, player in targets do
		if Badges.awardAsync(player, badgeId) then
			awarded += 1
		end
	end
	return `Awarded badge {badgeId} to {awarded} of {#targets} player(s).`
end

return run
