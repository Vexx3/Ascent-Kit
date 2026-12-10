const GiveBadge = {
	Name = "give-badge",
	Aliases = { "givebadge" },
	Description = "Awards a Roblox badge to selected players.",
	Group = "Rewards",
	Args = {
		{
			Type = "players",
			Name = "Players",
			Description = "Players who should receive the badge.",
		},
		{
			Type = "positiveInteger",
			Name = "Badge ID",
			Description = "Roblox badge asset ID.",
		},
	},
}

return GiveBadge
