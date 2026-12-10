type CommandArgument = {
	Type: string,
	Name: string,
	Description: string,
	Default: unknown?,
}

const arguments: { CommandArgument } = {
	{
		Type = "integer",
		Name = "UserId",
		Description = "The Roblox user ID to erase.",
	},
	{
		Type = "boolean",
		Name = "Confirm",
		Description = "Must be true. This cannot be undone.",
		Default = false,
	},
}

const DataErase = {
	Name = "data-erase",
	Aliases = { "dataerase" },
	Description = "Permanently deletes everything saved for a user ID, including their "
		.. "leaderboard entries. For answering a deletion request.",
	Group = "Data",
	Args = arguments,
}

return DataErase
