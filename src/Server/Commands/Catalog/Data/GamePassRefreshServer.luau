const AccountData = require("@Shared/Accounts/AccountData")

const Data = AccountData.Server

const function run(_: unknown, player: Player, passName: string): string
	if Data.GetState(player) ~= "Ready" then
		return `{player.Name}'s Scribe data is {Data.GetState(player)}.`
	end

	const success, owned = pcall(function()
		const isOwned = Data.OwnsAsync(player, passName)
		return isOwned
	end)
	if not success then
		return `Could not refresh {passName} ownership for {player.Name}: {owned}`
	end
	return `{player.Name} {if owned then "owns" else "does not own"} {passName}.`
end

return run
