const ConfigTypes = require("@Shared/ConfigTypes")
const EconomyConfig = require("@Config/Economy")
const GamePassesConfig = require("@Config/GamePasses")
const WorldsConfig = require("@Config/Worlds")

type CosmeticCategory = ConfigTypes.CosmeticCategory

const EconomyFeatures = {}

function EconomyFeatures.ticketsEnabled(): boolean
	return EconomyConfig.enabled.tickets
end

function EconomyFeatures.shopEnabled(): boolean
	return EconomyConfig.enabled.tickets and EconomyConfig.enabled.shop
end

function EconomyFeatures.cosmeticCategoryEnabled(category: CosmeticCategory): boolean
	if not EconomyConfig.enabled.cosmetics then
		return false
	end
	return EconomyConfig.enabled.cosmeticCategories[category] ~= false
end

function EconomyFeatures.gamePassActive(pass: ConfigTypes.GamePass): boolean
	return pass.disabled ~= true and pass.id > 0
end

function EconomyFeatures.giftProductId(pass: ConfigTypes.GamePass): number?
	const productId = pass.giftProductId
	if not EconomyFeatures.gamePassActive(pass) or productId == nil or productId <= 0 then
		return nil
	end
	return productId
end

function EconomyFeatures.personalServersPass(): (string?, number?)
	for name, pass in GamePassesConfig do
		if EconomyFeatures.gamePassActive(pass) and pass.kind == "PersonalServers" then
			return name, pass.id
		end
	end
	return nil, nil
end

function EconomyFeatures.personalServersEnabled(): boolean
	return WorldsConfig.personalServers.enabled ~= false
end

function EconomyFeatures.personalServersFree(): boolean
	const personal = WorldsConfig.personalServers
	return personal ~= nil and personal.free == true
end

function EconomyFeatures.cosmeticsEnabled(): boolean
	return EconomyFeatures.cosmeticCategoryEnabled("Trails")
		or EconomyFeatures.cosmeticCategoryEnabled("Auras")
end

return EconomyFeatures
