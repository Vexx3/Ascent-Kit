const Support = require("./Support")

const configTypes = {}
const TowersConfig = Support.load(
	"src/Config/Towers.luau",
	{ ["@Shared/ConfigTypes"] = configTypes },
	{}
)
const Difficulty = Support.load("src/Shared/Towers/Difficulty.luau", {
	["@Shared/ConfigTypes"] = configTypes,
	["@Shared/Towers/TowerTypes"] = {},
	["@Config/Towers"] = TowersConfig,
}, {
	Workspace = {
		FindFirstChild = function()
			return nil
		end,
	},
})

const EconomyConfig = {
	cosmetics = {
		Trails = {},
		Auras = {
			Moonflower = {
				name = "Moonflower",
				rarity = "Legendary",
				hint = "Beat ETV6, or any Remorseless tower.",
				unlocks = {
					{ type = "Tower", tower = "ETV6" },
					{ type = "Difficulty", difficulty = "Remorseless" },
				},
			},
			Shinning = {
				name = "Shinning",
				rarity = "Mythic",
				hint = "Beat ten towers, hold Premium, or join the group.",
				unlocks = {
					{ type = "TowerCount", count = 10 },
					{ type = "Premium" },
					{ type = "Group", groupId = 1234567, minRank = 1 },
				},
			},
			Fallen = {
				name = "Fallen",
				rarity = "Epic",
				hint = "Purchase Fallen in the ticket shop.",
				unlocks = { { type = "Tower", tower = "ETV5" } },
			},
		},
	},
}

const cosmeticsFolder = Support.engine.Instance.new("Folder")
cosmeticsFolder.Name = "Cosmetics"
const aurasFolder = Support.engine.Instance.new("Folder")
aurasFolder.Name = "Auras"
aurasFolder.Parent = cosmeticsFolder

const function model(name: string, attributes: { [string]: Support.Loaded })
	const instance = Support.engine.Instance.new("Folder")
	instance.Name = name
	for key, value in attributes do
		instance:SetAttribute(key, value)
	end
	instance.Parent = aurasFolder
	return instance
end

model("Starfall", { Rarity = "Mythic", Hint = "Beat ToDA.", UnlockTower = "ToDA" })
model("Backdrop", {})
model("Fallen", { UnlockPremium = true })
model("Misspelt", { Rarity = "Common", UnlockTower = "ToDA" })

const serverStorage = {
	FindFirstChild = function(_, name: string)
		return if name == "Cosmetics" then cosmeticsFolder else nil
	end,
}
const CosmeticAssets = Support.load("src/Server/Cosmetics/CosmeticAssets.luau", {
	["@Shared/Cosmetics/CosmeticAppearance"] = {},
	["@Shared/ConfigTypes"] = configTypes,
}, { ServerStorage = serverStorage })

const unlockDependencies = {
	["@Shared/Accounts/AccountTypes"] = {},
	["@Shared/ConfigTypes"] = configTypes,
	["@Server/Cosmetics/CosmeticAssets"] = CosmeticAssets,
	["@Shared/Rarities"] = Support.load(
		"src/Shared/Rarities.luau",
		{ ["@Config/Economy"] = EconomyConfig, ["@Shared/ConfigTypes"] = configTypes },
		{}
	),
	["@Shared/Towers/Difficulty"] = Difficulty,
	["@Config/Economy"] = EconomyConfig,
	["@Shared/Formatting"] = Support.formatting,
	["@Config/Messages"] = Support.messages,
}
const players = { PlayerRemoving = Support.signal() }

const function loadUnlocks(groupService: Support.Loaded)
	const dependencies = table.clone(unlockDependencies)
	dependencies["@Shared/Accounts/GroupRanks"] = Support.groupRanks(groupService)
	return Support.load(
		"src/Server/Cosmetics/CosmeticUnlocks.luau",
		dependencies,
		{ Players = players }
	)
end

const CosmeticUnlocks = loadUnlocks({
	GetRolesInGroupAsync = function()
		return { IsMember = false, Roles = {} }
	end,
})

const MembershipType = Support.engine.Enum.MembershipType

const function player(premium: boolean)
	return {
		MembershipType = if premium then MembershipType.Premium else MembershipType.None,
		UserId = 1,
	} :: Support.Loaded
end

const function data(completed: { string })
	return {
		completedTowers = completed,
		ownedCosmetics = { Trails = {}, Auras = {} },
	} :: Support.Loaded
end

const function unlocked(id: string, completed: { string }, premium: boolean?): boolean
	return CosmeticUnlocks.isUnlockedAsync(player(premium == true), data(completed), "Auras", id)
end

assert(not unlocked("Moonflower", {}), "Moonflower is locked on a fresh profile")
assert(not unlocked("Shinning", {}), "Shinning is locked on a fresh profile")

assert(unlocked("Moonflower", { "ETV6" }), "the named tower opens Moonflower")
assert(unlocked("Moonflower", { "ToAS" }), "and so does any Remorseless tower, on its own")

const insaneOnly = { "ETV6", "CoT", "ToATV" }
for _, acronym in insaneOnly do
	const entry = TowersConfig.towers[acronym]
	assert(
		Difficulty.getName(entry.difficulty) == "Insane",
		`{acronym} must be Insane for this to be testing what it says`
	)
end
assert(unlocked("Moonflower", insaneOnly), "ETV6 is one of these, so the Tower route opens it")

const insaneButNotNamed = { "CoT", "ToATV" }
assert(
	not unlocked("Moonflower", insaneButNotNamed),
	"three tiers above Remorseless does not satisfy an exact Remorseless rule"
)

const nine = { "ETV5", "ToNI", "ToU", "ToIH", "ToFH", "ToFaI", "ToCK", "ToAS", "CoIL" }
assert(#nine == 9, "nine is one short of Shinning's count")
assert(not unlocked("Shinning", nine), "nine towers is not ten")
const ten = table.clone(nine)
table.insert(ten, "ETV6")
assert(unlocked("Shinning", ten), "ten opens it")
assert(unlocked("Shinning", {}, true), "and Premium opens it having beaten nothing")

assert(not unlocked("Shinning", { "ETV5" }), "a Group rule opens nothing for a non-member")

assert(unlocked("Starfall", { "ToDA" }), "a model with attributes and no entry is a cosmetic")
assert(not unlocked("Starfall", { "ETV6" }), "and its rule is the one on the model")
assert(
	CosmeticUnlocks.getCosmetic("Auras", "Backdrop") == nil,
	"a model with no rarity and no entry is just a model"
)
assert(
	CosmeticUnlocks.getCosmetic("Auras", "Misspelt") == nil,
	"a rarity outside the five is ignored rather than sent to clients"
)
for _, item in CosmeticUnlocks.getCategoryItems("Auras") do
	assert(
		table.find({ "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }, item.rarity) ~= nil,
		"every cosmetic in the catalog has a rarity the network can send"
	)
end

assert(
	not unlocked("Fallen", { "ETV5" }),
	"the attribute rule replaces the entry's, not adds to it"
)
assert(unlocked("Fallen", {}, true), "and the attribute is what opens it")

const fallen = CosmeticUnlocks.getCosmetic("Auras", "Fallen")
assert(fallen ~= nil, "Fallen is still a cosmetic")
assert(fallen.rarity == "Epic", "a field the model does not carry still comes from the entry")
assert(fallen.hint == "Purchase Fallen in the ticket shop.", "and so does its hint")

const owned = data({})
owned.ownedCosmetics.Auras = { "Shinning" }
assert(
	CosmeticUnlocks.isUnlockedAsync(player(false), owned, "Auras", "Shinning"),
	"an owned cosmetic stays unlocked whatever the rules say"
)

const ShippedEconomy = Support.load("src/Config/Economy.luau", {
	["@Shared/ConfigTypes"] = configTypes,
}, {})

for category, items in ShippedEconomy.cosmetics do
	for id, item in items do
		assert(
			ShippedEconomy.rarityColors[item.rarity] ~= nil,
			`{category}.{id} uses a rarity with no colour in rarityColors`
		)
		assert(item.hint ~= nil and item.hint ~= "", `{category}.{id} needs a hint while locked`)
	end
end

for id, item in ShippedEconomy.shop.items do
	assert(
		ShippedEconomy.rarityColors[item.rarity] ~= nil,
		`shop item {id} uses a rarity with no colour in rarityColors`
	)
	const cosmetics = ShippedEconomy.cosmetics[item.category]
	if cosmetics ~= nil then
		assert(cosmetics[id] ~= nil, `shop item {id} sells a cosmetic that is not configured`)
	end
end

local groupAnswers = { "fail" }
const FlakyUnlocks = loadUnlocks({
	GetRolesInGroupAsync = function()
		const answer = table.remove(groupAnswers, 1)
		if answer == "member" then
			return { IsMember = true, Roles = { { Rank = 5 } } }
		end
		error("group service unavailable")
	end,
})
const groupie = player(false)
groupie.Parent = players
assert(
	FlakyUnlocks.isUnlockedAsync(groupie, data({}), "Auras", "Shinning") == nil,
	"a failed group lookup must be unknown, never locked"
)
groupAnswers = { "member", "fail" }
assert(
	FlakyUnlocks.isUnlockedAsync(groupie, data({}), "Auras", "Shinning") == true,
	"a member of the group has it"
)
assert(
	FlakyUnlocks.isUnlockedAsync(groupie, data({}), "Auras", "Shinning") == true,
	"and keeps it while Roblox is not answering, from the rank already known"
)

print("PASS cosmetics: every unlock kind, and the exact-tier rule that looks like the other one")

return nil
