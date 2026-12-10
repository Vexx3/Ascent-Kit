const Players = game:GetService("Players")

const AccountData = require("@Shared/Accounts/AccountData")
const LeaderboardsService = require("@Server/Leaderboards/LeaderboardsService")

const Data = AccountData.Server

const function run(_: unknown, userId: number, confirm: boolean): string
	if userId <= 0 then
		return "That is not a user ID."
	end
	if not confirm then
		return `Nothing erased. Run it again with confirm set to true if you mean it -- `
			.. `everything saved for {userId} goes, and it cannot be undone.`
	end

	if const present = Players:GetPlayerByUserId(userId) then
		return `{present.Name} is in this server. Their session would save over the erasure, `
			.. "so remove them first and run this again."
	end

	const erased, reason = Data.Erase(userId)
	if not erased then
		return `Could not finish erasing {userId}: {reason or "no reason given"}. `
			.. "Run it again; it carries on from where it stopped."
	end
	if not LeaderboardsService.eraseAsync(userId) then
		return `Erased everything saved for {userId} except some fastest times, `
			.. "which Roblox refused for now. Run it again to finish them."
	end
	return `Erased everything saved for {userId}.`
end

return run
