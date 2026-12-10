type CommandArgument = {
	Type: string,
	Name: string,
	Description: string,
	Default: unknown?,
}

const arguments: { CommandArgument } = {
	{
		Type = "player",
		Name = "Player",
		Description = "Player to display as the winner.",
	},
	{
		Type = "anyTower",
		Name = "Tower",
		Description = "Tower whose name and difficulty the announcement shows.",
	},
	{
		Type = "number",
		Name = "Time",
		Description = "Displayed completion time in seconds.",
		Default = 0,
	},
	{
		Type = "boolean",
		Name = "GlobalStyle",
		Description = "Use the global-announcement visual style in this server.",
		Default = false,
	},
}

const FakeWin = {
	Name = "fake-win",
	Aliases = { "fakewin" },
	Description = "Previews a win announcement without awarding data, badges, tickets, or tools.",
	Group = "Towers",
	Args = arguments,
}

return FakeWin
