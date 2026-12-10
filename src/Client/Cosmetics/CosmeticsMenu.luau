const AccountTypes = require("@Shared/Accounts/AccountTypes")
const BlinkClient = require("@SharedNetwork/BlinkClient")
const ConfigTypes = require("@Shared/ConfigTypes")
const CosmeticTypes = require("@Shared/Cosmetics/CosmeticTypes")
const EconomyFeatures = require("@Shared/Shop/EconomyFeatures")
const Formatting = require("@Shared/Formatting")
const Instances = require("@Shared/Instances")
const MenuUI = require("@Client/UI/Components/MenuUI")
const MessagesConfig = require("@Config/Messages")
const Notification = require("@Client/UI/Components/Notification")
const Rarities = require("@Shared/Rarities")
const Tags = require("@Shared/Tags")
const Tooltip = require("@Client/UI/Components/Tooltip")
const Trove = require("@Packages/trove")
const WarnOnce = require("@Client/UI/WarnOnce")

type CosmeticCategory = ConfigTypes.CosmeticCategory
type ClientCosmetic = CosmeticTypes.PublicCosmetic
type CosmeticsState = CosmeticTypes.State
type PlayerData = AccountTypes.PlayerData

const CosmeticsMenu = {}

const LISTS: { [CosmeticCategory]: string } = {
	Trails = "TrailsList",
	Auras = "AurasList",
}

local menu: GuiObject? = nil
local hintTooltip: Tooltip.Tooltip? = nil
const catalog: { [CosmeticCategory]: { [string]: ClientCosmetic } } = {
	Trails = {},
	Auras = {},
}
const warnOnce = WarnOnce.forPrefix("[CosmeticsUI]")
const pendingEquip: { [string]: boolean? } = {}
local activeCategory: CosmeticCategory = if EconomyFeatures.cosmeticCategoryEnabled("Trails")
	then "Trails"
	else "Auras"
local searchQuery = ""
const setupTrove = Trove.new()
local refreshQueued = false
local render: () -> ()
local applyState: (CosmeticsState) -> ()

const function normalizeSearch(text: string): string
	return string.lower(Formatting.trim(text))
end

const function getSearchRank(cosmetic: ClientCosmetic): number
	if searchQuery == "" then
		return 0
	end

	const name = string.lower(cosmetic.name)
	if string.sub(name, 1, #searchQuery) == searchQuery then
		return 0
	end
	if string.find(name, searchQuery, 1, true) ~= nil then
		return 1
	end

	return 2
end

const function matchesSearch(cosmetic: ClientCosmetic): boolean
	return searchQuery == "" or getSearchRank(cosmetic) < 2
end

const function getSortedEntries(category: CosmeticCategory): { ClientCosmetic }
	const entries = {}

	for cosmeticId, cosmetic in catalog[category] do
		if not matchesSearch(cosmetic) then
			continue
		end

		const entry = table.clone(cosmetic)
		entry.id = cosmeticId
		table.insert(entries, entry)
	end

	table.sort(entries, function(a: ClientCosmetic, b: ClientCosmetic): boolean
		const aRank = getSearchRank(a)
		const bRank = getSearchRank(b)
		if aRank ~= bRank then
			return aRank < bRank
		end

		const aRarity = Rarities.getRank(a.rarity)
		const bRarity = Rarities.getRank(b.rarity)
		if aRarity ~= bRarity then
			return aRarity < bRarity
		end

		const aName = string.lower(a.name)
		const bName = string.lower(b.name)
		if aName ~= bName then
			return aName < bName
		end

		return a.id < b.id
	end)

	return entries
end

const function clearHover(): ()
	if hintTooltip ~= nil then
		hintTooltip.hide()
	end
end

const function applyCategoryVisibility(): ()
	if menu == nil then
		return
	end

	for category, listName in LISTS do
		const list = menu:FindFirstChild(listName, true)
		if list ~= nil and list:IsA("GuiObject") then
			list.Visible = category == activeCategory
		else
			warnOnce(`missing-list-{listName}`, `CosmeticsMenu is missing {listName}.`)
		end
		const tab = menu:FindFirstChild(`{category}Button`, true)
		if tab ~= nil then
			Instances.setTag(tab, Tags.selected, category == activeCategory)
		end
	end
end

const function setActiveCategory(category: CosmeticCategory): ()
	if activeCategory == category then
		applyCategoryVisibility()
		return
	end

	activeCategory = category
	clearHover()
	applyCategoryVisibility()
end

const function setupCategoryTab(tabHolder: Instance, category: CosmeticCategory): ()
	const buttonName = `{category}Button`
	const button = Instances.findButton(tabHolder, buttonName, true)
	if button == nil then
		warnOnce(
			`missing-{string.lower(category)}-button`,
			`ButtonTabHolder needs a GuiButton named {buttonName}.`
		)
	elseif not EconomyFeatures.cosmeticCategoryEnabled(category) then
		button:Destroy()
	else
		setupTrove:Add(button.Activated:Connect(function()
			MenuUI.playTab()
			setActiveCategory(category)
		end))
	end
end

const function showHover(cosmetic: ClientCosmetic): ()
	if hintTooltip == nil or cosmetic.unlocked then
		clearHover()
		return
	end

	hintTooltip.show(cosmetic.hint)
end

const function setName(button: GuiObject, cosmetic: ClientCosmetic): ()
	const nameLabel = button:FindFirstChild("CosmeticName", true)
	if nameLabel ~= nil and nameLabel:IsA("TextLabel") then
		nameLabel.Text = cosmetic.name
		nameLabel.TextColor3 = Rarities.getColor(cosmetic.rarity)
	else
		warnOnce("missing-cosmetic-name", "CosmeticButton needs a TextLabel named CosmeticName.")
	end
end

const function setOwnershipVisual(button: GuiObject, cosmetic: ClientCosmetic): ()
	Instances.setTag(button, Tags.equipped, cosmetic.equipped)
	Instances.setTag(button, Tags.locked, not cosmetic.unlocked)

	const status = button:FindFirstChild("OwnershipStatus")
	if status ~= nil and status:IsA("TextLabel") then
		const messages = MessagesConfig.cosmetics
		status.Text = if cosmetic.equipped
			then messages.statusEquipped or "Equipped"
			elseif cosmetic.unlocked then messages.statusOwned or "Owned"
			else ""
	else
		warnOnce(
			"missing-ownership-status",
			"CosmeticButton needs a TextLabel named OwnershipStatus."
		)
	end
end

const function isPressInput(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
end

const function requestEquip(cosmetic: ClientCosmetic): ()
	if pendingEquip[cosmetic.category] == true then
		return
	end
	if not cosmetic.unlocked then
		Notification.showError(cosmetic.hint)
		return
	end

	clearHover()
	MenuUI.playClick()
	pendingEquip[cosmetic.category] = true
	render()

	task.spawn(function()
		const requestedId = if cosmetic.equipped then "" else cosmetic.id
		const ok, result = pcall(function()
			return BlinkClient.SetEquippedCosmetic.Invoke(cosmetic.category, requestedId)
		end)

		pendingEquip[cosmetic.category] = nil

		if ok then
			if result.state ~= nil then
				applyState(result.state)
			end
			if result.success == false and result.message ~= "" then
				Notification.showError(result.message)
			end
		else
			Notification.showError(MessagesConfig.cosmetics.failed)
		end

		render()
	end)
end

const function connectCosmeticInput(button: GuiObject, cosmetic: ClientCosmetic): ()
	button.Active = true

	button.MouseEnter:Connect(function()
		MenuUI.playHover()
		showHover(cosmetic)
	end)
	button.MouseLeave:Connect(clearHover)

	if button:IsA("GuiButton") then
		button.Interactable = pendingEquip[cosmetic.category] ~= true
		button.Activated:Connect(function()
			requestEquip(cosmetic)
		end)
	else
		button.InputBegan:Connect(function(input)
			if isPressInput(input) then
				requestEquip(cosmetic)
			end
		end)
	end
end

const function renderButton(
	list: GuiObject,
	template: GuiObject,
	cosmetic: ClientCosmetic,
	layoutOrder: number
): ()
	const button = template:Clone() :: GuiObject
	button.Name = cosmetic.id
	button.Visible = true
	button.LayoutOrder = layoutOrder
	Instances.markGenerated(button)

	const glow = button:FindFirstChild("Glow")
	if glow ~= nil and glow:IsA("GuiObject") then
		glow.BackgroundColor3 = Rarities.getColor(cosmetic.rarity)
	end
	const stroke = button:FindFirstChildOfClass("UIStroke")
	if stroke ~= nil then
		stroke.Color = Rarities.getColor(cosmetic.rarity)
	end

	setName(button, cosmetic)
	setOwnershipVisual(button, cosmetic)
	connectCosmeticInput(button, cosmetic)

	button.Parent = list
end

const function renderCategory(category: CosmeticCategory): ()
	if menu == nil then
		return
	end

	const listName = LISTS[category]
	const list = menu:FindFirstChild(listName, true)
	if list == nil or not list:IsA("GuiObject") then
		warnOnce(`missing-list-{listName}`, `CosmeticsMenu is missing {listName}.`)
		return
	end

	const template = list:FindFirstChild("CosmeticButton")
	if template == nil or not template:IsA("GuiObject") then
		warnOnce(
			`missing-template-{listName}`,
			`{list:GetFullName()} needs a GuiObject named CosmeticButton.`
		)
		return
	end

	template.Visible = false
	Instances.sweepGenerated(list)

	for index, cosmetic in getSortedEntries(category) do
		renderButton(list, template, cosmetic, index)
	end
end

const function requestState(): ()
	task.spawn(function()
		const ok, state = pcall(function()
			return BlinkClient.GetCosmeticsState.Invoke()
		end)

		if ok then
			applyState(state)
		end
	end)
end

const function queueStateRefresh(): ()
	if refreshQueued then
		return
	end

	refreshQueued = true
	task.defer(function()
		refreshQueued = false
		requestState()
	end)
end

render = function()
	if menu == nil then
		return
	end

	renderCategory("Trails")
	renderCategory("Auras")
	applyCategoryVisibility()
end

applyState = function(state: CosmeticsState)
	if not state.success then
		return
	end
	catalog.Trails = state.catalog.Trails
	catalog.Auras = state.catalog.Auras

	render()
end

function CosmeticsMenu.applyPlayerData(): ()
	queueStateRefresh()
end

function CosmeticsMenu.setup(cosmeticsMenu: GuiObject?): ()
	if cosmeticsMenu == nil then
		warnOnce("missing-cosmetics-menu", "Main.MenusContainer.CosmeticsMenu was not found.")
		return
	end

	setupTrove:Clean()
	if hintTooltip ~= nil then
		hintTooltip.destroy()
		hintTooltip = nil
	end

	menu = cosmeticsMenu
	activeCategory = if EconomyFeatures.cosmeticCategoryEnabled("Trails") then "Trails" else "Auras"

	const hoverInstance = cosmeticsMenu:FindFirstChild("HintHover", true)
	const hover = if hoverInstance ~= nil and hoverInstance:IsA("TextLabel")
		then hoverInstance
		else nil
	if hover ~= nil then
		hintTooltip = Tooltip.new(hover)
	else
		warnOnce("missing-hint-hover", "CosmeticsMenu needs a TextLabel named HintHover.")
	end

	const searchInstance = cosmeticsMenu:FindFirstChild("SearchBox", true)
	const searchBox = if searchInstance ~= nil and searchInstance:IsA("TextBox")
		then searchInstance
		else nil
	if searchBox ~= nil then
		searchQuery = normalizeSearch(searchBox.Text)
		setupTrove:Add(searchBox:GetPropertyChangedSignal("Text"):Connect(function()
			searchQuery = normalizeSearch(searchBox.Text)
			render()
		end))
	else
		searchQuery = ""
		warnOnce("missing-search-box", "CosmeticsMenu can include a TextBox named SearchBox.")
	end

	const tabHolder = cosmeticsMenu:FindFirstChild("ButtonTabHolder", true)
	if tabHolder ~= nil then
		setupCategoryTab(tabHolder, "Trails")
		setupCategoryTab(tabHolder, "Auras")
	else
		warnOnce("missing-tab-holder", "CosmeticsMenu can include a Frame named ButtonTabHolder.")
	end

	setupTrove:Add(BlinkClient.CosmeticsStateUpdate.On(applyState) :: Trove.Trackable)

	render()
	requestState()
end

function CosmeticsMenu.destroy(): ()
	setupTrove:Clean()
	if hintTooltip ~= nil then
		hintTooltip.destroy()
		hintTooltip = nil
	end

	menu = nil
	searchQuery = ""
	refreshQueued = false
	table.clear(pendingEquip)
end

return CosmeticsMenu
