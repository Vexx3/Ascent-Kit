const TowerRevoke = {
	Name = "tower-revoke",
	Aliases = { "revoketower" },
	Description = "Takes a tower completion away, with its points and Elo. Badges stay.",
	Group = "Rewards",
	Args = {
		{
			Type = "player",
			Name = "Player",
			Description = "Player to take the completion from.",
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

return TowerRevoke
