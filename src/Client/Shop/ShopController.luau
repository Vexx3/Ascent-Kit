const BlinkClient = require("@SharedNetwork/BlinkClient")
const ConfigTypes = require("@Shared/ConfigTypes")
const CosmeticPreview = require("@Client/Cosmetics/CosmeticPreview")
const Featured = require("@Shared/Shop/Featured")
const FeaturedRotation = require("@Client/Shop/FeaturedRotation")
const Formatting = require("@Shared/Formatting")
const GamePassList = require("@Client/Shop/GamePassList")
const Instances = require("@Shared/Instances")
const MenuUI = require("@Client/UI/Components/MenuUI")
const MessagesConfig = require("@Config/Messages")
const Notification = require("@Client/UI/Components/Notification")
const ProjectConfig = require("@Config/Project")
const Rarities = require("@Shared/Rarities")
const ShopCatalog = require("@Client/Shop/ShopCatalog")
const ShopItemView = require("@Client/Shop/ShopItemView")
const ShopModal = require("@Client/Shop/ShopModal")
const ShopTypes = require("@Shared/Shop/ShopTypes")
const Tags = require("@Shared/Tags")
const Trove = require("@Packages/trove")

type Category = ConfigTypes.ShopCategory
type CosmeticCategory = ConfigTypes.CosmeticCategory

type SectionId = "Featured" | "All"

type ClientShopItem = ShopTypes.PublicItem
type FeaturedState = ShopTypes.FeaturedWindow
type PurchaseResult = ShopTypes.PurchaseResult
type ShopState = ShopTypes.State

type ShopEntry = ShopCatalog.Entry

const ShopController = {}

const trove = Trove.new()

const DEFAULT_SECTION: SectionId = "Featured"
const GAME_PASS_LIST_NAME = "GamepassList"
const Messages = MessagesConfig.shop

const FEATURED_LIST_NAME = "FeaturedList"
const ROTATION_PARTS = { "FeatureHeader", "CountdownFrame", "FeatureList" }
const ALL_LIST_NAME = "AllList"
const SECTIONS: { { id: SectionId, listName: string, buttonName: string } } = {
	{ id = "Featured", listName = FEATURED_LIST_NAME, buttonName = "FeaturedButton" },
	{ id = "All", listName = ALL_LIST_NAME, buttonName = "AllButton" },
}
const ALL_CATEGORY_LIST_NAMES: { [Category]: string } = {
	Trails = "TrailsList",
	Auras = "AurasList",
	Items = "ItemsList",
}
const FEATURED_ITEMS_LIST_NAMES: { [Category]: string } = {
	Items = "ItemsList",
}

local shopMenu: GuiObject? = nil
local catalog: { [string]: ClientShopItem } = {}
local tickets = 0
local ownedShopItems: { string } = {}
const pendingItems: { [string]: boolean? } = {}
const sectionTrove = Trove.new()
local activeSection: SectionId = DEFAULT_SECTION
local featuredEntries: { ShopEntry } = {}
local featuredIds: { string } = {}
local discountPercent = 0
const featuredRotation = FeaturedRotation.new()
local started = false
local render: () -> ()

const function isOwned(itemId: string): boolean
	return table.find(ownedShopItems, itemId) ~= nil
end

const function getTypeName(category: Category): string
	return Messages.types[category] or category
end

const function refreshFeaturedEntries(featuredState: FeaturedState?): ()
	const seed = featuredRotation.sync(featuredState)
	featuredIds = Featured.pick(seed)
	discountPercent = if featuredState ~= nil
		then featuredState.discountPercent
		else Featured.getDiscountPercent()

	featuredEntries = {}
	for _, itemId in featuredIds do
		const item = catalog[itemId]
		if item ~= nil then
			table.insert(featuredEntries, { id = itemId, item = item })
		end
	end
end

const function getPrice(itemId: string, item: ClientShopItem): number
	if discountPercent <= 0 or table.find(featuredIds, itemId) == nil then
		return item.price
	end
	return math.clamp(math.floor(item.price * (100 - discountPercent) / 100), 1, item.price)
end

const function getFeaturedRoot(): GuiObject?
	if shopMenu == nil then
		return nil
	end

	const root = shopMenu:FindFirstChild(FEATURED_LIST_NAME, true)
	if root ~= nil and root:IsA("GuiObject") then
		return root
	end

	return nil
end

const function updateFeaturedCountdown(): ()
	featuredRotation.updateCountdown(getFeaturedRoot())
end

const function hideRotation(root: GuiObject): ()
	for _, name in ROTATION_PARTS do
		const part = root:FindFirstChild(name)
		if part ~= nil and part:IsA("GuiObject") then
			part.Visible = false
		end
	end
end

const function startFeaturedCountdown(): ()
	if not Featured.enabled() then
		const root = getFeaturedRoot()
		if root ~= nil then
			hideRotation(root)
		end
		return
	end
	featuredRotation.start(getFeaturedRoot, function()
		refreshFeaturedEntries(nil)
		render()
	end)
end

const function getOwnedText(item: ClientShopItem): string
	return if item.price <= 0 then Messages.obtained else Messages.owned
end

const function updateBuyButton(button: TextButton, itemId: string, item: ClientShopItem): ()
	const pending = pendingItems[itemId] == true
	const owned = isOwned(itemId)
	const price = getPrice(itemId, item)

	if owned then
		button.Text = getOwnedText(item)
		ShopItemView.applyButtonStyle(button, false, false)
	elseif pending then
		button.Text = Messages.pending
		ShopItemView.applyButtonStyle(button, false, false)
	else
		button.Text = ShopItemView.formatPrice(price)
		ShopItemView.applyButtonStyle(button, tickets >= price, true)
	end
end

local requestPurchase: (itemId: string) -> boolean

const function updateSectionVisibility(showLists: boolean): ()
	if shopMenu == nil then
		return
	end

	for _, section in SECTIONS do
		const list = shopMenu:FindFirstChild(section.listName, true)
		if list ~= nil and list:IsA("GuiObject") then
			list.Visible = showLists and section.id == activeSection
		end
		if const button = shopMenu:FindFirstChild(section.buttonName, true) then
			Instances.setTag(button, Tags.selected, section.id == activeSection)
		end
	end
end

const function updateSectionButtonVisibility(visible: boolean): ()
	if shopMenu == nil then
		return
	end

	for _, section in SECTIONS do
		const button = shopMenu:FindFirstChild(section.buttonName, true)
		if button ~= nil and button:IsA("GuiObject") then
			button.Visible = visible
		end
	end
end

const function openTicketItemInfoModal(itemId: string, item: ClientShopItem): ()
	ShopModal.show(function(modal: GuiObject, modalTrove: Trove.Trove): ()
		const rarityColor = Rarities.getColor(item.rarity)

		ShopItemView.setOptionalText(modal, "InfoName", item.name, rarityColor)
		ShopItemView.setOptionalRichText(
			modal,
			"InfoPrice",
			ShopItemView.formatDiscount(item.price, getPrice(itemId, item))
		)
		ShopItemView.setModalDetails(modal, item.description, getTypeName(item.category))
		ShopItemView.setOptionalVisible(modal, "Rarity", true)
		ShopItemView.setOptionalRichText(
			modal,
			"Rarity",
			Formatting.fill(Messages.rarity, {
				Rarity = ShopItemView.colorRichText(item.rarity, rarityColor),
			})
		)
		const previewable = item.category ~= "Items"
		ShopItemView.setOptionalVisible(modal, "Preview", previewable)

		const preview = modal:FindFirstChild("Preview", true)
		if previewable and preview ~= nil and preview:IsA("GuiButton") then
			modalTrove:Add(preview.MouseEnter:Connect(MenuUI.playHover))
			modalTrove:Add(preview.Activated:Connect(function()
				MenuUI.playClick()
				CosmeticPreview.startAsync(item.category :: CosmeticCategory, itemId)
			end))
			modalTrove:Add(CosmeticPreview.stop)
		end

		const purchase = ShopItemView.findPurchaseButton(modal)
		if purchase == nil then
			return
		end

		updateBuyButton(purchase, itemId, item)
		modalTrove:Add(purchase.Activated:Connect(function()
			if pendingItems[itemId] == true or isOwned(itemId) then
				return
			end

			MenuUI.playClick()
			ShopModal.close()
			requestPurchase(itemId)
		end))
	end)
end

requestPurchase = function(itemId: string): boolean
	const item = catalog[itemId]
	if item == nil or pendingItems[itemId] == true or isOwned(itemId) then
		return false
	end

	const price = getPrice(itemId, item)
	if tickets < price then
		Notification.showError(
			Formatting.fill(Messages.notEnough, { Currency = ProjectConfig.currencyWordPlural })
		)
		return false
	end

	pendingItems[itemId] = true
	render()

	task.spawn(function()
		const ok, result = pcall(function()
			return BlinkClient.PurchaseTicketShopItem.Invoke(itemId, price)
		end)

		pendingItems[itemId] = nil

		if ok then
			const purchaseResult: PurchaseResult = result
			tickets = purchaseResult.tickets
			ownedShopItems = table.clone(purchaseResult.ownedShopItems)
			Notification.show(
				purchaseResult.message,
				nil,
				if purchaseResult.success then "Purchase" else "Error"
			)
		else
			Notification.showError(Messages.failed)
		end
		render()
	end)

	return true
end

const function createEntry(
	list: GuiObject,
	template: GuiObject,
	entry: ShopEntry,
	layoutOrder: number
): ()
	const itemId = entry.id
	const item = entry.item
	const row = template:Clone() :: GuiObject

	row.Name = itemId
	row.Visible = true
	row.LayoutOrder = layoutOrder
	Instances.markGenerated(row)

	ShopItemView.setOptionalText(row, "NameLabel", item.name, nil)
	ShopItemView.setOptionalText(row, "DescriptionLabel", item.description, nil)
	ShopItemView.setOptionalRichText(
		row,
		"PriceLabel",
		ShopItemView.formatDiscount(item.price, getPrice(itemId, item))
	)
	ShopItemView.setOptionalVisible(row, "TicketImage", not isOwned(itemId))
	ShopItemView.setIcon(row, item.icon)
	ShopItemView.applyRarity(row, item)

	const buyButton = row:FindFirstChild("BuyButton", true)
	if buyButton == nil or not buyButton:IsA("TextButton") then
		ShopItemView.warnOnce(
			`missing-buy-button-{list.Name}`,
			`{list:GetFullName()}.Template needs a TextButton named BuyButton.`
		)
	else
		updateBuyButton(buyButton, itemId, item)

		buyButton.Activated:Connect(function()
			if pendingItems[itemId] == true or isOwned(itemId) then
				return
			end

			MenuUI.playClick()
			openTicketItemInfoModal(itemId, item)
		end)

		buyButton.MouseEnter:Connect(MenuUI.playHover)
	end

	row.Parent = list
end

const function renderTargetList(list: GuiObject, entries: { ShopEntry }): ()
	const template = list:FindFirstChild("Template")
	if template == nil or not template:IsA("GuiObject") then
		ShopItemView.warnOnce(
			`missing-template-{list.Name}`,
			`{list:GetFullName()} is missing a GuiObject named Template.`
		)
		return
	end

	list.Visible = true
	template.Visible = false
	Instances.sweepGenerated(list)

	for index, entry in entries do
		createEntry(list, template, entry, index)
	end
end

const function getTargetList(sectionRoot: GuiObject, listName: string): GuiObject?
	const target = sectionRoot:FindFirstChild(listName, true)
	if target == nil or not target:IsA("GuiObject") then
		ShopItemView.warnOnce(
			`missing-list-{listName}`,
			`{sectionRoot:GetFullName()} is missing a GuiObject named {listName}.`
		)
		return nil
	end

	return target
end

const function renderGamePasses(): ()
	const featuredRoot = getFeaturedRoot()
	if featuredRoot == nil then
		return
	end

	const list = getTargetList(featuredRoot, GAME_PASS_LIST_NAME)
	if list ~= nil then
		GamePassList.render(list)
	end
end

const function renderCategoryList(
	sectionRoot: GuiObject,
	listNames: { [Category]: string },
	category: Category,
	featuredOnly: boolean
): ()
	const listName = listNames[category]
	if listName == nil then
		return
	end

	const targetList = getTargetList(sectionRoot, listName)
	if targetList == nil then
		return
	end

	const entries = if featuredOnly
		then ShopCatalog.getFeaturedOnly(catalog, category)
		else ShopCatalog.getEntries(catalog, category)
	renderTargetList(targetList, entries)
end

const function selectSection(sectionId: SectionId): ()
	activeSection = sectionId
	ShopModal.close()
end

const function setupSectionButtons(): ()
	if shopMenu == nil then
		return
	end

	sectionTrove:Clean()

	for _, section in SECTIONS do
		const button = shopMenu:FindFirstChild(section.buttonName, true)
		if button == nil or not button:IsA("GuiButton") then
			ShopItemView.warnOnce(
				`missing-section-button-{section.buttonName}`,
				`ShopMenu is missing a GuiButton named {section.buttonName}.`
			)
			continue
		end

		button.Active = true
		sectionTrove:Add(button.Activated:Connect(function()
			selectSection(section.id)
			MenuUI.playTab()
		end))
		sectionTrove:Add(button.MouseEnter:Connect(MenuUI.playHover))
	end
end

render = function()
	if shopMenu == nil then
		return
	end

	if #featuredEntries == 0 then
		refreshFeaturedEntries(nil)
	end

	ShopModal.close()

	const featuredRoot = getFeaturedRoot()
	if featuredRoot == nil then
		ShopItemView.warnOnce(
			"missing-section-FeaturedList",
			"ShopMenu is missing a GuiObject named FeaturedList."
		)
	else
		const featureList = getTargetList(featuredRoot, "FeatureList")
		if featureList ~= nil then
			renderTargetList(featureList, featuredEntries)
		end
		renderCategoryList(featuredRoot, FEATURED_ITEMS_LIST_NAMES, "Items", true)
		renderGamePasses()
	end

	const allRoot = shopMenu:FindFirstChild(ALL_LIST_NAME, true)
	if allRoot == nil or not allRoot:IsA("GuiObject") then
		ShopItemView.warnOnce(
			"missing-section-AllList",
			"ShopMenu is missing a GuiObject named AllList."
		)
	else
		renderCategoryList(allRoot, ALL_CATEGORY_LIST_NAMES, "Items", false)
		renderCategoryList(allRoot, ALL_CATEGORY_LIST_NAMES, "Trails", false)
		renderCategoryList(allRoot, ALL_CATEGORY_LIST_NAMES, "Auras", false)
	end

	updateSectionVisibility(true)
	if Featured.enabled() then
		updateFeaturedCountdown()
	end
end

const function applyState(state: ShopState): ()
	tickets = state.tickets
	ownedShopItems = table.clone(state.ownedShopItems)
	catalog = state.items
	refreshFeaturedEntries(state.featured)

	render()
end

function ShopController.applyPlayerData(balance: number, owned: { string }): ()
	tickets = balance
	ownedShopItems = table.clone(owned)

	render()
end

function ShopController.setup(menu: GuiObject?): ()
	if started then
		return
	end

	if menu == nil then
		ShopItemView.warnOnce("missing-shop-menu", "Main.MenusContainer.ShopMenu was not found.")
		return
	end
	started = true

	shopMenu = menu
	catalog = ShopCatalog.getLocal()
	activeSection = DEFAULT_SECTION
	GamePassList.setup(trove, renderGamePasses)
	ShopModal.setup(menu, {
		onOpened = function()
			updateSectionVisibility(false)
			updateSectionButtonVisibility(false)
		end,
		onClosed = function()
			updateSectionButtonVisibility(true)
			updateSectionVisibility(true)
		end,
	})
	refreshFeaturedEntries(nil)
	setupSectionButtons()
	ShopModal.close()
	render()
	startFeaturedCountdown()

	trove:Add(task.spawn(function()
		const ok, state = pcall(function()
			return BlinkClient.GetTicketShopState.Invoke()
		end)

		if ok and started then
			applyState(state)
		end
	end))
end

function ShopController.destroy(): ()
	if not started then
		return
	end
	started = false
	featuredRotation.destroy()
	ShopModal.destroy()
	sectionTrove:Clean()
	trove:Clean()
	shopMenu = nil
	table.clear(pendingItems)
end

return ShopController
