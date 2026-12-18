const ConfigTypes = require("@Shared/ConfigTypes")

export type PublicItem = {
	name: string,
	description: string,
	price: number,
	category: ConfigTypes.ShopCategory,
	rarity: ConfigTypes.Rarity,
	icon: string,
	featuredOnly: boolean?,
}

export type PurchaseResult = {
	success: boolean,
	code: string,
	message: string,
	tickets: number,
	ownedShopItems: { string },
}

return nil
