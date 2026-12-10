const LogService = game:GetService("LogService")
const MarketplaceService = game:GetService("MarketplaceService")
const Players = game:GetService("Players")

const AccountData = require("@Shared/Accounts/AccountData")
const BlinkServer = require("@ServerNetwork/BlinkServer")
const Cooldown = require("@Server/Cooldown")
const EconomyFeatures = require("@Shared/Shop/EconomyFeatures")
const Formatting = require("@Shared/Formatting")
const GamePassesConfig = require("@Config/GamePasses")
const MessagesConfig = require("@Config/Messages")
const Scribe = require("@Packages/scribe")

type GiftResult = BlinkServer.GiftResult

type Gift = {
	productId: number,
	passName: string,
	recipientName: string,
	openedAt: number,
}

const Data = AccountData.Server
const Messages = MessagesConfig.gifts

const MAX_NAME_LENGTH = 20
const PROMPT_TIMEOUT = 120

const requests = Cooldown.every(2)
const preparing: { [Player]: string? } = {}
const openGifts: { [Player]: Gift? } = {}
const passByProduct: { [string]: string? } = {}
for passName in GamePassesConfig do
	passByProduct[`{passName}Gift`] = passName
end

local started = false

-- Notifications are rich text, and a name a player typed must not be read as
-- markup.
const function fill(template: string, values: { [string]: string }): string
	const escaped: { [string]: string } = {}
	for key, value in values do
		escaped[key] = Formatting.escapeRichText(value)
	end
	return Formatting.fill(template, escaped)
end

-- Most of these follow a yield, and firing to a player who left in it makes
-- Blink keep a buffer for them that it never frees.
const function notify(
	player: Player,
	template: string,
	values: { [string]: string },
	kind: ("Award" | "Purchase")?
): ()
	if player.Parent ~= Players then
		return
	end
	BlinkServer.ClientNotification.Fire(player, fill(template, values), nil, kind)
end

const function refuse(template: string, values: { [string]: string }): GiftResult
	return { sent = false, message = fill(template, values) }
end

const function userIdFromNameAsync(name: string): number?
	const ok, userId = pcall(function()
		return Players:GetUserIdFromNameAsync(name)
	end)
	return if ok and type(userId) == "number" then userId else nil
end

const function refusalFor(reason: string?): string
	if reason == Scribe.GiftReason.RecipientAlreadyOwns then
		return Messages.alreadyOwns
	elseif reason == Scribe.GiftReason.CannotGiftYourself then
		return Messages.notYourself
	elseif reason == Scribe.GiftReason.GiftCooldown then
		return Messages.tooSoon
	elseif
		reason == Scribe.GiftReason.AlreadyPending or reason == Scribe.GiftReason.TooManyPending
	then
		return Messages.alreadyPending
	elseif reason == Scribe.GiftReason.DeliveryUnconfirmed then
		return Messages.unconfirmed
	end
	return Messages.failed
end

const function giftSent(buyer: Player, gift: Gift): ()
	notify(buyer, Messages.sent, { Name = gift.recipientName, Pass = gift.passName }, "Purchase")
end

const function giftAsync(player: Player, passName: string, recipient: string): GiftResult
	if player.Parent ~= Players then
		return refuse(Messages.failed, {})
	end
	const pass = GamePassesConfig[passName]
	const productId = if pass ~= nil then EconomyFeatures.giftProductId(pass) else nil
	if productId == nil then
		return refuse(Messages.failed, {})
	end
	if not requests.allow(player) then
		return refuse(Messages.tooSoon, {})
	end
	const open = openGifts[player]
	const pending = preparing[player]
	if pending ~= nil then
		return refuse(Messages.alreadyPending, { Pass = pending })
	end
	if open ~= nil and os.clock() - open.openedAt < PROMPT_TIMEOUT then
		return refuse(Messages.alreadyPending, { Pass = open.passName })
	end

	const name = Formatting.trim(recipient)
	if name == "" or #name > MAX_NAME_LENGTH then
		return refuse(Messages.noRecipient, {})
	end
	if string.lower(name) == string.lower(player.Name) then
		return refuse(Messages.notYourself, {})
	end

	-- The old prompt can close while this request is still looking up its recipient.
	preparing[player] = passName
	const recipientId = userIdFromNameAsync(name)
	if player.Parent ~= Players or preparing[player] == nil then
		preparing[player] = nil
		return refuse(Messages.failed, {})
	end
	if recipientId == nil then
		preparing[player] = nil
		return refuse(Messages.notFound, { Name = name })
	end
	const productName = `{passName}Gift`
	const fromCredit = (Data.GetGiftCredits(player)[productName] or 0) > 0

	const called, ok, reason = pcall(function()
		return Data.PromptGift(player, productName, recipientId)
	end)
	const present = preparing[player] ~= nil and player.Parent == Players
	preparing[player] = nil
	if not called then
		LogService:Warn("Could not prompt a gift for {player}: {reason}", {
			player = player.Name,
			userId = player.UserId,
			reason = tostring(ok),
		})
		return refuse(Messages.failed, {})
	end
	if not ok then
		return refuse(refusalFor(reason), { Name = name, Pass = passName })
	end
	const gift: Gift =
		{ productId = productId, passName = passName, recipientName = name, openedAt = os.clock() }
	if fromCredit then
		giftSent(player, gift)
	elseif present then
		openGifts[player] = gift
	end
	return { sent = true, message = "" }
end

const Gifting = {}

function Gifting.start(): ()
	if started then
		return
	end
	started = true

	BlinkServer.GiftGamePass.On(giftAsync)

	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, productId, purchased)
		const buyer = Players:GetPlayerByUserId(userId)
		const gift = if buyer ~= nil then openGifts[buyer] else nil
		if buyer == nil or gift == nil or gift.productId ~= productId then
			return
		end
		openGifts[buyer] = nil
		if purchased then
			giftSent(buyer, gift)
		else
			notify(buyer, Messages.cancelled, { Pass = gift.passName })
		end
	end)

	Data.OnGiftReceived:Connect(function(player, info)
		const passName = passByProduct[info.Product]
		if passName == nil then
			return
		end
		task.spawn(function()
			const found, fromName = pcall(function()
				return Players:GetNameFromUserIdAsync(info.FromUserId)
			end)
			notify(player, Messages.received, {
				Name = if found then fromName else Messages.someone,
				Pass = passName,
			}, "Award")
		end)
	end)

	Data.OnGiftCredit:Connect(function(player, productName)
		const passName = passByProduct[productName]
		if passName ~= nil then
			notify(player, Messages.credit, { Pass = passName })
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		preparing[player] = nil
		openGifts[player] = nil
	end)
end

return Gifting
