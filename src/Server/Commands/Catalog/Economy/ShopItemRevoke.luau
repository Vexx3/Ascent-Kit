const ShopItemRevoke = {
	Name = "shop-item-revoke",
	Aliases = { "revokeshopitem" },
	Description = "Takes a ticket-shop item back, with no refund.",
	Group = "Rewards",
	Args = {
		{
			Type = "player",
			Name = "Player",
			Description = "Player to take the item from.",
		},
		{
			Type = "shopItem",
			Name = "Item",
			Description = "Configured ticket-shop item ID.",
		},
	},
}

return ShopItemRevoke
