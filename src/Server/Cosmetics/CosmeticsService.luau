const LogService = game:GetService("LogService")
const Players = game:GetService("Players")

const AccountData = require("@Shared/Accounts/AccountData")
const AccountTypes = require("@Shared/Accounts/AccountTypes")
const BlinkServer = require("@ServerNetwork/BlinkServer")
const CharacterSpawns = require("@Server/Accounts/CharacterSpawns")
const ConfigTypes = require("@Shared/ConfigTypes")
const Cooldown = require("@Server/Cooldown")
const CosmeticAssets = require("@Server/Cosmetics/CosmeticAssets")
const CosmeticTypes = require("@Shared/Cosmetics/CosmeticTypes")
const CosmeticUnlocks = require("@Server/Cosmetics/CosmeticUnlocks")
const EconomyFeatures = require("@Shared/Shop/EconomyFeatures")
const MessagesConfig = require("@Config/Messages")
const PreviewRig = require("@Server/Cosmetics/PreviewRig")

type CosmeticCategory = ConfigTypes.CosmeticCategory
type CosmeticItem = ConfigTypes.CosmeticItem
type CosmeticSlot = ConfigTypes.CosmeticSlot
type EquippedCosmetics = CosmeticTypes.EquippedCosmetics
type PlayerData = AccountTypes.PlayerData
type PublicCatalog = CosmeticTypes.PublicCatalog
type PublicCosmetic = CosmeticTypes.PublicCosmetic

type CosmeticsState = CosmeticTypes.State
type CosmeticsResult = CosmeticTypes.Result

const Data = AccountData.Server
const stateRequests = Cooldown.burst(10, 5)
const equipRequests = Cooldown.burst(10, 5)
const equipBusy: { [Player]: boolean? } = {}
local started = false

const CosmeticsService = {}

const function getCleanEquippedAsync(player: Player, data: PlayerData): (EquippedCosmetics, boolean)
	const equipped: EquippedCosmetics = {
		Trail = data.equippedCosmetics.Trail,
		Aura = data.equippedCosmetics.Aura,
	}
	local changed = false

	const trail = equipped.Trail
	if trail ~= nil and CosmeticUnlocks.isUnlockedAsync(player, data, "Trails", trail) == false then
		equipped.Trail = nil
		changed = true
	end
	const aura = equipped.Aura
	if aura ~= nil and CosmeticUnlocks.isUnlockedAsync(player, data, "Auras", aura) == false then
		equipped.Aura = nil
		changed = true
	end

	return equipped, changed
end

const function ensureValidEquippedAsync(player: Player, data: PlayerData): PlayerData
	const equipped, changed = getCleanEquippedAsync(player, data)
	if not changed then
		return data
	end

	const success, message = pcall(function()
		Data.Get(player).equippedCosmetics.Set(equipped)
	end)
	if not success then
		LogService:Warn(
			"Could not clean equipped Cosmetics for {player}: {reason}",
			{ player = player.Name, userId = player.UserId, reason = tostring(message) }
		)
		return data
	end
	return AccountData.read(player) or data
end

const function equippedIn(equipped: EquippedCosmetics, slot: CosmeticSlot): string?
	return if slot == "Trail" then equipped.Trail else equipped.Aura
end

const function getPublicCategoryAsync(
	player: Player,
	data: PlayerData,
	category: CosmeticCategory
): { [string]: PublicCosmetic }
	const result: { [string]: PublicCosmetic } = {}
	const slot = CosmeticUnlocks.getSlot(category)
	for cosmeticId, item in CosmeticUnlocks.getCategoryItems(category) do
		result[cosmeticId] = {
			id = cosmeticId,
			name = item.name,
			category = category,
			rarity = item.rarity,
			hint = CosmeticUnlocks.getHint(item),
			unlocked = CosmeticUnlocks.isUnlockedAsync(player, data, category, cosmeticId, item)
				== true,
			equipped = equippedIn(data.equippedCosmetics, slot) == cosmeticId,
		}
	end
	return result
end

const function getPublicCatalogAsync(player: Player, data: PlayerData): PublicCatalog
	return {
		Trails = getPublicCategoryAsync(player, data, "Trails"),
		Auras = getPublicCategoryAsync(player, data, "Auras"),
	}
end

const EMPTY_STATE: CosmeticsState = {
	success = false,
	catalog = { Trails = {}, Auras = {} },
	equippedCosmetics = { Trail = nil, Aura = nil },
}

const function getCosmeticsStateAsync(player: Player): CosmeticsState
	local data = AccountData.read(player)
	if data == nil then
		return EMPTY_STATE
	end

	data = ensureValidEquippedAsync(player, data)
	return {
		success = true,
		catalog = getPublicCatalogAsync(player, data),
		equippedCosmetics = data.equippedCosmetics,
	}
end

const function requestState(player: Player, _data: nil?): CosmeticsState
	if not stateRequests.allow(player) then
		return EMPTY_STATE
	end
	return getCosmeticsStateAsync(player)
end

const function refuse(code: string, message: string): CosmeticsResult
	return { success = false, code = code, message = message, state = nil }
end

const function sendStateAsync(player: Player, state: CosmeticsState?): ()
	const current = state or getCosmeticsStateAsync(player)
	-- Working the state out can yield past a player leaving, and firing to one
	-- who has gone makes Blink keep a buffer for them it never frees.
	if player.Parent == Players then
		BlinkServer.CosmeticsStateUpdate.Fire(player, current)
	end
end

function CosmeticsService.unlockPlayerCosmetic(
	player: Player,
	category: CosmeticCategory,
	cosmeticId: string
): boolean
	if not EconomyFeatures.cosmeticCategoryEnabled(category) then
		return false
	end
	if
		CosmeticUnlocks.getCosmetic(category, cosmeticId) == nil
		or Data.GetState(player) ~= "Ready"
	then
		return false
	end

	local unlocked = false
	const success, message = Data.Transaction(player, function()
		const owned = if category == "Trails"
			then Data.Get(player).ownedCosmetics.Trails
			else Data.Get(player).ownedCosmetics.Auras
		unlocked = owned.Add(cosmeticId)
	end)
	if not success then
		LogService:Warn("Could not unlock {category}.{cosmetic} for {player}: {reason}", {
			category = category,
			cosmetic = cosmeticId,
			player = player.Name,
			userId = player.UserId,
			reason = tostring(message),
		})
		return false
	end
	if unlocked then
		sendStateAsync(player)
	end
	return unlocked
end

function CosmeticsService.revokePlayerCosmetic(
	player: Player,
	category: CosmeticCategory,
	cosmeticId: string
): boolean
	if
		CosmeticUnlocks.getCosmetic(category, cosmeticId) == nil
		or Data.GetState(player) ~= "Ready"
	then
		return false
	end

	local removed = false
	const success, message = Data.Transaction(player, function()
		const accessor = Data.Get(player)
		const owned = if category == "Trails"
			then accessor.ownedCosmetics.Trails
			else accessor.ownedCosmetics.Auras
		removed = owned.Remove(cosmeticId)
	end)
	if not success then
		LogService:Warn("Could not revoke {category}.{cosmetic} from {player}: {reason}", {
			category = category,
			cosmetic = cosmeticId,
			player = player.Name,
			userId = player.UserId,
			reason = tostring(message),
		})
		return false
	end
	if removed then
		CosmeticsService.applyEquipped(player)
		sendStateAsync(player)
	end
	return removed
end

const function applyEquippedCategory(
	player: Player,
	data: PlayerData,
	category: CosmeticCategory,
	apply: (Player, string, CosmeticItem) -> boolean
): ()
	const cosmeticId = equippedIn(data.equippedCosmetics, CosmeticUnlocks.getSlot(category))
	if cosmeticId == nil then
		return
	end
	const item = CosmeticUnlocks.getCosmetic(category, cosmeticId)
	if item ~= nil then
		apply(player, cosmeticId, item)
	end
end

function CosmeticsService.applyEquipped(player: Player): ()
	local data = AccountData.read(player)
	if data == nil or player.Character == nil then
		return
	end
	data = ensureValidEquippedAsync(player, data)

	CosmeticAssets.removeCategoryFromCharacter(player.Character, "Trails")
	CosmeticAssets.removeCategoryFromCharacter(player.Character, "Auras")
	if EconomyFeatures.cosmeticCategoryEnabled("Trails") then
		applyEquippedCategory(player, data, "Trails", CosmeticAssets.applyTrail)
	end
	if EconomyFeatures.cosmeticCategoryEnabled("Auras") then
		applyEquippedCategory(player, data, "Auras", CosmeticAssets.applyAura)
	end
end

function CosmeticsService.setPlayerCosmetic(
	player: Player,
	category: CosmeticCategory,
	cosmeticId: string?
): CosmeticsResult
	const messages = MessagesConfig.cosmetics
	if not EconomyFeatures.cosmeticCategoryEnabled(category) then
		return refuse("InvalidCosmetic", messages.categoryOff)
	end
	if cosmeticId == "" then
		cosmeticId = nil
	end
	if cosmeticId ~= nil and #cosmeticId > 64 then
		return refuse("InvalidCosmetic", messages.invalid)
	end
	if equipBusy[player] or not equipRequests.allow(player) then
		return refuse("Busy", messages.tooSoon)
	end

	equipBusy[player] = true
	const data = AccountData.read(player)
	if data == nil then
		equipBusy[player] = nil
		return refuse("DataNotReady", messages.dataStillLoading)
	end

	const equipped = getCleanEquippedAsync(player, data)
	if cosmeticId ~= nil then
		const unlocked = CosmeticUnlocks.isUnlockedAsync(player, data, category, cosmeticId)
		if unlocked ~= true then
			equipBusy[player] = nil
			return if unlocked == false
				then refuse("Locked", messages.locked)
				else refuse("StoreError", messages.failed)
		end
	end

	if CosmeticUnlocks.getSlot(category) == "Trail" then
		equipped.Trail = cosmeticId
	else
		equipped.Aura = cosmeticId
	end
	const success, message = pcall(function()
		Data.Get(player).equippedCosmetics.Set(equipped)
	end)
	equipBusy[player] = nil
	if not success then
		LogService:Warn(
			"Could not equip cosmetic for {player}: {reason}",
			{ player = player.Name, userId = player.UserId, reason = tostring(message) }
		)
		return refuse("StoreError", messages.failed)
	end

	CosmeticsService.applyEquipped(player)
	const state = getCosmeticsStateAsync(player)
	sendStateAsync(player, state)
	return {
		success = true,
		code = if cosmeticId == nil then "Unequipped" else "Equipped",
		message = if cosmeticId == nil then messages.unequipped else messages.equipped,
		state = state,
	}
end

const function reapply(player: Player): ()
	task.defer(CosmeticsService.applyEquipped, player)
end

const function addPlayer(player: Player): ()
	if player.Character ~= nil then
		reapply(player)
	end
end

const function removePlayer(player: Player): ()
	equipBusy[player] = nil
end

function CosmeticsService.start(): ()
	if started then
		return
	end
	started = true
	BlinkServer.GetCosmeticsState.On(requestState)
	BlinkServer.SetEquippedCosmetic.On(CosmeticsService.setPlayerCosmetic)
	BlinkServer.PreviewCosmetic.On(PreviewRig.buildAsync)
	BlinkServer.StopCosmeticPreview.On(PreviewRig.clear)
	PreviewRig.start()
	CharacterSpawns.each(reapply)
	Players.PlayerAdded:Connect(addPlayer)
	Players.PlayerRemoving:Connect(removePlayer)
	for _, player in Players:GetPlayers() do
		addPlayer(player)
	end
end

return CosmeticsService
