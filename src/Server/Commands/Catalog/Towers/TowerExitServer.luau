const PlayerLifecycle = require("@Server/Accounts/PlayerLifecycle")

const function run(_: unknown, targets: { Player }): string
	local exited = 0
	for _, player in targets do
		if PlayerLifecycle.exitTowerAsync(player) then
			exited += 1
		end
	end
	return `Exited {exited} of {#targets} player(s) from their tower.`
end

return run
