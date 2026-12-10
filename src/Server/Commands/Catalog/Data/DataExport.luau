const DataExport = {
	Name = "data-export",
	Aliases = { "dataexport" },
	Description = "Prints everything saved for a user ID, as JSON. For answering a "
		.. "player's request for their own data.",
	Group = "Data",
	Args = {
		{
			Type = "integer",
			Name = "UserId",
			Description = "The Roblox user ID to export. Works whether or not they are here.",
		},
	},
}

return DataExport
