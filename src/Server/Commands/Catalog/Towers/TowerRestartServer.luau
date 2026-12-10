const PlayerLifecycle = require("@Server/Accounts/PlayerLifecycle")

const function run(_: unknown, targets: { Player }): string
	local restarted = 0
	for _, player in targets do
		if PlayerLifecycle.restartTowerAsync(player, true) then
			restarted += 1
		end
	end
	return `Restarted {restarted} of {#targets} player(s).`
end

return run
