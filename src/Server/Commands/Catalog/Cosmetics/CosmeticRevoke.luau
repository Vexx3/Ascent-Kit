const CosmeticRevoke = {
	Name = "cosmetic-revoke",
	Aliases = { "revokecosmetic" },
	Description = "Removes a permanently granted cosmetic from a player.",
	Group = "Rewards",
	Args = {
		{
			Type = "player",
			Name = "Player",
			Description = "Player whose permanent cosmetic grant should be removed.",
		},
		{
			Type = "cosmeticCategory",
			Name = "Category",
			Description = "Trails or Auras.",
		},
		{
			Type = "cosmetic",
			Name = "Cosmetic",
			Description = "Configured cosmetic ID.",
		},
	},
}

return CosmeticRevoke
