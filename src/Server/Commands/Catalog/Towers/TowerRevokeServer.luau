const AccountData = require("@Shared/Accounts/AccountData")
const DataCommands = require("@Server/Commands/DataCommands")
const Progress = require("@Server/Accounts/Progress")

const Data = AccountData.Server

const function run(_: unknown, player: Player, towerName: string, mode: string): string
	const state = Data.GetState(player)
	if state ~= "Ready" then
		return `{player.Name}'s Scribe data is {state}.`
	end
	const allJumps = mode == "AllJumps"
	if not Progress.revokeCompletionAsync(player, towerName, allJumps) then
		return `{player.Name} has not beaten {towerName} ({mode}), or it could not be saved.`
	end
	return `Took {towerName} ({mode}) from {player.Name}.{DataCommands.saveNoteAsync(player)}`
end

return run
