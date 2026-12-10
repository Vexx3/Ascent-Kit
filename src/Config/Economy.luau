--[=[
	Tickets, the ticket shop, cosmetics, and rarity colors.

	Tickets are the currency players earn for beating towers and spend in the
	shop. The keys used here (tower acronyms, item names, cosmetic names) are
	saved with each player, so keep them the same once your game is out.
]=]

const ConfigTypes = require("@Shared/ConfigTypes")

const Economy: ConfigTypes.Economy = {
	-- Turn parts of the economy off. Each behaves the way allJumpsEnabled does
	-- in Config > Project: the menu goes, the server stops listening, and a
	-- crafted request cannot reach it. What players earned stays in their save.
	enabled = {
		-- Tickets as a currency. Off means no tickets for a win, no ticket
		-- counter, and no shop -- the shop has nothing to charge.
		tickets = true,
		-- The Ticket Shop. Off leaves tickets earnable but unspendable, which
		-- is worth knowing before you turn it off on its own.
		shop = true,
		-- The Cosmetics menu, and with it every trail and aura.
		cosmetics = true,
		-- One category at a time. Off takes its tab out of the menu, stops its
		-- shop items selling, and makes the server refuse to equip or grant one.
		cosmeticCategories = {
			Trails = true,
			Auras = true,
		},
	},

	tickets = {
		-- Days before the same tower pays tickets again.
		cooldownDays = 7,
		-- Tickets paid for a win, by difficulty name. A tower pays once, then
		-- again after `cooldownDays`. 0 pays nothing, and a difficulty left out
		-- pays nothing too -- the Output says so when the server starts.
		rewards = {
			Easy = 5,
			Medium = 5,
			Hard = 10,
			Difficult = 10,
			Challenging = 20,
			Intense = 50,
			Remorseless = 150,
			Insane = 250,
			Extreme = 550,
			Terrifying = 1125,
			Catastrophic = 2250,
			Horrific = 0,
			Unreal = 0,
			Nil = 0,
		},

		-- Give one tower a different payout. Leave empty to treat every tower
		-- the same. `multiplier` scales its reward, on top of its type's
		-- ticketMultiplier in Config > Towers, and `allowRebeats` pays it on
		-- every win with no cooldown. A TicketMultiplier or AllowRebeats
		-- attribute on the tower's folder wins over this.
		--   ETV5 = { multiplier = 2, allowRebeats = true },
		perTower = {},
	},

	shop = {
		-- The rotating "Featured" row at the top of the shop: a few items that
		-- change every refreshMinutes, at a discount. Set enabled = true to turn
		-- it on. Off, the Featured page shows only featuredOnly items and passes.
		featured = {
			enabled = false,
			refreshMinutes = 60,
			-- Seconds before the row changes that players are told. 0 for none.
			refreshWarning = 30,
			itemCount = 4,
			-- Percent off while an item is featured. 0 turns the discount off,
			-- and a featured item never drops below 1 ticket.
			discountPercent = 25,
			categories = { "Trails", "Auras", "Items" },
		},

		-- Everything the shop sells.
		--   name         what players see
		--   description  the line under the name
		--   price        cost in tickets
		--   category     "Trails", "Auras", or "Items"
		--   rarity       picks the color, see rarityColors below
		--   icon         a Roblox image ID. An "Items" entry shows its Tool's own
		--                TextureId instead, so it needs one only when the Tool
		--                has none
		--   featuredOnly shown only in the Featured page's Items list, never in
		--                All, and never discounted (optional, for "Items")
		--   template     name of the Tool in ServerStorage > TicketShopItems >
		--                Tools to hand out (optional, for "Items")
		--
		-- The key on the left is saved when somebody buys it, so keep it once
		-- your game is out. A "Trails" or "Auras" key must match one under
		-- `cosmetics` below; the Output names any mismatch.
		items = {
			GreenTrail = {
				name = "Green Trail",
				description = "Unlocks the Green Trail cosmetic.",
				price = 10,
				category = "Trails",
				rarity = "Uncommon",
				icon = "rbxassetid://0",
			},
			Fallen = {
				name = "Fallen",
				description = "Unlocks the Fallen Aura cosmetic.",
				price = 20,
				category = "Auras",
				rarity = "Epic",
				icon = "rbxassetid://0",
			},
			GravityCoil = {
				name = "Gravity Coil",
				description = "A permanent movement tool.",
				price = 75,
				category = "Items",
				rarity = "Rare",
				featuredOnly = true,
				template = "Gravity Coil",
			},
			SpeedCoil = {
				name = "Speed Coil",
				description = "A permanent speed tool.",
				price = 67,
				category = "Items",
				rarity = "Rare",
				featuredOnly = true,
				template = "SpeedCoil",
			},
		},
	},

	-- Trails and auras players can equip. Each one needs a matching model in
	-- ServerStorage > Cosmetics > Trails or > Auras.
	--
	-- `hint` is the text shown while it is still locked. `unlocks` lists what
	-- earns it, and an empty list means it can only come from the shop or a
	-- game pass. Unlock kinds: Tower, Difficulty, TowerCount, Group, Premium.
	cosmetics = {
		Trails = {
			GreenTrail = {
				name = "Green Trail",
				rarity = "Uncommon",
				hint = "Purchase Green Trail in the ticket shop.",
				unlocks = {},
			},
			BlueTrail = {
				name = "Blue Trail",
				rarity = "Rare",
				hint = "Beat ETV5 to unlock this trail.",
				unlocks = {
					{ type = "Tower", tower = "ETV5" },
				},
			},
			VIPTrail = {
				name = "VIP Trail",
				rarity = "Legendary",
				hint = "Own the VIP game pass to unlock this trail.",
				unlocks = {},
			},
		},
		Auras = {
			Fallen = {
				name = "Fallen",
				rarity = "Epic",
				hint = "Purchase Fallen in the ticket shop.",
				unlocks = {},
			},
			Moonflower = {
				name = "Moonflower",
				rarity = "Legendary",
				hint = "Beat ETV6 to unlock this aura.",
				unlocks = {
					{ type = "Tower", tower = "ETV6" },
				},
			},
		},
	},

	-- The color behind each rarity name, used by the shop and the cosmetics
	-- menu. The five rarities are fixed; only their colors are yours to change.
	rarityColors = {
		Uncommon = Color3.fromRGB(88, 214, 141),
		Rare = Color3.fromRGB(88, 166, 255),
		Epic = Color3.fromRGB(190, 118, 255),
		Legendary = Color3.fromRGB(255, 185, 73),
		Mythic = Color3.fromRGB(255, 91, 119),
	},
}

return Economy
