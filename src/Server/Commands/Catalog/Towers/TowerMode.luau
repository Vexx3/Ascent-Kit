const TowerMode = {
	Name = "tower-mode",
	Aliases = { "setmode" },
	Description = "Changes a player's tower mode and reloads their active run when needed.",
	Group = "Towers",
	Args = {
		{
			Type = "players",
			Name = "Players",
			Description = "Players whose tower mode should change.",
		},
		{
			Type = "towerMode",
			Name = "Mode",
			Description = "Normal, Practice, or AllJumps.",
		},
	},
}

return TowerMode
