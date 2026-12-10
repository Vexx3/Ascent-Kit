const AccountData = require("@Shared/Accounts/AccountData")
const Scribe = require("@Packages/scribe")

type SaveInfo = Scribe.SaveInfo

const Data = AccountData.Server

const function run(_: unknown, player: Player): string
	const data = AccountData.read(player)
	if data == nil then
		return `{player.Name}'s Scribe data is {Data.GetState(player)}.`
	end

	const saveInfo = Data.GetSaveInfo(player) :: SaveInfo
	const lastSave = if saveInfo.LastSaveAt == nil
		then "never"
		else `{math.max(0, os.time() - saveInfo.LastSaveAt)}s ago`
	const size = if saveInfo.Size == nil then "unknown" else `{math.floor(saveInfo.Size)} bytes`
	return `{player.Name}: towers={data.towers}, all-jumps={data.allJumps}, tickets={data.tickets}, shop-items={#data.ownedShopItems}, trails={#data.ownedCosmetics.Trails}, auras={#data.ownedCosmetics.Auras}; save={if saveInfo.Dirty
		then "dirty"
		else "clean"}, result={saveInfo.LastResult or "none"}, last={lastSave}, size={size}`
end

return run
