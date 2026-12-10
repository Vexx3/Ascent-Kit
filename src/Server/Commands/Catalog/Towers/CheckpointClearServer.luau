const AllJumps = require("@Server/Towers/AllJumps")

const function run(_: unknown, targets: { Player }): string
	for _, player in targets do
		AllJumps.clearCheckpoint(player)
	end
	return `Cleared checkpoints for {#targets} player(s).`
end

return run
