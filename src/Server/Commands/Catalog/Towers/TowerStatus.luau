const TowerStatus = {
	Name = "tower-status",
	Aliases = { "towerstate" },
	Description = "Shows the current tower-session state for one or more players.",
	Group = "Towers",
	Args = {
		{
			Type = "players",
			Name = "Players",
			Description = "Players whose tower state should be shown.",
		},
	},
}

return TowerStatus
