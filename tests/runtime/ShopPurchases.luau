const Support = require("./Support")

local balance = 100
local owned = false
local granted = 0
local purchases = 0
local pause = false
-- Models Scribe's documented duplicate result, including a claim from a
-- purchase made before this fix. Revoking ownership does not erase that claim.
const claims: { [string]: boolean } = { Item = true }
const accessor = {
	tickets = {
		Get = function()
			return balance
		end,
	},
	ownedShopItems = {
		Get = function()
			return if owned then { "Item" } else {}
		end,
		Has = function(): boolean
			return owned
		end,
		Add = function(): boolean
			if owned then
				return false
			end
			owned = true
			return true
		end,
		Remove = function()
			owned = false
		end,
	},
}
const data = {
	GetState = function(): string
		return "Ready"
	end,
	Get = function()
		return accessor
	end,
	Transaction = function(_player: unknown, callback: () -> ())
		return pcall(callback)
	end,
	Purchase = function(_player: unknown, spec: Support.Loaded): (boolean, string?)
		if pause then
			coroutine.yield()
		end
		if spec.IdempotencyKey ~= nil and claims[spec.IdempotencyKey] then
			return true, nil
		end
		if balance < spec.Cost.Amount then
			return false, "insufficient funds"
		end
		const beforeBalance, beforeOwned = balance, owned
		balance -= spec.Cost.Amount
		const ok, reason = pcall(spec.Grant, accessor)
		if not ok then
			balance, owned = beforeBalance, beforeOwned
			return false, tostring(reason)
		end
		if spec.IdempotencyKey ~= nil then
			claims[spec.IdempotencyKey] = true
		end
		return true, nil
	end,
}
local purchase: Support.Loaded = nil
const service = Support.load("src/Server/Shop/ShopService.luau", {
	["@Shared/Accounts/AccountData"] = { Server = data },
	["@ServerNetwork/BlinkServer"] = {
		GetTicketShopState = { On = function() end },
		PurchaseTicketShopItem = {
			On = function(callback: Support.Loaded)
				purchase = callback
			end,
		},
	},
	["@Server/Accounts/CharacterSpawns"] = { each = function() end },
	["@Shared/ClientInput"] = Support.clientInput,
	["@Shared/ConfigTypes"] = {},
	["@Server/Cooldown"] = Support.cooldown,
	["@Config/Economy"] = {
		shop = {
			featured = {},
			items = { Item = { name = "Item", price = 20, category = "Items" } },
		},
	},
	["@Shared/Shop/EconomyFeatures"] = {},
	["@Server/Events"] = { shopPurchased = {
		Fire = function()
			purchases += 1
		end,
	} },
	["@Shared/Shop/Featured"] = {
		enabled = function(): boolean
			return false
		end,
		getWindow = function(): number
			return 1
		end,
		isFeatured = function(): boolean
			return false
		end,
		getPrice = function(item: Support.Loaded): number
			return item.price
		end,
	},
	["@Shared/Formatting"] = Support.formatting,
	["@Config/Messages"] = Support.messages,
	["@Server/Shop/PermanentTools"] = {
		findToolTemplate = function()
			return {}
		end,
		grant = function()
			granted += 1
		end,
		revoke = function()
			granted = 0
		end,
	},
	["@Config/Project"] = { currencyWordPlural = "Tickets" },
	["@Shared/Rarities"] = {},
	["@Packages/scribe"] = { PurchaseReason = { InsufficientFunds = "insufficient funds" } },
	["@Shared/Shop/ShopTypes"] = {},
}, { Players = {
	PlayerAdded = Support.signal(),
	GetPlayers = function()
		return {}
	end,
} })
service.start()
const player = { Name = "Buyer" }
assert(purchase(player, "Item", 20).success, "repurchasing an item with a legacy claim succeeds")
assert(
	balance == 80 and owned and granted == 1 and purchases == 1,
	"a revoked legacy purchase must debit and restore ownership"
)
assert(
	not purchase(player, "Item", 20).success and balance == 80,
	"an owned item cannot be charged twice"
)
assert(service.revokeItem(player, "Item"))
assert(
	purchase(player, "Item", 20).success and balance == 60 and owned,
	"purchase, revoke and repurchase succeeds normally"
)
assert(service.revokeItem(player, "Item"))
balance = 10
assert(
	not purchase(player, "Item", 20).success and not owned and granted == 0,
	"an old claim cannot bypass insufficient funds"
)
balance = 100
pause = true
local first: Support.Loaded = nil
local second: Support.Loaded = nil
const a = coroutine.create(function()
	first = purchase(player, "Item", 20)
end)
const b = coroutine.create(function()
	second = purchase(player, "Item", 20)
end)
assert(coroutine.resume(a) and coroutine.resume(b), "both purchases reach the pending transaction")
assert(
	coroutine.resume(a) and coroutine.resume(b),
	"both transactions finish without a handler error"
)
assert(
	first.success and not second.success and balance == 80 and granted == 1,
	"overlapping purchases roll back the duplicate debit and grant"
)

print(
	"PASS ticket purchases: legacy claims, revocation, insufficient funds and duplicate transactions"
)

do
	const ownership = Support.signal()
	const players = {}
	const attributes: { [string]: boolean } = {}
	const passPlayer = {
		Parent = players,
		SetAttribute = function(_self: unknown, name: string, value: boolean)
			attributes[name] = value
		end,
	}
	local ticketBonus, trails = 0, 0
	const passes = Support.load("src/Server/Shop/GamePasses.luau", {
		["@Shared/Accounts/AccountData"] = {
			Server = {
				ObserveOwned = function(
					_player: unknown,
					_key: string,
					callback: (boolean, boolean) -> ()
				)
					callback(false, false)
					return ownership:Connect(callback).Disconnect
				end,
				Transaction = function(_player: unknown, callback: () -> ())
					return pcall(callback)
				end,
				Get = function()
					return {
						claimedGamePassRewards = {
							Add = function()
								return ticketBonus == 0
							end,
						},
						tickets = {
							Increment = function(amount: number)
								ticketBonus += amount
							end,
						},
					}
				end,
			},
		},
		["@ServerNetwork/BlinkServer"] = { ClientNotification = { Fire = function() end } },
		["@Server/Accounts/CharacterSpawns"] = {},
		["@Shared/ConfigTypes"] = {},
		["@Server/Cosmetics/CosmeticsService"] = {
			unlockPlayerCosmetic = function()
				trails += 1
			end,
		},
		["@Shared/Shop/EconomyFeatures"] = {
			gamePassActive = function()
				return true
			end,
		},
		["@Server/Events"] = {
			gamePassApplied = Support.signal(),
			ticketsAwarded = Support.signal(),
		},
		["@Shared/Formatting"] = Support.formatting,
		["@Config/GamePasses"] = {
			VIP = { id = 42, kind = "VIP", trail = "TestTrail", tickets = 200 },
		},
		["@Config/Messages"] = Support.messages,
		["@Server/Shop/PermanentTools"] = {},
		["@Shared/PlayerAttributes"] = { ownsGamePass = tostring },
		["@Shared/Shop/TowerTickets"] = {},
		["@Packages/trove"] = {},
	}, { Players = players })

	const trove = Support.trove()
	passes.watch(passPlayer, trove)
	const function hasAccess(): boolean
		return attributes["42"] == true
	end
	ownership:Fire(true, true)
	assert(
		hasAccess() and ticketBonus == 0 and trails == 0,
		"a trial provides only temporary perks"
	)
	ownership:Fire(false, false)
	assert(not hasAccess(), "expiry removes access")
	ownership:Fire(true, true)
	ownership:Fire(true, false)
	assert(
		hasAccess() and ticketBonus == 200 and trails == 1,
		"purchase after trial grants permanent rewards"
	)
	trove:Clean()
	ownership:Fire(false, false)
	assert(hasAccess(), "leaving disconnects the player's pass observers")
end

print("PASS game pass trial access, expiration and permanent VIP rewards")
return nil
