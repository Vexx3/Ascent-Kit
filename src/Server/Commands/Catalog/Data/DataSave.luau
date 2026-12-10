const DataSave = {
	Name = "data-save",
	Aliases = { "savedata" },
	Description = "Saves loaded player data right now. Use * for everyone.",
	Group = "Data",
	Args = {
		{
			Type = "players",
			Name = "Players",
			Description = "Players whose loaded data should be saved.",
		},
	},
}

return DataSave
