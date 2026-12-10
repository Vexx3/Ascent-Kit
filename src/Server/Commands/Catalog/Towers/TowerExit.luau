const TowerExit = {
	Name = "tower-exit",
	Aliases = { "exittower", "unloadtower" },
	Description = "Safely exits one or more players from their current tower.",
	Group = "Towers",
	Args = {
		{
			Type = "players",
			Name = "Players",
			Description = "Players who should return to the hub spawn.",
		},
	},
}

return TowerExit
