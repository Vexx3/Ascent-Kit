const LogService = game:GetService("LogService")

const AccountData = require("@Shared/Accounts/AccountData")
const EconomyFeatures = require("@Shared/Shop/EconomyFeatures")
const Formatting = require("@Shared/Formatting")
const GamePassesConfig = require("@Config/GamePasses")
const Gifting = require("@Client/Shop/Gifting")
const MenuUI = require("@Client/UI/Components/MenuUI")
const MessagesConfig = require("@Config/Messages")
const Notification = require("@Client/UI/Components/Notification")
const ShopItemView = require("@Client/Shop/ShopItemView")
const ShopModal = require("@Client/Shop/ShopModal")
const Trove = require("@Packages/trove")

type Entry = {
	name: string,
	id: number,
	layoutOrder: number,
}

type Product = {
	name: string,
	description: string,
	icon: string,
	price: number?,
}

const Data = AccountData.Client
const Messages = MessagesConfig.shop

const ENTRIES: { Entry } = {}
for passName, pass in GamePassesConfig do
	if EconomyFeatures.gamePassActive(pass) then
		table.insert(ENTRIES, { name = passName, id = pass.id, layoutOrder = 0 })
	end
end
table.sort(ENTRIES, function(left: Entry, right: Entry): boolean
	return left.id < right.id
end)
for layoutOrder, entry in ENTRIES do
	entry.layoutOrder = layoutOrder
end
table.freeze(ENTRIES)

const GamePassList = {}

const function robuxPrice(price: number): string
	return Formatting.fill(Messages.robuxPrice, { Price = tostring(math.floor(price)) })
end

const function openInfoModal(entry: Entry, product: Product): ()
	ShopModal.show(function(modal: GuiObject, modalTrove: Trove.Trove): ()
		ShopItemView.setOptionalPlainText(modal, "InfoName", product.name)
		ShopItemView.setOptionalText(
			modal,
			"InfoPrice",
			if product.price ~= nil then robuxPrice(product.price) else Messages.notForSale,
			nil
		)
		ShopItemView.setModalDetails(modal, product.description, Messages.types.GamePass)
		ShopItemView.setOptionalVisible(modal, "Rarity", false)
		ShopItemView.setOptionalVisible(modal, "Preview", false)
		if Gifting.canGift(entry.name) then
			Gifting.attach(modal, modalTrove, entry.name, ShopModal.close)
		end

		const purchase = ShopItemView.findPurchaseButton(modal)
		if purchase == nil then
			return
		end

		modalTrove:Add(Data.ObserveProductState(entry.name, function(state)
			purchase.Text = if state == "owned" then Messages.passOwned else Messages.purchase
			const canBuy = state == "purchasable"
			ShopItemView.applyButtonStyle(purchase, canBuy, canBuy)
		end) :: Trove.Trackable)
		modalTrove:Add(purchase.Activated:Connect(function()
			if Data.GetProductState(entry.name) ~= "purchasable" then
				return
			end

			MenuUI.playClick()
			ShopModal.close()
			const success, message = Data.PromptPurchase(entry.name)
			if not success then
				LogService:Warn(
					"[Shop] Could not open the purchase prompt for game pass {passId}: {reason}",
					{ passId = entry.id, reason = tostring(message) }
				)
				Notification.showError(Messages.promptFailed)
			end
		end))
	end)
end

const function showRow(list: GuiObject, row: ImageLabel, entry: Entry, product: Product): ()
	row.Name = `GamePass-{entry.id}`
	row.Visible = true
	row.LayoutOrder = entry.layoutOrder
	ShopItemView.setIcon(row, product.icon)

	ShopItemView.setOptionalText(row, "NameLabel", product.name, nil)
	ShopItemView.setOptionalText(row, "DescriptionLabel", product.description, nil)
	ShopItemView.setOptionalVisible(row, "TicketImage", false)

	const buyButton = row:FindFirstChild("BuyButton", true)
	if buyButton == nil or not buyButton:IsA("TextButton") then
		ShopItemView.warnOnce(
			"missing-game-pass-buy-button",
			`{list:GetFullName()}.Template needs a TextButton named BuyButton.`
		)
	else
		buyButton.Text = if product.price ~= nil then robuxPrice(product.price) else Messages.buy
		ShopItemView.applyButtonStyle(buyButton, true, true)
		buyButton.Activated:Connect(function()
			MenuUI.playClick()
			openInfoModal(entry, product)
		end)
		buyButton.MouseEnter:Connect(MenuUI.playHover)
	end

	row.Parent = list
end

const function readProduct(entry: Entry, info: { [string]: unknown }?): Product?
	if info == nil or info.IsForSale ~= true or info.CanBeSoldInThisGame == false then
		return nil
	end

	const rawName = info.Name
	if type(rawName) ~= "string" or rawName == "" then
		ShopItemView.warnOnce(
			`game-pass-product-name-{entry.id}`,
			`Game pass {entry.name} returned no live name.`
		)
		return nil
	end

	const rawIconId = info.IconImageAssetId
	const rawPrice = info.PriceInRobux
	local icon = ""
	local price: number? = nil
	if type(rawIconId) == "number" and rawIconId > 0 and math.isfinite(rawIconId) then
		icon = `rbxassetid://{math.floor(rawIconId)}`
	end
	if type(rawPrice) == "number" and rawPrice >= 0 and math.isfinite(rawPrice) then
		price = rawPrice
	end

	return {
		name = rawName,
		description = if type(info.Description) == "string" then info.Description else "",
		icon = icon,
		price = price,
	}
end

function GamePassList.setup(trove: Trove.Trove, list: GuiObject): ()
	const template = list:FindFirstChild("Template")
	if template == nil or not template:IsA("ImageLabel") then
		ShopItemView.warnOnce(
			"missing-game-pass-template",
			`{list:GetFullName()} needs its existing ImageLabel named Template.`
		)
		return
	end

	list.Visible = true
	template.Visible = false
	for _, entry in ENTRIES do
		const rowTrove = trove:Extend()
		trove:Add(Data.ObserveProductInfo(entry.name, function(info: { [string]: unknown }?): ()
			rowTrove:Clean()
			const product = readProduct(entry, info)
			if product ~= nil then
				showRow(list, rowTrove:Clone(template), entry, product)
			end
		end) :: Trove.Trackable)
	end
end

return GamePassList
