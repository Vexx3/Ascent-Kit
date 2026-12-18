const Players = game:GetService("Players")

const AccountTypes = require("@Shared/Accounts/AccountTypes")
const ConfigTypes = require("@Shared/ConfigTypes")
const CosmeticAssets = require("@Server/Cosmetics/CosmeticAssets")
const Difficulty = require("@Shared/Towers/Difficulty")
const EconomyConfig = require("@Config/Economy")
const Formatting = require("@Shared/Formatting")
const GroupRanks = require("@Shared/Accounts/GroupRanks")
const MessagesConfig = require("@Config/Messages")
const Rarities = require("@Shared/Rarities")

type CosmeticCategory = ConfigTypes.CosmeticCategory
type CosmeticItem = ConfigTypes.CosmeticItem
type CosmeticSlot = ConfigTypes.CosmeticSlot
type UnlockRule = ConfigTypes.UnlockRule
type PlayerData = AccountTypes.PlayerData
type Rarity = Rarities.Rarity

const CosmeticsConfig = EconomyConfig.cosmetics

const GROUP_RANK_SECONDS = 300

const warnedRarity: { [Instance]: true? } = {}

type CachedRank = { rank: number, at: number }
const groupRanks: { [Player]: { [number]: CachedRank }? } = {}

Players.PlayerRemoving:Connect(function(player)
	groupRanks[player] = nil
end)

const function readUnlockRules(model: Instance): { UnlockRule }
	const rules: { UnlockRule } = {}
	const function add(rule: UnlockRule): ()
		table.insert(rules, rule)
	end

	const tower = model:GetAttribute("UnlockTower")
	if type(tower) == "string" and tower ~= "" then
		add({ type = "Tower", tower = tower })
	end

	const difficulty = model:GetAttribute("UnlockDifficulty")
	if type(difficulty) == "string" and difficulty ~= "" then
		add({ type = "Difficulty", difficulty = difficulty })
	end

	const count = model:GetAttribute("UnlockTowerCount")
	if type(count) == "number" then
		add({ type = "TowerCount", count = count })
	end

	const groupId = model:GetAttribute("UnlockGroupId")
	if type(groupId) == "number" then
		const rank = model:GetAttribute("UnlockGroupRank")
		add({
			type = "Group",
			groupId = groupId,
			minRank = if type(rank) == "number" then rank else nil,
		})
	end

	if model:GetAttribute("UnlockPremium") == true then
		add({ type = "Premium" })
	end

	return rules
end

const function readCosmetic(model: Instance, base: CosmeticItem?): CosmeticItem?
	const name = model:GetAttribute("CosmeticName")
	local rarity = model:GetAttribute("Rarity")
	const hint = model:GetAttribute("Hint")
	const rules = readUnlockRules(model)

	-- Typed by hand in Studio, and a rarity outside the five would stop the
	-- Cosmetics menu loading for everyone, so it is dropped with a warning.
	if rarity ~= nil and not Rarities.is(rarity) then
		if not warnedRarity[model] then
			warnedRarity[model] = true
			warn(
				`{model:GetFullName()} has Rarity "{tostring(rarity)}", which is not Uncommon, `
					.. "Rare, Epic, Legendary or Mythic. It is ignored."
			)
		end
		rarity = nil
	end

	if base == nil and rarity == nil then
		return nil
	end

	return {
		name = if type(name) == "string" and name ~= ""
			then name
			else (if base ~= nil then base.name else model.Name),
		rarity = if rarity ~= nil then rarity :: Rarity else (base :: CosmeticItem).rarity,
		template = if base ~= nil then base.template else nil,
		hint = if type(hint) == "string" and hint ~= ""
			then hint
			else (if base ~= nil then base.hint else nil),
		unlocks = if #rules > 0 then rules else (if base ~= nil then base.unlocks else {}),
		position0 = if base ~= nil then base.position0 else nil,
		position1 = if base ~= nil then base.position1 else nil,
		bodyPart = (model:GetAttribute("BodyPart") :: string?)
			or (if base ~= nil then base.bodyPart else nil),
		attachmentName = (model:GetAttribute("AttachmentName") :: string?)
			or (if base ~= nil then base.attachmentName else nil),
		attachment0Name = (model:GetAttribute("Attachment0Name") :: string?)
			or (if base ~= nil then base.attachment0Name else nil),
		attachment1Name = (model:GetAttribute("Attachment1Name") :: string?)
			or (if base ~= nil then base.attachment1Name else nil),
	}
end

const CosmeticUnlocks = {}

function CosmeticUnlocks.getSlot(category: CosmeticCategory): CosmeticSlot
	return if category == "Trails" then "Trail" :: CosmeticSlot else "Aura" :: CosmeticSlot
end

function CosmeticUnlocks.getCategoryItems(category: CosmeticCategory): { [string]: CosmeticItem }
	const items: { [string]: CosmeticItem } = table.clone(CosmeticsConfig[category])

	const folder = CosmeticAssets.categoryFolder(category)
	if folder ~= nil then
		for _, model in folder:GetChildren() do
			const merged = readCosmetic(model, items[model.Name])
			if merged ~= nil then
				items[model.Name] = merged
			end
		end
	end

	return items
end

function CosmeticUnlocks.getCosmetic(category: CosmeticCategory, cosmeticId: string): CosmeticItem?
	return CosmeticUnlocks.getCategoryItems(category)[cosmeticId]
end

const function isPermanentOwned(
	data: PlayerData,
	category: CosmeticCategory,
	cosmeticId: string
): boolean
	const owned = data.ownedCosmetics
	return table.find(if category == "Trails" then owned.Trails else owned.Auras, cosmeticId) ~= nil
end

const function countUniqueCompletedTowers(data: PlayerData): number
	const seen: { [string]: boolean } = {}
	local count = 0

	for _, towerName in data.completedTowers do
		if seen[towerName] ~= true then
			seen[towerName] = true
			count += 1
		end
	end

	return count
end

const function hasCompletedTower(data: PlayerData, towerName: string): boolean
	return table.find(data.completedTowers, towerName) ~= nil
end

const function hasCompletedExactDifficulty(data: PlayerData, difficultyName: string): boolean
	if difficultyName == "" then
		return false
	end

	for _, towerName in data.completedTowers do
		const towerInfo = Difficulty.getTower(towerName)
		if towerInfo ~= nil then
			const completedDifficulty = Difficulty.getName(towerInfo.difficulty)
			if completedDifficulty == difficultyName then
				return true
			end
		end
	end

	return false
end

const function groupRankAsync(player: Player, groupId: number): number?
	const byGroup = groupRanks[player]
	const cached = if byGroup ~= nil then byGroup[groupId] else nil
	if cached ~= nil and os.clock() - cached.at < GROUP_RANK_SECONDS then
		return cached.rank
	end

	const highestRank = GroupRanks.highestAsync(player, groupId)
	if highestRank == nil then
		return if cached ~= nil then cached.rank else nil
	end

	if player.Parent == Players then
		const ranks = groupRanks[player] or {}
		ranks[groupId] = { rank = highestRank, at = os.clock() }
		groupRanks[player] = ranks
	end
	return highestRank
end

const function rulePassesAsync(player: Player, data: PlayerData, rule: UnlockRule): boolean?
	if rule.type == "Tower" then
		return hasCompletedTower(data, rule.tower)
	elseif rule.type == "Difficulty" then
		return hasCompletedExactDifficulty(data, rule.difficulty)
	elseif rule.type == "TowerCount" then
		return countUniqueCompletedTowers(data) >= rule.count
	elseif rule.type == "Group" then
		const rank = groupRankAsync(player, rule.groupId)
		return if rank ~= nil then rank >= (rule.minRank or 1) else nil
	elseif rule.type == "Premium" then
		return player.MembershipType == Enum.MembershipType.Premium
	end

	return false
end

function CosmeticUnlocks.isUnlockedAsync(
	player: Player,
	data: PlayerData,
	category: CosmeticCategory,
	cosmeticId: string,
	item: CosmeticItem?
): boolean?
	const found = item or CosmeticUnlocks.getCosmetic(category, cosmeticId)
	if found == nil then
		return false
	end

	if isPermanentOwned(data, category, cosmeticId) then
		return true
	end

	local unknown = false
	for _, rule in found.unlocks do
		const passes = rulePassesAsync(player, data, rule)
		if passes == true then
			return true
		elseif passes == nil then
			unknown = true
		end
	end

	return if unknown then nil else false
end

const function formatRuleHint(rule: UnlockRule): string
	const hints = MessagesConfig.cosmetics.hints
	if rule.type == "Tower" then
		return Formatting.fill(hints.tower, { Tower = rule.tower })
	elseif rule.type == "Difficulty" then
		return Formatting.fill(hints.difficulty, { Difficulty = rule.difficulty })
	elseif rule.type == "TowerCount" then
		return Formatting.fill(hints.towerCount, { Count = tostring(rule.count) })
	elseif rule.type == "Group" then
		return hints.group
	elseif rule.type == "Premium" then
		return hints.premium
	end

	return hints.gameplay
end

function CosmeticUnlocks.getHint(item: CosmeticItem): string
	if item.hint ~= nil and item.hint ~= "" then
		return item.hint
	end

	const hints = {}
	for _, rule in item.unlocks do
		table.insert(hints, formatRuleHint(rule))
	end

	if #hints == 0 then
		return MessagesConfig.cosmetics.hints.gameplay
	end

	return table.concat(hints, " ")
end

return CosmeticUnlocks
