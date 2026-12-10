const TowerMarker = {
	Name = "tower-marker",
	Aliases = { "tpmarker" },
	Description = "Teleports one or more players to a configured marker.",
	Group = "Towers",
	Args = {
		{
			Type = "players",
			Name = "Players",
			Description = "Players who should be teleported.",
		},
		{
			Type = "marker",
			Name = "Marker",
			Description = "Marker name under Workspace.Markers.",
		},
	},
}

return TowerMarker
