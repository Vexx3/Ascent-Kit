const RecountBadges = {
	Name = "recount-badges",
	Aliases = { "recount" },
	Description = "Resets a player's tower completions and refills them from the badges they own. "
		.. "For recovering lost data.",
	Group = "Data",
	Args = {
		{
			Type = "player",
			Name = "Player",
			Description = "The player whose completions should be rebuilt.",
		},
	},
}

return RecountBadges
