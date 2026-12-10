const TowerLoad = {
	Name = "tower-load",
	Aliases = { "loadtower" },
	Description = "Loads a configured tower for one or more players.",
	Group = "Towers",
	Args = {
		{
			Type = "players",
			Name = "Players",
			Description = "Players who should enter the tower.",
		},
		{
			Type = "tower",
			Name = "Tower",
			Description = "Configured tower acronym.",
		},
	},
}

return TowerLoad
