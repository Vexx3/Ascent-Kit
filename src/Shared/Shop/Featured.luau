const ConfigTypes = require("@Shared/ConfigTypes")
const EconomyConfig = require("@Config/Economy")

const ShopConfig = EconomyConfig.shop

const Featured = {}

function Featured.enabled(): boolean
	return ShopConfig.featured.enabled ~= false
end

function Featured.getWindow(atTime: number): (number, number)
	const duration = math.max(60, math.floor(ShopConfig.featured.refreshMinutes * 60))
	return atTime - (atTime % duration), duration
end

function Featured.pick(seed: number): { string }
	const candidates: { string } = {}
	if not Featured.enabled() then
		return candidates
	end
	for itemId, item in ShopConfig.items do
		if
			item.featuredOnly ~= true
			and table.find(ShopConfig.featured.categories, item.category) ~= nil
		then
			table.insert(candidates, itemId)
		end
	end
	table.sort(candidates)

	const random = Random.new(seed)
	for index = #candidates, 2, -1 do
		const other = random:NextInteger(1, index)
		candidates[index], candidates[other] = candidates[other], candidates[index]
	end
	for index = #candidates, ShopConfig.featured.itemCount + 1, -1 do
		candidates[index] = nil
	end
	return candidates
end

function Featured.isFeatured(itemId: string, seed: number): boolean
	return table.find(Featured.pick(seed), itemId) ~= nil
end

function Featured.getDiscountPercent(): number
	return math.clamp(math.floor(ShopConfig.featured.discountPercent), 0, 90)
end

function Featured.getPrice(item: ConfigTypes.ShopItem, isItemFeatured: boolean): number
	if not isItemFeatured then
		return item.price
	end

	const discounted = math.floor(item.price * (100 - Featured.getDiscountPercent()) / 100)
	return math.clamp(discounted, 1, item.price)
end

return Featured
