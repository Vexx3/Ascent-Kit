const ItemAssets = require("@Plugin/ItemAssets")
const ItemConfig = require("@Plugin/ItemConfig")

const CosmeticModel = {}

function CosmeticModel.exists(category: string, id: string): boolean
	if ItemConfig.hasCosmetic(category, id) then
		return true
	end
	const instance = ItemAssets.findCosmetic(category, id)
	if instance == nil then
		return false
	end
	const rarity = instance:GetAttribute("Rarity")
	return type(rarity) == "string" and rarity ~= ""
end

return CosmeticModel
