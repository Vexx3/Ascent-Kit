const AccountData = require("@Shared/Accounts/AccountData")
const ConfigTypes = require("@Shared/ConfigTypes")
const CosmeticUnlocks = require("@Server/Cosmetics/CosmeticUnlocks")
const CosmeticsService = require("@Server/Cosmetics/CosmeticsService")
const DataCommands = require("@Server/Commands/DataCommands")

type CosmeticCategory = ConfigTypes.CosmeticCategory

const Data = AccountData.Server

const function run(
	_: unknown,
	player: Player,
	category: CosmeticCategory,
	cosmeticId: string
): string
	const item = CosmeticUnlocks.getCosmetic(category, cosmeticId)
	if item == nil then
		return `{category}.{cosmeticId} is not configured.`
	end
	const state = Data.GetState(player)
	if state ~= "Ready" then
		return `{player.Name}'s Scribe data is {state}.`
	end
	if not CosmeticsService.revokePlayerCosmetic(player, category, cosmeticId) then
		return `{player.Name} does not have a permanent grant for {item.name}.`
	end
	return `Revoked the permanent {item.name} grant from {player.Name}.{DataCommands.saveNoteAsync(
		player
	)}`
end

return run
