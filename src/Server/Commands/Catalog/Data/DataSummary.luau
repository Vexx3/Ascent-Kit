const DataSummary = {
	Name = "data-summary",
	Aliases = { "playerdata" },
	Description = "Shows a safe summary of a player's loaded Scribe data and save state.",
	Group = "Info",
	Args = {
		{
			Type = "player",
			Name = "Player",
			Description = "Player whose loaded data should be summarized.",
		},
	},
}

return DataSummary
