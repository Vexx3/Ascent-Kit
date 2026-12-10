const TowerGrant = {
	Name = "tower-grant",
	Aliases = { "granttower" },
	Description = "Gives a player a tower completion, with its points and Elo, but no badge.",
	Group = "Rewards",
	Args = {
		{
			Type = "player",
			Name = "Player",
			Description = "Player who should have beaten the tower.",
		},
		{
			Type = "anyTower",
			Name = "Tower",
			Description = "Any tower in Config > Towers, from any Area.",
		},
		{
			Type = "completionMode",
			Name = "Mode",
			Description = "Normal or AllJumps.",
			Default = "Normal",
		},
	},
}

return TowerGrant
