const ConfigModules = require("@Plugin/ConfigModules")

const ItemConfig = {}

type ShopEntry = {
	id: string,
	category: string,
	template: string,
}

type CosmeticEntry = {
	id: string,
	category: string,
	template: string,
}

type NamedPass = { name: string, pass: { [string]: any } }

type ToolPass = {
	name: string,
	tool: string,
}

type TrailPass = {
	name: string,
	trail: string,
	chatTag: string,
}

const read = ConfigModules.read

const asTable = ConfigModules.asTable

const asText = ConfigModules.asText

function ItemConfig.isReadable(): boolean
	return read("Economy") ~= nil
end

function ItemConfig.shopEntries(): { ShopEntry }
	const entries: { ShopEntry } = {}
	const economy = read("Economy")
	const shop = if economy ~= nil then asTable(economy.shop) else nil
	const items = if shop ~= nil then asTable(shop.items) else nil
	if items == nil then
		return entries
	end

	for id, value in items do
		const item = asTable(value)
		if item == nil then
			continue
		end
		const category = asText(item.category)
		if category == nil then
			continue
		end

		table.insert(entries, {
			id = tostring(id),
			category = category,
			template = if category == "Items"
				then asText(item.template) or asText(item.name) or ""
				else "",
		})
	end

	table.sort(entries, function(left: ShopEntry, right: ShopEntry): boolean
		return left.id < right.id
	end)
	return entries
end

function ItemConfig.categoryEnabled(category: string): boolean
	const economy = read("Economy")
	const enabled = if economy ~= nil then asTable(economy.enabled) else nil
	if enabled == nil then
		return true
	end
	if enabled.cosmetics == false then
		return false
	end
	const categories = asTable(enabled.cosmeticCategories)
	if categories == nil then
		return true
	end
	return categories[category] ~= false
end

const function cosmeticTable(): { [string]: any }?
	const economy = read("Economy")
	return if economy ~= nil then asTable(economy.cosmetics) else nil
end

function ItemConfig.cosmetics(): { CosmeticEntry }
	const entries: { CosmeticEntry } = {}
	const cosmetics = cosmeticTable()
	if cosmetics == nil then
		return entries
	end

	for _, category in { "Trails", "Auras" } do
		const group = asTable(cosmetics[category])
		if group == nil then
			continue
		end
		for id, value in group do
			const item = asTable(value)
			if item == nil then
				continue
			end
			const name = tostring(id)
			table.insert(entries, {
				id = name,
				category = category,
				template = asText(item.template) or name,
			})
		end
	end

	table.sort(entries, function(left: CosmeticEntry, right: CosmeticEntry): boolean
		if left.category ~= right.category then
			return left.category < right.category
		end
		return left.id < right.id
	end)
	return entries
end

function ItemConfig.hasCosmetic(category: string, id: string): boolean
	const cosmetics = cosmeticTable()
	const group: { [string]: any } = asTable(if cosmetics ~= nil then cosmetics[category] else nil)
		or {}
	return group[id] ~= nil
end

const function passes(kind: string): { NamedPass }
	const found: { NamedPass } = {}
	const gamePasses = read("GamePasses")
	if gamePasses == nil then
		return found
	end

	for name, value in gamePasses do
		const pass = asTable(value)
		if pass == nil or pass.kind ~= kind or pass.disabled == true then
			continue
		end
		table.insert(found, { name = tostring(name), pass = pass })
	end

	table.sort(found, function(left: NamedPass, right: NamedPass): boolean
		return left.name < right.name
	end)
	return found
end

function ItemConfig.toolPasses(): { ToolPass }
	const found: { ToolPass } = {}
	for _, entry in passes("Tool") do
		const tool = asText(entry.pass.tool)
		if tool ~= nil then
			table.insert(found, { name = entry.name, tool = tool })
		end
	end
	return found
end

function ItemConfig.trailPasses(): { TrailPass }
	const found: { TrailPass } = {}
	for _, entry in passes("VIP") do
		table.insert(found, {
			name = entry.name,
			trail = asText(entry.pass.trail) or "",
			chatTag = asText(entry.pass.chatTag) or "",
		})
	end
	return found
end

function ItemConfig.hasChatTagStyle(name: string): boolean
	const chat = read("Chat")
	const tags = if chat ~= nil then asTable(chat.tags) else nil
	const styles: { [string]: any } = asTable(if tags ~= nil then tags.styles else nil) or {}
	return styles[name] ~= nil
end

return ItemConfig
