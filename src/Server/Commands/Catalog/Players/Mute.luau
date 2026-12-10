const Mute = {
	Name = "mute",
	Description = "Stops players chatting, for some minutes or until they leave this server.",
	Group = "Moderation",
	Args = {
		{
			Type = "players",
			Name = "Players",
			Description = "Players to mute. Staff of your role or above are refused.",
		},
		{
			Type = "number",
			Name = "Minutes",
			Description = "How long. 0 is until they leave this server.",
			Default = 0,
		},
	},
}

return Mute
