const Moderation = require("@Server/Commands/Moderation")

const function run(_: unknown, targets: { Player }): string
	local unfrozen = 0
	for _, player in targets do
		if Moderation.setFrozen(player, false) then
			unfrozen += 1
		end
	end
	return `Unfroze {unfrozen} of {#targets} player(s); the rest were not frozen.`
end

return run
