const Freeze = {
	Name = "freeze",
	Description = "Holds players where they stand, through respawns, until unfrozen.",
	Group = "Moderation",
	Args = {
		{
			Type = "players",
			Name = "Players",
			Description = "Players to freeze. Staff of your role or above are refused.",
		},
	},
}

return Freeze
