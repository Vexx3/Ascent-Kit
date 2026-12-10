type CommandArgument = {
	Type: string,
	Name: string,
	Description: string,
	Default: unknown?,
}

const arguments: { CommandArgument } = {
	{
		Type = "string",
		Name = "Board",
		Description = 'Which board: "Towers", "AllJumps" or "Elo".',
		Default = "Towers",
	},
	{
		Type = "integer",
		Name = "Count",
		Description = "How many places to list.",
		Default = 10,
	},
}

const Leaderboard = {
	Name = "leaderboard",
	Aliases = { "board", "top", "elo-board" },
	Description = "Shows the top of a leaderboard, and where a player sits on it.",
	Group = "Info",
	Args = arguments,
}

return Leaderboard
