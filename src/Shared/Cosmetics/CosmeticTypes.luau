const ConfigTypes = require("@Shared/ConfigTypes")

export type OwnedCosmetics = {
	Trails: { string },
	Auras: { string },
}

export type EquippedCosmetics = {
	Trail: string?,
	Aura: string?,
}

export type PublicCosmetic = {
	id: string,
	name: string,
	category: ConfigTypes.CosmeticCategory,
	rarity: ConfigTypes.Rarity,
	hint: string,
	unlocked: boolean,
}

export type PublicCatalog = {
	Trails: { [string]: PublicCosmetic },
	Auras: { [string]: PublicCosmetic },
}

export type State = {
	success: boolean,
	catalog: PublicCatalog,
}

export type Result = {
	success: boolean,
	code: string,
	message: string,
}

return nil
