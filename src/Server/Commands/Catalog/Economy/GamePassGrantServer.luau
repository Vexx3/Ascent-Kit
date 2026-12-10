const AccountData = require("@Shared/Accounts/AccountData")
const DataCommands = require("@Server/Commands/DataCommands")

const Data = AccountData.Server

const function run(_: unknown, player: Player, passName: string): string
	const state = Data.GetState(player)
	if state ~= "Ready" then
		return `{player.Name}'s Scribe data is {state}.`
	end
	if Data.Owns(player, passName) then
		return `{player.Name} already owns {passName}.`
	end

	const ok, problem = pcall(function()
		Data.GrantPerk(player, passName)
	end)
	if not ok then
		return `Could not grant {passName}: {problem}`
	end
	return `Granted {passName} to {player.Name}.{DataCommands.saveNoteAsync(player)}`
end

return run
