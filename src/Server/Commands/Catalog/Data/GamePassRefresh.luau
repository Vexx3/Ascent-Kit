const GamePassRefresh = {
	Name = "gamepass-refresh",
	Aliases = { "checkgamepass" },
	Description = "Refreshes a player's ownership of an enabled configured game pass.",
	Group = "Data",
	Args = {
		{
			Type = "player",
			Name = "Player",
			Description = "Player whose ownership should be checked.",
		},
		{
			Type = "gamePass",
			Name = "GamePass",
			Description = "Enabled key from Config > GamePasses.",
		},
	},
}

return GamePassRefresh
