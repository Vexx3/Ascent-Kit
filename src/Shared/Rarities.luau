const ConfigTypes = require("@Shared/ConfigTypes")
const EconomyConfig = require("@Config/Economy")

export type Rarity = ConfigTypes.Rarity

const ORDER = {
	Uncommon = 1,
	Rare = 2,
	Epic = 3,
	Legendary = 4,
	Mythic = 5,
}

const Rarities = {}

function Rarities.is(value: unknown): boolean
	return type(value) == "string" and ORDER[value] ~= nil
end

function Rarities.getRank(rarity: string): number
	return ORDER[rarity] or math.huge
end

function Rarities.getColor(rarity: string): Color3
	return EconomyConfig.rarityColors[rarity] or Color3.new(1, 1, 1)
end

return Rarities
