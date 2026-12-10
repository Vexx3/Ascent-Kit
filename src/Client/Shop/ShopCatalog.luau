const ConfigTypes = require("@Shared/ConfigTypes")
const EconomyConfig = require("@Config/Economy")
const Rarities = require("@Shared/Rarities")
const ShopTypes = require("@Shared/Shop/ShopTypes")

type Category = ConfigTypes.ShopCategory
type ShopItem = ShopTypes.PublicItem

const ShopConfig = EconomyConfig.shop

export type Entry = {
	id: string,
	item: ShopItem,
}

const ShopCatalog = {}

const function sortEntries(entries: { Entry }): ()
	table.sort(entries, function(left: Entry, right: Entry): boolean
		if left.item.price ~= right.item.price then
			return left.item.price < right.item.price
		end

		const leftRank = Rarities.getRank(left.item.rarity)
		const rightRank = Rarities.getRank(right.item.rarity)
		if leftRank ~= rightRank then
			return leftRank < rightRank
		end

		if left.item.name ~= right.item.name then
			return left.item.name < right.item.name
		end

		return left.id < right.id
	end)
end

function ShopCatalog.getLocal(): { [string]: ShopItem }
	const items: { [string]: ShopItem } = {}
	for itemId, item in ShopConfig.items do
		items[itemId] = {
			name = item.name,
			description = item.description,
			price = item.price,
			category = item.category,
			rarity = item.rarity,
			icon = item.icon or "",
			featuredOnly = item.featuredOnly,
		}
	end
	return items
end

function ShopCatalog.getEntries(items: { [string]: ShopItem }, category: Category?): { Entry }
	const entries: { Entry } = {}
	for itemId, item in items do
		if item.featuredOnly ~= true and (category == nil or item.category == category) then
			table.insert(entries, { id = itemId, item = item })
		end
	end
	sortEntries(entries)
	return entries
end

function ShopCatalog.getFeaturedOnly(items: { [string]: ShopItem }, category: Category): { Entry }
	const entries: { Entry } = {}
	for itemId, item in items do
		if item.featuredOnly == true and item.category == category then
			table.insert(entries, { id = itemId, item = item })
		end
	end
	sortEntries(entries)
	return entries
end

const function getFeaturedDuration(): number
	return math.max(60, math.floor(ShopConfig.featured.refreshMinutes * 60))
end

function ShopCatalog.getLocalWindow(serverNow: number): (number, number, number)
	const duration = getFeaturedDuration()
	const startedAt = serverNow - (serverNow % duration)
	return startedAt, startedAt + duration, startedAt
end

function ShopCatalog.formatCountdown(seconds: number): string
	const remaining = math.max(0, math.floor(seconds))
	const hours = math.floor(remaining / 3600)
	const minutes = math.floor((remaining % 3600) / 60)
	return `Refreshes in {hours}h {minutes}m {remaining % 60}s`
end

return ShopCatalog
