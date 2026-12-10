const GamePassRevoke = {
	Name = "gamepass-revoke",
	Aliases = { "revokepass" },
	Description = "Takes back a game pass given with gamepass-grant. A bought pass cannot be taken.",
	Group = "Rewards",
	Args = {
		{
			Type = "player",
			Name = "Player",
			Description = "Player to take the pass from.",
		},
		{
			Type = "gamePass",
			Name = "GamePass",
			Description = "Enabled key from Config > GamePasses.",
		},
	},
}

return GamePassRevoke
