const AccountData = require("@Shared/Accounts/AccountData")
const AdminConfig = require("@Config/Admin")
const DataCommands = require("@Server/Commands/DataCommands")

const MAX_BALANCE = AdminConfig.maxTicketBalance
const Data = AccountData.Server

const function run(_: unknown, player: Player, amount: number): string
	if amount > MAX_BALANCE then
		return `Balance must be at most {MAX_BALANCE}.`
	end
	const state = Data.GetState(player)
	if state ~= "Ready" then
		return `{player.Name}'s Scribe data is {state}.`
	end

	const changed, message = Data.Transaction(player, function()
		Data.Get(player).tickets.Set(amount)
	end)
	if not changed then
		return `Could not set tickets: {message}`
	end

	return `Set {player.Name}'s ticket balance to {amount}.{DataCommands.saveNoteAsync(player)}`
end

return run
