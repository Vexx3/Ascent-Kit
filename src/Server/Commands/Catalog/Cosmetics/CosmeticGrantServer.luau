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

	const owned = if category == "Trails"
		then Data.Get(player).ownedCosmetics.Trails.Has(cosmeticId)
		else Data.Get(player).ownedCosmetics.Auras.Has(cosmeticId)
	if owned then
		return `{player.Name} already permanently owns {item.name}.`
	end
	if not CosmeticsService.unlockPlayerCosmetic(player, category, cosmeticId) then
		return `Could not grant {item.name} to {player.Name}.`
	end
	return `Granted {item.name} to {player.Name}.{DataCommands.saveNoteAsync(player)}`
end

return run
