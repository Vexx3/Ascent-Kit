const GamePassGrant = {
	Name = "gamepass-grant",
	Aliases = { "grantpass" },
	Description = "Gives a player a game pass for free, exactly as if they had bought it.",
	Group = "Rewards",
	Args = {
		{
			Type = "player",
			Name = "Player",
			Description = "Player who should own the pass.",
		},
		{
			Type = "gamePass",
			Name = "GamePass",
			Description = "Enabled key from Config > GamePasses.",
		},
	},
}

return GamePassGrant
