const PlayerLifecycle = require("@Server/Accounts/PlayerLifecycle")
const TowerTypes = require("@Shared/Towers/TowerTypes")

type PlayerMode = TowerTypes.PlayerMode

const function run(_: unknown, targets: { Player }, mode: PlayerMode): string
	local changed = 0
	for _, player in targets do
		if PlayerLifecycle.setModeAsync(player, mode) then
			changed += 1
		end
	end
	return `Set {changed} of {#targets} player(s) to {mode} mode.`
end

return run
