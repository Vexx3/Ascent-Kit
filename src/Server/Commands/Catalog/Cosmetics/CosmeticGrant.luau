const CosmeticGrant = {
	Name = "cosmetic-grant",
	Aliases = { "grantcosmetic" },
	Description = "Permanently unlocks a configured cosmetic for a player.",
	Group = "Rewards",
	Args = {
		{
			Type = "player",
			Name = "Player",
			Description = "Player who should receive the cosmetic.",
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

return CosmeticGrant
