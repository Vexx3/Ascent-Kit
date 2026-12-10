const CosmeticsService = require("@Server/Cosmetics/CosmeticsService")
const DataCommands = require("@Server/Commands/DataCommands")
const EconomyConfig = require("@Config/Economy")
const ShopService = require("@Server/Shop/ShopService")

const function run(_: unknown, player: Player, itemId: string): string
	const revoked, message = ShopService.revokeItem(player, itemId)
	if not revoked then
		return message
	end

	const item = EconomyConfig.shop.items[itemId]
	if item ~= nil and (item.category == "Trails" or item.category == "Auras") then
		CosmeticsService.revokePlayerCosmetic(player, item.category, itemId)
	end
	return `{message}{DataCommands.saveNoteAsync(player)}`
end

return run
