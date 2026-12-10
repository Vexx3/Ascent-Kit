const Authorization = require("@Shared/Commands/Authorization")
const Moderation = require("@Server/Commands/Moderation")

type CommandContext = { Executor: Player }

const function run(context: CommandContext, targets: { Player }, minutes: number): string
	if not math.isfinite(minutes) or minutes < 0 then
		return "Minutes must be 0 or more."
	end
	local muted = 0
	const refused: { string } = {}
	for _, player in targets do
		if Authorization.outranksAsync(context.Executor, player) then
			Moderation.mute(player, minutes)
			muted += 1
		else
			table.insert(refused, player.Name)
		end
	end

	const length = if minutes > 0 then ` for {minutes} minute(s)` else " until they leave"
	local summary = `Muted {muted} of {#targets} player(s){length}.`
	if #refused > 0 then
		summary ..= ` Refused for {table.concat(refused, ", ")}: their role is not below yours.`
	end
	return summary
end

return run
