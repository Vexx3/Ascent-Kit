const TicketsAdd = {
	Name = "tickets-add",
	Aliases = { "addtickets" },
	Description = "Adds tickets to a player. Use a negative amount to take them away.",
	Group = "Rewards",
	Args = {
		{
			Type = "player",
			Name = "Player",
			Description = "Player whose balance should change.",
		},
		{
			Type = "integer",
			Name = "Amount",
			Description = "Whole number from -1,000,000 to 1,000,000. Negative takes tickets away.",
		},
	},
}

return TicketsAdd
