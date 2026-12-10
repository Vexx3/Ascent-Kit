type CommandArgument = {
	Type: string,
	Name: string,
	Description: string,
	Default: unknown?,
}

const arguments: { CommandArgument } = {
	{
		Type = "boolean",
		Name = "Confirm",
		Description = "Must be true before the server closes.",
		Default = false,
	},
	{
		Type = "integer",
		Name = "Seconds",
		Description = "How long to count down first. 0 closes immediately.",
		Default = 60,
	},
	{
		Type = "string",
		Name = "Reason",
		Description = "Shown to players in the countdown. Quote it if it has spaces.",
		Default = "",
	},
}

const Shutdown = {
	Name = "shutdown",
	Description = "Closes only the current server, after a countdown everyone can see.",
	Group = "Server",
	Args = arguments,
}

return Shutdown
