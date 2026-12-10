const Authorization = require("@Shared/Commands/Authorization")
const Moderation = require("@Server/Commands/Moderation")

type CommandContext = { Executor: Player }

const function run(context: CommandContext, targets: { Player }): string
	local frozen = 0
	const refused: { string } = {}
	for _, player in targets do
		if not Authorization.outranksAsync(context.Executor, player) then
			table.insert(refused, player.Name)
		elseif Moderation.setFrozen(player, true) then
			frozen += 1
		end
	end

	local summary = `Froze {frozen} of {#targets} player(s).`
	if #refused > 0 then
		summary ..= ` Refused for {table.concat(refused, ", ")}: their role is not below yours.`
	end
	return summary
end

return run
