const TowerRestart = {
	Name = "tower-restart",
	Aliases = { "restarttower" },
	Description = "Immediately restarts one or more players' current tower runs.",
	Group = "Towers",
	Args = {
		{
			Type = "players",
			Name = "Players",
			Description = "Players whose runs should restart.",
		},
	},
}

return TowerRestart
