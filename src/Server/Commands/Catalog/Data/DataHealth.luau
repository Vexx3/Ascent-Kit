const DataHealth = {
	Name = "data-health",
	Aliases = { "datahealth", "datastats" },
	Description = "Reports what Scribe thinks of the data service: health, timings, "
		.. "DataStore budget, and recent problems.",
	Group = "Data",
	Args = {
		{
			Type = "integer",
			Name = "Problems",
			Description = "How many recent warnings and errors to list.",
			Default = 5,
		},
	},
}

return DataHealth
