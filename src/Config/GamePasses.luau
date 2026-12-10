--[=[
	Add game passes here. Roblox supplies each pass's name, description,
	image, price and sale state; only the kit's own settings belong here. The
	key is saved, so keep it once your game is out.

	A pass with `id = 0` is off, which is how these ship: create it in the
	Creator Dashboard (Monetization > Passes) and put its ID in, or set
	`disabled = true` for one you do not sell. To let players gift a pass, add
	`giftProductId`: a developer product priced the same, since Roblox cannot
	buy a pass for somebody else.
]=]

const ConfigTypes = require("@Shared/ConfigTypes")

const GamePasses: ConfigTypes.GamePasses = {
	-- Copy this for every tool pass you sell. `tool` must match a Tool inside
	-- ServerStorage > TicketShopItems > Tools.
	-- MyToolPass = {
	-- 	id = 1234567890,
	-- 	kind = "Tool",
	-- 	tool = "My Tool",
	-- 	giftProductId = 9876543210, -- optional
	-- },

	VIP = {
		id = 0,
		kind = "VIP",
		ticketMultiplier = 1.25,
		trail = "VIPTrail",
		chatTag = "VIP",
		tickets = 200,
		-- giftProductId = 1234567890,
	},

	PersonalServers = {
		id = 0,
		kind = "PersonalServers",
		-- giftProductId = 1234567890,
	},

	-- Unlocks the saved-run slots in Config > Project.savedRuns that name it.
	SaveSlots = {
		id = 0,
		kind = "SaveSlots",
		-- giftProductId = 1234567890,
	},
}

return GamePasses
