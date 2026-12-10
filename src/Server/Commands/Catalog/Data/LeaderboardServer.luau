const Players = game:GetService("Players")

const AccountData = require("@Shared/Accounts/AccountData")

const Data = AccountData.Server

const BOARDS: { [string]: string } = {
	towers = "Towers",
	alljumps = "AllJumps",
	aj = "AllJumps",
	elo = "Elo",
}

const function run(_: unknown, board: string, count: number): string
	const name = BOARDS[string.lower(board)]
	if name == nil then
		return `No such board "{board}". Try Towers, AllJumps or Elo.`
	end

	const entries = Data.GetLeaderboard(name, math.clamp(count, 1, 100))
	if #entries == 0 then
		return `{name} has no entries yet. Scribe fills a board on its first refresh, `
			.. "and a brand new store starts empty."
	end

	const lines = { `{name}, top {#entries}:` }
	for _, entry in entries do
		table.insert(lines, `  #{entry.Rank}  {entry.Name}  {entry.Score}`)
	end

	const ranked: { string } = {}
	for _, player in Players:GetPlayers() do
		const rank = Data.GetMyRank(player, name)
		if rank ~= nil then
			table.insert(ranked, `  #{rank}  {player.Name}`)
		end
	end
	if #ranked > 0 then
		table.insert(lines, "In this server:")
		for _, line in ranked do
			table.insert(lines, line)
		end
	end

	return table.concat(lines, "\n")
end

return run
