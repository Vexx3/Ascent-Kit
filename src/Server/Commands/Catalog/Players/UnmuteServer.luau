const Moderation = require("@Server/Commands/Moderation")

const function run(_: unknown, targets: { Player }): string
	local unmuted = 0
	for _, player in targets do
		if Moderation.unmute(player) then
			unmuted += 1
		end
	end
	return `Unmuted {unmuted} of {#targets} player(s); the rest were not muted.`
end

return run
