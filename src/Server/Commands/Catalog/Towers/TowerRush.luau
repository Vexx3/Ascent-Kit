const TowerRush = {
	Name = "tower-rush",
	Aliases = { "loadrush", "startrush" },
	Description = "Starts a configured tower rush for one or more players.",
	Group = "Towers",
	Args = {
		{
			Type = "players",
			Name = "Players",
			Description = "Players who should start the rush.",
		},
		{
			Type = "towerRush",
			Name = "Rush",
			Description = "Configured tower-rush ID.",
		},
	},
}

return TowerRush
