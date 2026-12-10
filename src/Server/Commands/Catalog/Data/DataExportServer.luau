const AccountData = require("@Shared/Accounts/AccountData")

const Data = AccountData.Server

const function run(_: unknown, userId: number): string
	if userId <= 0 then
		return "That is not a user ID."
	end

	const exported = Data.Export(userId)
	if exported == nil then
		return `No saved data for {userId}. Either they have never played, or their data has `
			.. "already been erased."
	end

	print(`Scribe export for {userId}:\n{exported}`)
	return `Exported {#exported} bytes for {userId}. The full JSON is in the server log.`
end

return run
