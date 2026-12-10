const TowerRegistry = require("@Server/Towers/TowerRegistry")

const function run(_: unknown, targets: { Player }, towerName: string): string
	local loaded = 0
	for _, player in targets do
		if TowerRegistry.loadForPlayerAsync(player, towerName) then
			loaded += 1
		end
	end
	return `Loaded {towerName} for {loaded} of {#targets} player(s).`
end

return run
