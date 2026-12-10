const Support = require("./Support")

const MESSAGES = Support.load("src/Config/Messages.luau", { ["@Shared/ConfigTypes"] = {} }, {})
const Gifts = MESSAGES.gifts
const Formatting = Support.load("src/Shared/Formatting.luau", {
	["@Config/Messages"] = Support.messages,
	["@Config/Chat"] = {},
	["@Shared/ConfigTypes"] = {},
	["@Config/Project"] = {},
}, {})

const GIFT_PRODUCT = 555

const function fill(template: string, values: { [string]: string }?): string
	return Formatting.fill(template, values or {})
end

type Signal = typeof(Support.signal())

type FakePlayer = { Name: string, UserId: number, Parent: Support.Fakes? }

type GiftResult = { sent: boolean, message: string }

type State = {
	notified: { { player: unknown, text: string } },
	prompted: { { product: string, recipient: number } },
	promptResult: { unknown },
	credits: { [string]: number },
	now: number,
	buyer: FakePlayer,
	recipient: FakePlayer,
	purchaseFinished: Signal,
	giftReceived: Signal,
	giftCredit: Signal,
	playerRemoving: Signal,
	lookupHook: (() -> ())?,
	promptHook: (() -> ())?,
	gift: (passName: string, name: string) -> GiftResult,
}

const function fixture(): State
	local state: State
	const playersService: Support.Fakes = {}
	const buyer: FakePlayer = { Name = "Alice", UserId = 1, Parent = playersService }
	const recipient: FakePlayer = { Name = "Bob", UserId = 2, Parent = playersService }
	const userIds: { [string]: number? } = { alice = 1, bob = 2 }
	playersService.GetUserIdFromNameAsync = function(_self: unknown, name: string): number
		const hook = state.lookupHook
		if hook ~= nil then
			hook()
		end
		return assert(userIds[string.lower(name)], "Players:GetUserIdFromNameAsync() failed")
	end
	playersService.GetNameFromUserIdAsync = function(_self: unknown, userId: number): string
		if userId ~= 1 then
			error("unknown user")
		end
		return "Alice"
	end
	playersService.GetPlayerByUserId = function(_self: unknown, userId: number): FakePlayer?
		return if userId == 1 then buyer elseif userId == 2 then recipient else nil
	end
	const playerRemoving = Support.signal()
	playersService.PlayerRemoving = playerRemoving

	const purchaseFinished = Support.signal()
	const giftReceived = Support.signal()
	const giftCredit = Support.signal()

	local handler: ((player: FakePlayer, passName: string, name: string) -> GiftResult)? = nil
	const Gifting = Support.load("src/Server/Shop/Gifting.luau", {
		["@Shared/Accounts/AccountData"] = {
			Server = {
				PromptGift = function(_player: unknown, productName: string, recipientId: number)
					table.insert(state.prompted, { product = productName, recipient = recipientId })
					const hook = state.promptHook
					if hook ~= nil then
						hook()
					end
					return table.unpack(state.promptResult)
				end,
				GetGiftCredits = function(): { [string]: number }
					return state.credits
				end,
				OnGiftReceived = giftReceived,
				OnGiftCredit = giftCredit,
			},
		},
		["@ServerNetwork/BlinkServer"] = {
			GiftGamePass = {
				On = function(listener: (FakePlayer, string, string) -> GiftResult)
					handler = listener
				end,
			},
			ClientNotification = {
				Fire = function(player: unknown, text: string)
					table.insert(state.notified, { player = player, text = text })
				end,
			},
		},
		["@Server/Cooldown"] = {
			every = function()
				return {
					allow = function(): boolean
						return true
					end,
				}
			end,
		},
		["@Shared/Formatting"] = Formatting,
		["@Shared/Shop/EconomyFeatures"] = Support.economyFeatures,
		["@Config/GamePasses"] = {
			VIP = { id = 100, kind = "VIP", giftProductId = GIFT_PRODUCT },
			PersonalServers = { id = 200, kind = "PersonalServers" },
		},
		["@Config/Messages"] = MESSAGES,
		["@Packages/scribe"] = {
			GiftReason = {
				RecipientAlreadyOwns = "recipient already owns this",
				CannotGiftYourself = "cannot gift yourself",
				GiftCooldown = "gift cooldown",
				AlreadyPending = "a gift of this item is already pending; try again shortly",
				DeliveryUnconfirmed = "gift delivery could not be confirmed; do not send it again",
			},
		},
	}, {
		MarketplaceService = { PromptProductPurchaseFinished = purchaseFinished },
		Players = playersService,
	}, {
		os = {
			clock = function()
				return state.now
			end,
		},
		task = {
			spawn = function(callback: (...unknown) -> (), ...: unknown)
				callback(...)
			end,
		},
	})
	Gifting.start()

	const built: State = {
		notified = {},
		prompted = {},
		promptResult = { true, nil },
		credits = {},
		now = 0,
		buyer = buyer,
		recipient = recipient,
		purchaseFinished = purchaseFinished,
		giftReceived = giftReceived,
		giftCredit = giftCredit,
		playerRemoving = playerRemoving,
		gift = function(passName: string, name: string): GiftResult
			return assert(handler, "Gifting.start() answers GiftGamePass")(buyer, passName, name)
		end,
	}
	state = built
	return state
end

const function lastText(state: State): string?
	const last = state.notified[#state.notified]
	return if last ~= nil then last.text else nil
end

do
	const refusals = fixture()
	const cases = {
		{ "PersonalServers", "Bob", fill(Gifts.failed), "a pass with no gift product" },
		{ "VIP", "   ", fill(Gifts.noRecipient), "an empty name" },
		{ "VIP", "alice", fill(Gifts.notYourself), "your own name, in any case" },
		{ "VIP", "Nobody", fill(Gifts.notFound, { Name = "Nobody" }), "a name with no player" },
	}
	for _, case in cases do
		const result = refusals.gift(case[1], case[2])
		assert(result.sent == false and result.message == case[3], `refuses {case[4]}`)
	end
	assert(#refusals.prompted == 0, "and Scribe is never asked")
end

do
	const owned = fixture()
	owned.promptResult = { false, "recipient already owns this" }
	const result = owned.gift("VIP", "Bob")
	assert(
		result.message == fill(Gifts.alreadyOwns, { Name = "Bob", Pass = "VIP" }),
		"already owning it is said in Config > Messages' words"
	)
	assert(
		owned.prompted[1].product == "VIPGift" and owned.prompted[1].recipient == 2,
		"the gift product and the recipient's ID"
	)
	assert(owned.gift("VIP", "Bob").sent == false, "a refused gift leaves nothing open")
	assert(#owned.prompted == 2, "so the next attempt reaches Scribe again")
end

do
	const paid = fixture()
	const result = paid.gift("VIP", "Bob")
	assert(result.sent == true, "an open prompt counts as sent")
	assert(#paid.notified == 0, "nothing is announced while the prompt is open")
	assert(
		paid.gift("VIP", "Bob").message == fill(Gifts.alreadyPending, { Pass = "VIP" }),
		"a second gift waits for the first prompt to close"
	)

	paid.purchaseFinished:Fire(1, 999, true)
	assert(#paid.notified == 0, "another product's prompt closing is not this gift")

	paid.purchaseFinished:Fire(1, GIFT_PRODUCT, true)
	assert(
		lastText(paid) == fill(Gifts.sent, { Name = "Bob", Pass = "VIP" }),
		"the buyer is told once it is paid for"
	)

	paid.purchaseFinished:Fire(1, GIFT_PRODUCT, true)
	assert(#paid.notified == 1, "a repeated close event announces nothing twice")
end

do
	const backedOut = fixture()
	backedOut.gift("VIP", "Bob")
	backedOut.purchaseFinished:Fire(1, GIFT_PRODUCT, false)
	assert(
		lastText(backedOut) == fill(Gifts.cancelled, { Pass = "VIP" }),
		"a closed prompt that was not paid says so"
	)
	assert(backedOut.gift("VIP", "Bob").sent, "and the next gift can go ahead")
end

do
	const late = fixture()
	assert(late.gift("VIP", "Bob").sent, "the original prompt opens")
	late.now += 121
	late.lookupHook = function()
		late.purchaseFinished:Fire(1, GIFT_PRODUCT, true)
	end
	assert(not late.gift("VIP", "Missing").sent, "the retry fails its lookup")
	assert(
		lastText(late) == fill(Gifts.sent, { Name = "Bob", Pass = "VIP" }),
		"a late close still names the original recipient"
	)
end

do
	const credited = fixture()
	credited.credits = { VIPGift = 1 }
	assert(credited.gift("VIP", "Bob").sent, "a credit gift goes ahead")
	assert(
		lastText(credited) == fill(Gifts.sent, { Name = "Bob", Pass = "VIP" }),
		"and is announced straight away"
	)
	assert(credited.gift("VIP", "Bob").sent, "leaving nothing open to wait on")
end

do
	const received = fixture()
	received.giftReceived:Fire(
		received.recipient,
		{ FromUserId = 1, Product = "VIPGift", GiftId = "g" }
	)
	assert(
		lastText(received) == fill(Gifts.received, { Name = "Alice", Pass = "VIP" }),
		"the recipient is told who it is from"
	)

	received.giftReceived:Fire(
		received.recipient,
		{ FromUserId = 9, Product = "VIPGift", GiftId = "h" }
	)
	assert(
		lastText(received) == fill(Gifts.received, { Name = Gifts.someone, Pass = "VIP" }),
		"a sender whose name cannot be looked up is still a gift"
	)

	const before = #received.notified
	received.giftReceived:Fire(
		received.recipient,
		{ FromUserId = 1, Product = "SomethingElse", GiftId = "i" }
	)
	assert(#received.notified == before, "a product that is not a pass gift is not announced")

	received.giftCredit:Fire(received.buyer, "VIPGift")
	assert(
		lastText(received) == fill(Gifts.credit, { Pass = "VIP" }),
		"a gift they already had is saved for the buyer"
	)
end

do
	const pending = fixture()
	pending.lookupHook = function()
		pending.lookupHook = nil
		coroutine.yield()
	end
	const first = coroutine.create(function()
		return pending.gift("VIP", "Bob")
	end)
	assert(coroutine.resume(first), "the first gift waits for its username lookup")
	assert(coroutine.status(first) == "suspended", "the lookup is still pending")
	const second = pending.gift("VIP", "Bob")
	assert(not second.sent, "another gift cannot pass a pending username lookup")
	assert(#pending.prompted == 0, "neither prompt opens until the first lookup finishes")
	assert(coroutine.resume(first), "the first lookup can finish")
	assert(#pending.prompted == 1, "only the original gift reaches Scribe")
	pending.purchaseFinished:Fire(1, GIFT_PRODUCT, true)
	assert(#pending.notified == 1, "its purchase completion still has its gift context")
end

do
	const departed = fixture()
	departed.lookupHook = function()
		coroutine.yield()
	end
	const request = coroutine.create(function()
		return departed.gift("VIP", "Bob")
	end)
	assert(coroutine.resume(request), "the departing buyer starts a username lookup")
	departed.buyer.Parent = nil
	departed.playerRemoving:Fire(departed.buyer)
	assert(coroutine.resume(request), "the lookup finishes after the buyer leaves")
	assert(#departed.prompted == 0, "a late lookup cannot prompt a departed buyer")
end

do
	const failed = fixture()
	failed.promptHook = function(): ()
		error("purchase service failed")
	end
	assert(not failed.gift("VIP", "Bob").sent, "a failed prompt reports failure")
	failed.promptHook = nil
	assert(failed.gift("VIP", "Bob").sent, "a failed prompt releases its pending request")
end

print("PASS gifting: refusals, prompts, credits, pending lookups, and the recipient's side")

return nil
