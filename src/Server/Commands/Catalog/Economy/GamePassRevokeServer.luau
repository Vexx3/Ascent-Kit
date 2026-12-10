const AccountData = require("@Shared/Accounts/AccountData")
const DataCommands = require("@Server/Commands/DataCommands")

const Data = AccountData.Server

const function run(_: unknown, player: Player, passName: string): string
	const state = Data.GetState(player)
	if state ~= "Ready" then
		return `{player.Name}'s Scribe data is {state}.`
	end
	if not Data.Owns(player, passName) then
		return `{player.Name} does not own {passName}.`
	end

	const ok, problem = pcall(function()
		Data.RevokePerk(player, passName)
	end)
	if not ok then
		return `Could not take {passName}: {problem}`
	end
	if Data.Owns(player, passName) then
		return `{player.Name} bought {passName}, so it cannot be taken back.`
	end
	return `Took {passName} from {player.Name}.{DataCommands.saveNoteAsync(player)}`
end

return run
