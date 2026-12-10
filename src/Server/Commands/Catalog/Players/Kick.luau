type CommandArgument = {
	Type: string,
	Name: string,
	Description: string,
	Default: unknown?,
}

const arguments: { CommandArgument } = {
	{
		Type = "players",
		Name = "Players",
		Description = "Players to remove. Staff of your role or above are refused.",
	},
	{
		Type = "string",
		Name = "Reason",
		Description = "Shown to them as they leave. Quote it if it has spaces.",
		Default = "",
	},
}

const Kick = {
	Name = "kick",
	Description = "Removes players from this server, with a reason they can read.",
	Group = "Moderation",
	Args = arguments,
}

return Kick
