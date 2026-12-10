const DataCommands = require("@Server/Commands/DataCommands")
const ShopService = require("@Server/Shop/ShopService")

const function run(_: unknown, player: Player, itemId: string): string
	const granted, message = ShopService.grantItem(player, itemId)
	if not granted then
		return message
	end
	return `{message}{DataCommands.saveNoteAsync(player)}`
end

return run
