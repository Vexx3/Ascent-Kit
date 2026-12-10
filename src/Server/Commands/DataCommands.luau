const AccountData = require("@Shared/Accounts/AccountData")
const AdminConfig = require("@Config/Admin")

const Data = AccountData.Server

const DataCommands = {}

function DataCommands.flushAsync(player: Player): boolean
	local confirmed = false
	pcall(function()
		confirmed = Data.Flush(player, { Timeout = AdminConfig.saveTimeout })
	end)
	return confirmed
end

function DataCommands.saveNoteAsync(player: Player): string
	return if DataCommands.flushAsync(player) then "" else " Save pending."
end

return DataCommands
