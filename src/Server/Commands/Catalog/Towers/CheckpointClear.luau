const CheckpointClear = {
	Name = "checkpoint-clear",
	Aliases = { "clearcheckpoint" },
	Description = "Clears saved Practice or All-jumping checkpoints for one or more players.",
	Group = "Towers",
	Args = {
		{
			Type = "players",
			Name = "Players",
			Description = "Players whose temporary checkpoints should be cleared.",
		},
	},
}

return CheckpointClear
