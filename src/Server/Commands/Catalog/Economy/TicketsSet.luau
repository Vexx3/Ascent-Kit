const TicketsSet = {
	Name = "tickets-set",
	Aliases = { "settickets" },
	Description = "Sets a player's ticket balance to a whole number from 0 to 1,000,000,000.",
	Group = "Rewards",
	Args = {
		{
			Type = "player",
			Name = "Player",
			Description = "Player whose balance should be set.",
		},
		{
			Type = "nonNegativeInteger",
			Name = "Balance",
			Description = "New ticket balance.",
		},
	},
}

return TicketsSet
