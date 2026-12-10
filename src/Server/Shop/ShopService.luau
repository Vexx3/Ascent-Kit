const LogService = game:GetService("LogService")
const Players = game:GetService("Players")

const AccountData = require("@Shared/Accounts/AccountData")
const BlinkServer = require("@ServerNetwork/BlinkServer")
const CharacterSpawns = require("@Server/Accounts/CharacterSpawns")
const ClientInput = require("@Shared/ClientInput")
const ConfigTypes = require("@Shared/ConfigTypes")
const Cooldown = require("@Server/Cooldown")
const EconomyConfig = require("@Config/Economy")
const EconomyFeatures = require("@Shared/Shop/EconomyFeatures")
const Events = require("@Server/Events")
const Featured = require("@Shared/Shop/Featured")
const Formatting = require("@Shared/Formatting")
const MessagesConfig = require("@Config/Messages")
const PermanentTools = require("@Server/Shop/PermanentTools")
const ProjectConfig = require("@Config/Project")
const Rarities = require("@Shared/Rarities")
const Scribe = require("@Packages/scribe")
const ShopTypes = require("@Shared/Shop/ShopTypes")

type PublicItem = ShopTypes.PublicItem
type PurchaseResult = ShopTypes.PurchaseResult
type ShopItem = ConfigTypes.ShopItem
type ShopState = ShopTypes.State

const Data = AccountData.Server
const ShopConfig = EconomyConfig.shop

const WARN_BEFORE_SECONDS = EconomyConfig.shop.featured.refreshWarning or 30
const NOTICE_SECONDS = 6
const SHOP_CATEGORIES = { Items = true, Trails = true, Auras = true }

const stateRequests = Cooldown.burst(10, 5)
const purchaseRequests = Cooldown.burst(10, 5)
local started = false

const ShopService = {}

const function getState(player: Player?): (number, { string }, boolean)
	if player == nil or Data.GetState(player) ~= "Ready" then
		return 0, {}, false
	end
	const data = Data.Get(player)
	return data.tickets.Get(), table.clone(data.ownedShopItems.Get()), true
end

const function makeResult(
	success: boolean,
	code: string,
	message: string,
	player: Player
): PurchaseResult
	const tickets, ownedShopItems = getState(player)
	return {
		success = success,
		code = code,
		message = message,
		tickets = tickets,
		ownedShopItems = ownedShopItems,
	}
end

const function getToolTemplate(item: ShopItem): Tool?
	return PermanentTools.findToolTemplate(item.template or item.name)
end

const function iconFor(item: ShopItem): string
	const tool = if item.category == "Items" then getToolTemplate(item) else nil
	if tool ~= nil then
		const texture = tool.TextureContent
		const uri = texture.Uri
		if texture.SourceType == Enum.ContentSourceType.Uri and uri ~= nil and uri ~= "" then
			return uri
		end
	end
	return item.icon or ""
end

const function validateItem(itemId: string, item: ShopItem?): (boolean, string)
	if item == nil then
		return false, `There is no shop item "{itemId}".`
	end
	if item.price < 1 or item.price % 1 ~= 0 then
		return false, `Shop item "{itemId}" needs a positive whole-number price.`
	end
	if item.category == "Items" and getToolTemplate(item) == nil then
		return false, `Tool template "{item.template or item.name}" is missing.`
	end
	if item.category ~= "Items" and not EconomyFeatures.cosmeticCategoryEnabled(item.category) then
		return false, `{item.category} are turned off in Config > Economy.`
	end
	if item.category ~= "Items" and EconomyConfig.cosmetics[item.category][itemId] == nil then
		return false, `Cosmetic "{item.category}.{itemId}" is missing.`
	end
	return true, ""
end

const function applyItemGrant(player: Player, itemId: string): ()
	const item = ShopConfig.items[itemId]
	if item == nil or item.category ~= "Items" then
		return
	end
	const template = getToolTemplate(item)
	if template ~= nil then
		PermanentTools.grant(player, template, `TicketShop:{itemId}`, "TicketShop")
	end
end

function ShopService.grantItem(player: Player, itemId: string): (boolean, string)
	const item = ShopConfig.items[itemId]
	const valid, reason = validateItem(itemId, item)
	if not valid or item == nil then
		return false, reason
	end
	if Data.GetState(player) ~= "Ready" then
		return false, `{player.Name}'s data is not ready.`
	end
	if Data.Get(player).ownedShopItems.Has(itemId) then
		return false, `{player.Name} already owns {item.name}.`
	end

	const success, message = Data.Transaction(player, function()
		const accessor = Data.Get(player)
		if not accessor.ownedShopItems.Add(itemId) then
			error("already owned")
		end
		if item.category == "Trails" then
			accessor.ownedCosmetics.Trails.Add(itemId)
		elseif item.category == "Auras" then
			accessor.ownedCosmetics.Auras.Add(itemId)
		end
	end)
	if not success then
		return false, `Could not grant {item.name}: {tostring(message)}`
	end

	applyItemGrant(player, itemId)
	return true, `Granted {item.name} to {player.Name}.`
end

function ShopService.revokeItem(player: Player, itemId: string): (boolean, string)
	const item = ShopConfig.items[itemId]
	if item == nil then
		return false, `There is no shop item "{itemId}".`
	end
	if Data.GetState(player) ~= "Ready" then
		return false, `{player.Name}'s data is not ready.`
	end
	if not Data.Get(player).ownedShopItems.Has(itemId) then
		return false, `{player.Name} does not own {item.name}.`
	end

	const success, message = Data.Transaction(player, function()
		Data.Get(player).ownedShopItems.Remove(itemId)
	end)
	if not success then
		return false, `Could not take {item.name}: {tostring(message)}`
	end

	if item.category == "Items" then
		PermanentTools.revoke(player, `TicketShop:{itemId}`)
	end
	return true, `Took {item.name} from {player.Name}.`
end

const function getFeaturedWindow(): ShopTypes.FeaturedWindow
	const currentTime = os.time()
	const startedAt, duration = Featured.getWindow(currentTime)
	return {
		serverTime = currentTime,
		refreshStartedAt = startedAt,
		refreshEndsAt = startedAt + duration,
		seed = startedAt,
		discountPercent = Featured.getDiscountPercent(),
	}
end

-- Recomputed here rather than trusted. The price the client sends is only
-- ever a ceiling: see `purchase`.
const function getCurrentPrice(itemId: string, item: ConfigTypes.ShopItem): number
	const seed = Featured.getWindow(os.time())
	return Featured.getPrice(item, Featured.isFeatured(itemId, seed))
end

const function getCatalog(): { [string]: PublicItem }
	const result: { [string]: PublicItem } = {}
	for itemId, item in ShopConfig.items do
		-- The network sends category and rarity as fixed lists and errors on
		-- anything else, which would stop the shop loading for everyone. The
		-- startup report names the item.
		if not SHOP_CATEGORIES[item.category] or not Rarities.is(item.rarity) then
			continue
		end
		if
			item.category ~= "Items" and not EconomyFeatures.cosmeticCategoryEnabled(item.category)
		then
			continue
		end
		result[itemId] = {
			name = item.name,
			description = item.description,
			price = item.price,
			category = item.category,
			rarity = item.rarity,
			icon = iconFor(item),
			featuredOnly = item.featuredOnly,
		}
	end
	return result
end

const function getShopState(player: Player, _data: nil?): ShopState
	const tickets, ownedShopItems, ready =
		getState(if stateRequests.allow(player) then player else nil)
	return {
		success = ready,
		tickets = tickets,
		ownedShopItems = ownedShopItems,
		items = getCatalog(),
		featured = getFeaturedWindow(),
	}
end

function ShopService.applyOwnedGrants(player: Player): ()
	if Data.GetState(player) ~= "Ready" then
		return
	end
	for _, itemId in Data.Get(player).ownedShopItems.Get() do
		applyItemGrant(player, itemId)
	end
end

const function purchase(player: Player, itemId: string, shownPrice: number): PurchaseResult
	const messages = MessagesConfig.shop
	if type(itemId) ~= "string" or itemId == "" or #itemId > 64 then
		return makeResult(false, "InvalidItem", messages.unavailable, player)
	end
	if not purchaseRequests.allow(player) then
		return makeResult(false, "TooSoon", messages.tooSoon, player)
	end
	const item = ShopConfig.items[itemId]
	const valid, reason = validateItem(itemId, item)
	if not valid or item == nil then
		if item ~= nil then
			warn(`The ticket shop could not sell {itemId}: {reason}`)
		end
		return makeResult(false, "ItemUnavailable", messages.unavailable, player)
	end

	if Data.GetState(player) ~= "Ready" then
		return makeResult(false, "DataNotReady", messages.dataStillLoading, player)
	end
	if Data.Get(player).ownedShopItems.Has(itemId) then
		return makeResult(false, "AlreadyOwned", messages.alreadyOwned, player)
	end
	const price = getCurrentPrice(itemId, item)
	if not ClientInput.isFinite(shownPrice) or price > shownPrice then
		return makeResult(false, "PriceChanged", messages.priceChanged, player)
	end

	const success, message = Data.Purchase(player, {
		Cost = { Path = "tickets", Amount = price },
		Category = "TicketShop",
		ItemId = itemId,
		-- Ownership is the duplicate guard inside this transaction. An item ID
		-- as an idempotency key also skips legitimate purchases after revocation.
		Grant = function(accessor)
			if not accessor.ownedShopItems.Add(itemId) then
				error("already owned")
			end
			if item.category == "Trails" then
				accessor.ownedCosmetics.Trails.Add(itemId)
			elseif item.category == "Auras" then
				accessor.ownedCosmetics.Auras.Add(itemId)
			end
		end,
	})

	if not success then
		if message ~= nil and string.find(message, "already owned", 1, true) then
			return makeResult(false, "AlreadyOwned", messages.alreadyOwned, player)
		end
		if message == Scribe.PurchaseReason.InsufficientFunds then
			const notEnough =
				Formatting.fill(messages.notEnough, { Currency = ProjectConfig.currencyWordPlural })
			return makeResult(false, "NotEnoughTickets", notEnough, player)
		end
		LogService:Warn(
			"Ticket shop purchase failed for {player}: {reason}",
			{ player = player.Name, userId = player.UserId, reason = tostring(message) }
		)
		return makeResult(false, "StoreError", messages.failed, player)
	end

	applyItemGrant(player, itemId)
	Events.shopPurchased:Fire(player, itemId, price)
	return makeResult(
		true,
		"Purchased",
		Formatting.fill(messages.purchased, { Item = item.name }),
		player
	)
end

const function regrant(player: Player): ()
	task.defer(ShopService.applyOwnedGrants, player)
end

const function addPlayer(player: Player): ()
	if player.Character ~= nil then
		regrant(player)
	end
end

const function announceRotationsAsync(): ()
	while true do
		const startedAt, duration = Featured.getWindow(os.time())
		const endsAt = startedAt + duration

		if WARN_BEFORE_SECONDS > 0 and duration > WARN_BEFORE_SECONDS then
			const untilWarning = endsAt - WARN_BEFORE_SECONDS - os.time()
			if untilWarning > 0 then
				task.wait(untilWarning)
			end
			const remaining = endsAt - os.time()
			if remaining > 0 then
				const text = Formatting.fill(
					MessagesConfig.shopRotation.warning,
					{ time = `{remaining} seconds` }
				)
				BlinkServer.ClientNotification.FireAll(text, NOTICE_SECONDS)
			end
		end

		const untilRotation = endsAt - os.time()
		if untilRotation > 0 then
			task.wait(untilRotation)
		end
		BlinkServer.ClientNotification.FireAll(
			MessagesConfig.shopRotation.refreshed,
			NOTICE_SECONDS
		)

		if os.time() < endsAt then
			task.wait(endsAt - os.time() + 1)
		end
	end
end

function ShopService.start(): ()
	if started then
		return
	end
	started = true
	if Featured.enabled() then
		task.spawn(announceRotationsAsync)
	end
	BlinkServer.GetTicketShopState.On(getShopState)
	BlinkServer.PurchaseTicketShopItem.On(purchase)
	CharacterSpawns.each(regrant)
	Players.PlayerAdded:Connect(addPlayer)
	for _, player in Players:GetPlayers() do
		addPlayer(player)
	end
end

return ShopService
