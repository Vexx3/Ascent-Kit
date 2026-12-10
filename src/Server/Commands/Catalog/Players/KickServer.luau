const Players = game:GetService("Players")

const Authorization = require("@Shared/Commands/Authorization")
const MessagesConfig = require("@Config/Messages")

type CommandContext = { Executor: Player }

const function run(context: CommandContext, targets: { Player }, reason: string): string
	const message = if reason ~= "" then reason else MessagesConfig.kickedByAdmin
	local kicked = 0
	const refused: { string } = {}

	for _, player in targets do
		if not Authorization.outranksAsync(context.Executor, player) then
			table.insert(refused, player.Name)
			continue
		end
		if player.Parent == Players then
			player:Kick(message)
			kicked += 1
		end
	end

	local summary = `Kicked {kicked} of {#targets} player(s).`
	if #refused > 0 then
		summary ..= ` Refused for {table.concat(refused, ", ")}: their role is not below yours.`
	end
	return summary
end

return run
