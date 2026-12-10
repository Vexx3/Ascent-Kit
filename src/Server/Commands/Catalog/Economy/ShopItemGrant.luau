const ShopItemGrant = {
	Name = "shop-item-grant",
	Aliases = { "grantshopitem" },
	Description = "Permanently grants a configured ticket-shop item without charging tickets.",
	Group = "Rewards",
	Args = {
		{
			Type = "player",
			Name = "Player",
			Description = "Player who should receive the item.",
		},
		{
			Type = "shopItem",
			Name = "Item",
			Description = "Configured ticket-shop item ID.",
		},
	},
}

return ShopItemGrant
