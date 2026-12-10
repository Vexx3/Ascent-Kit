const AccountData = require("@Shared/Accounts/AccountData")
const DataCommands = require("@Server/Commands/DataCommands")

const Data = AccountData.Server

const function run(_: unknown, targets: { Player }): string
	local saved = 0
	local pending = 0

	for _, player in targets do
		if Data.GetState(player) ~= "Ready" then
			pending += 1
			continue
		end

		if DataCommands.flushAsync(player) then
			saved += 1
		else
			pending += 1
		end
	end

	if pending == 0 then
		return `Saved {saved} player(s).`
	end
	return `Saved {saved} player(s); {pending} were still loading or did not confirm.`
end

return run
