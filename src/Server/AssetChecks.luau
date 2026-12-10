const ReplicatedStorage = game:GetService("ReplicatedStorage")
const ServerStorage = game:GetService("ServerStorage")
const StarterGui = game:GetService("StarterGui")

const ChatConfig = require("@Config/Chat")
const ConfigTypes = require("@Shared/ConfigTypes")
const CosmeticAssets = require("@Server/Cosmetics/CosmeticAssets")
const EconomyConfig = require("@Config/Economy")
const EconomyFeatures = require("@Shared/Shop/EconomyFeatures")
const GamePassesConfig = require("@Config/GamePasses")
const PermanentTools = require("@Server/Shop/PermanentTools")
const Rarities = require("@Shared/Rarities")
const TowerRegistry = require("@Server/Towers/TowerRegistry")

const COMPLETION_TOOLS_FOLDER = "CompletionTools"

const SCREEN_VERSIONS = {
	{ screen = "MainMenu", attribute = "MenuVersion", version = 2 },
	{ screen = "TowerGUI", attribute = "HudVersion", version = 2 },
}

const AssetChecks = {}
local started = false

const function checkShopItems(problems: { string }): ()
	for itemId, item in EconomyConfig.shop.items do
		const category: string = item.category
		if category ~= "Items" and category ~= "Trails" and category ~= "Auras" then
			table.insert(
				problems,
				`Shop item "{itemId}" has category "{category}", which is not Items, Trails or Auras. `
					.. `It is left out of the shop.`
			)
			continue
		end
		if not Rarities.is(item.rarity) then
			table.insert(
				problems,
				`Shop item "{itemId}" has rarity "{tostring(item.rarity)}", which is not Uncommon, Rare, `
					.. `Epic, Legendary or Mythic. It is left out of the shop.`
			)
			continue
		end
		if
			item.category ~= "Items" and not EconomyFeatures.cosmeticCategoryEnabled(item.category)
		then
			continue
		end
		if item.category == "Items" then
			const templateName = item.template or item.name
			if PermanentTools.findToolTemplate(templateName) == nil then
				table.insert(
					problems,
					`Shop item "{itemId}" hands out a Tool named "{templateName}", and there is no Tool by that name `
						.. `in ServerStorage > TicketShopItems > Tools. Buying it is refused.`
				)
			end
			continue
		end

		if EconomyConfig.cosmetics[item.category][itemId] == nil then
			table.insert(
				problems,
				`Shop item "{itemId}" sells a {item.category} cosmetic, and Config > Economy has no `
					.. `cosmetics.{item.category}.{itemId}. The shop key and the cosmetic key have to match `
					.. `exactly. Buying it is refused.`
			)
		end
	end
end

const function checkCosmeticCategory(
	problems: { string },
	category: ConfigTypes.CosmeticCategory,
	items: { [string]: ConfigTypes.CosmeticItem }
): ()
	for cosmeticId, item in items do
		const templateName = item.template or cosmeticId
		if CosmeticAssets.findTemplate(category, templateName) == nil then
			table.insert(
				problems,
				`Cosmetic "{category}.{cosmeticId}" needs something named "{templateName}" in `
					.. `ServerStorage > Cosmetics > {category}. Players can unlock and equip it, and nothing `
					.. `appears on them.`
			)
		end
	end
end

const function checkCosmetics(problems: { string }): ()
	if EconomyFeatures.cosmeticCategoryEnabled("Trails") then
		checkCosmeticCategory(problems, "Trails", EconomyConfig.cosmetics.Trails)
	end
	if EconomyFeatures.cosmeticCategoryEnabled("Auras") then
		checkCosmeticCategory(problems, "Auras", EconomyConfig.cosmetics.Auras)
	end
end

const function checkGamePasses(problems: { string }): ()
	for passName, pass in GamePassesConfig do
		if not EconomyFeatures.gamePassActive(pass) then
			continue
		end

		if pass.kind == "Tool" then
			if PermanentTools.findToolTemplate(pass.tool) == nil then
				table.insert(
					problems,
					`Game pass "{passName}" hands out a Tool named "{pass.tool}", and there is no Tool by that name `
						.. `in ServerStorage > TicketShopItems > Tools. Owning the pass does nothing.`
				)
			end
		elseif pass.kind == "VIP" then
			if EconomyConfig.cosmetics.Trails[pass.trail] == nil then
				table.insert(
					problems,
					`Game pass "{passName}" unlocks the trail "{pass.trail}", and Config > Economy has no `
						.. `cosmetics.Trails.{pass.trail}.`
				)
			end
			if ChatConfig.tags.styles[pass.chatTag] == nil then
				table.insert(
					problems,
					`Game pass "{passName}" gives the chat tag "{pass.chatTag}", and Config > Chat has no `
						.. `tags.styles.{pass.chatTag}. Owners get no tag.`
				)
			end
		end
	end
end

const function checkChatTags(problems: { string }): ()
	for tagName, style in ChatConfig.tags.styles do
		const colors = style.colors
		const stops = if colors ~= nil then #colors else 0
		if stops == 0 and style.color == nil then
			table.insert(
				problems,
				`Config > Chat tag "{tagName}" has neither a color nor colors, so it shows `
					.. "uncoloured."
			)
		end
		if stops >= 2 and string.find(style.text, "<", 1, true) ~= nil then
			table.insert(
				problems,
				`Config > Chat tag "{tagName}" is a gradient and has markup in its text, `
					.. "which shows as written. Keep a gradient tag's text plain."
			)
		end
	end

	for userId, tagName in ChatConfig.tags.byUser do
		if ChatConfig.tags.styles[tagName] == nil then
			table.insert(
				problems,
				`Config > Chat gives user {userId} the tag "{tagName}", and tags.styles has no entry by that name.`
			)
		end
	end

	for _, group in ChatConfig.tags.byGroup do
		for rank, tagName in group.roles do
			if ChatConfig.tags.styles[tagName] == nil then
				table.insert(
					problems,
					`Config > Chat gives rank {rank} in group {group.groupId} the tag "{tagName}", and tags.styles `
						.. `has no entry by that name.`
				)
			end
		end
	end
end

const function checkCompletionTools(problems: { string }): ()
	const folder = ServerStorage:FindFirstChild(COMPLETION_TOOLS_FOLDER)
	if folder == nil then
		return
	end

	const isTower: { [string]: boolean } = {}
	TowerRegistry.forEach(function(acronym: string)
		isTower[acronym] = true
	end)

	for _, towerFolder in folder:GetChildren() do
		const acronym = towerFolder.Name
		if isTower[acronym] ~= true then
			table.insert(
				problems,
				`ServerStorage > {COMPLETION_TOOLS_FOLDER} > {acronym} matches no tower, so nothing inside it is `
					.. `ever handed out. Check it against the tower's acronym.`
			)
			continue
		end

		if towerFolder:FindFirstChildOfClass("Tool") == nil then
			table.insert(
				problems,
				`ServerStorage > {COMPLETION_TOOLS_FOLDER} > {acronym} holds no Tool, so beating {acronym} awards `
					.. `nothing.`
			)
		end
	end
end

const function checkInterface(problems: { string }): ()
	if ReplicatedStorage:FindFirstChild("Design") == nil then
		table.insert(
			problems,
			"ReplicatedStorage has no Design folder, so the menu and HUD are drawn without their "
				.. "stylesheet. Copy it in from this release's place."
		)
	end
	if StarterGui:FindFirstChild("HUD") == nil then
		table.insert(
			problems,
			"StarterGui has no HUD, which holds the buttons and panels on screen while playing, "
				.. "so the menu never finishes loading. Copy it in from this release's place."
		)
	end
	for _, entry in SCREEN_VERSIONS do
		const gui = StarterGui:FindFirstChild(entry.screen)
		if gui ~= nil and gui:GetAttribute(entry.attribute) ~= entry.version then
			table.insert(
				problems,
				`StarterGui > {entry.screen} is from an older release, and this one draws its states and `
					.. "colours from ReplicatedStorage > Design. Replace it with this release's."
			)
		end
	end
end

function AssetChecks.start(): ()
	if started then
		return
	end
	started = true

	const problems: { string } = {}
	checkShopItems(problems)
	checkCosmetics(problems)
	checkGamePasses(problems)
	checkChatTags(problems)
	checkCompletionTools(problems)
	checkInterface(problems)

	const count = #problems
	if count == 0 then
		return
	end

	table.sort(problems)
	warn(
		`Ascent setup: {count} {if count == 1 then "thing is" else "things are"} configured but missing `
			.. `from the place. The game still runs; these do not.`
	)
	for _, problem in problems do
		warn(`  - {problem}`)
	end
end

return AssetChecks
