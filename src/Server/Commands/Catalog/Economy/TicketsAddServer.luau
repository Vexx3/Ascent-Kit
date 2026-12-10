const AccountData = require("@Shared/Accounts/AccountData")
const AdminConfig = require("@Config/Admin")
const DataCommands = require("@Server/Commands/DataCommands")

const MAX_CHANGE = AdminConfig.maxTicketChange
const Data = AccountData.Server

const function run(_: unknown, player: Player, amount: number): string
	if amount == 0 or math.abs(amount) > MAX_CHANGE then
		return `Amount must be between -{MAX_CHANGE} and {MAX_CHANGE}, and not zero.`
	end

	const state = Data.GetState(player)
	if state ~= "Ready" then
		return `{player.Name}'s Scribe data is {state}.`
	end

	local balance = Data.Get(player).tickets.Get()
	if amount < 0 and balance < -amount then
		return `{player.Name} only has {balance} tickets.`
	end

	const changed, message = Data.Transaction(player, function()
		const tickets = Data.Get(player).tickets
		if amount < 0 and tickets.Get() < -amount then
			error("balance changed before the transaction")
		end
		tickets.Increment(amount)
		balance = tickets.Get()
	end)
	if not changed then
		return `Could not change tickets: {message}`
	end

	const savedNote = DataCommands.saveNoteAsync(player)
	const verb = if amount > 0 then "Added" else "Removed"
	return `{verb} {math.abs(amount)} tickets. {player.Name}'s balance: {balance}.{savedNote}`
end

return run
