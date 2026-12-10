const Formatting = require("@Shared/Formatting")
const Instances = require("@Shared/Instances")
const MessagesConfig = require("@Config/Messages")
const Rarities = require("@Shared/Rarities")
const ShopTypes = require("@Shared/Shop/ShopTypes")
const Tags = require("@Shared/Tags")
const WarnOnce = require("@Client/UI/WarnOnce")

type Item = ShopTypes.PublicItem

const ShopItemView = {}

const function findText(root: Instance, name: string): (TextLabel | TextButton)?
	const child = root:FindFirstChild(name, true)
	if child ~= nil and (child:IsA("TextLabel") or child:IsA("TextButton")) then
		return child
	end
	return nil
end

ShopItemView.warnOnce = WarnOnce.forPrefix("[Shop]")

function ShopItemView.formatPrice(price: number): string
	return if price <= 0 then MessagesConfig.shop.free else tostring(math.floor(price))
end

function ShopItemView.formatDiscount(fullPrice: number, price: number): string
	if price >= fullPrice then
		return Formatting.escapeRichText(ShopItemView.formatPrice(fullPrice))
	end

	const was = Formatting.escapeRichText(ShopItemView.formatPrice(fullPrice))
	const now = Formatting.escapeRichText(ShopItemView.formatPrice(price))
	return `<s><font transparency="0.45">{was}</font></s> {now}`
end

function ShopItemView.colorRichText(text: string, color: Color3): string
	return `<font color="#{color:ToHex()}">{Formatting.escapeRichText(text)}</font>`
end

function ShopItemView.setOptionalText(
	root: Instance,
	childName: string,
	text: string,
	color: Color3?
): ()
	const child = findText(root, childName)
	if child == nil then
		return
	end
	child.Text = text
	if color ~= nil then
		child.TextColor3 = color
	end
end

function ShopItemView.setOptionalPlainText(root: Instance, childName: string, text: string): ()
	const child = findText(root, childName)
	if child ~= nil then
		child:ResetPropertyToDefault("TextColor3")
		child.Text = text
	end
end

function ShopItemView.setOptionalRichText(root: Instance, childName: string, text: string): ()
	const child = findText(root, childName)
	if child ~= nil then
		child.RichText = true
		child.Text = text
	end
end

function ShopItemView.setModalDetails(modal: GuiObject, description: string, typeName: string): ()
	const messages = MessagesConfig.shop
	ShopItemView.setOptionalRichText(
		modal,
		"Description",
		Formatting.fill(
			messages.description,
			{ Description = Formatting.escapeRichText(description) }
		)
	)
	ShopItemView.setOptionalRichText(
		modal,
		"Type",
		Formatting.fill(messages.type, { Type = Formatting.escapeRichText(typeName) })
	)
end

function ShopItemView.findPurchaseButton(modal: GuiObject): TextButton?
	const purchase = Instances.findTextButton(modal, "Purchase", true)
	if purchase == nil then
		ShopItemView.warnOnce(
			"missing-info-purchase",
			"InfoModal.Options needs a TextButton named Purchase."
		)
	end
	return purchase
end

function ShopItemView.setOptionalVisible(root: Instance, childName: string, visible: boolean): ()
	const child = root:FindFirstChild(childName, true)
	if child ~= nil and child:IsA("GuiObject") then
		child.Visible = visible
	end
end

function ShopItemView.applyRarity(row: GuiObject, item: Item): ()
	const color = Rarities.getColor(item.rarity)
	ShopItemView.setOptionalText(row, "NameLabel", item.name, color)
	ShopItemView.setOptionalText(row, "RarityLabel", item.rarity, color)

	const glow = row:FindFirstChild("Glow")
	if glow ~= nil and glow:IsA("GuiObject") then
		glow.BackgroundColor3 = color
	end
	if const stroke = row:FindFirstChildOfClass("UIStroke") then
		stroke.Color = color
	end
end

function ShopItemView.setIcon(row: GuiObject, image: string): ()
	if not Formatting.hasImage(image) then
		return
	end

	if row:IsA("ImageLabel") or row:IsA("ImageButton") then
		row.Image = image
	end

	const icon = row:FindFirstChild("Icon", true)
	if icon ~= nil and (icon:IsA("ImageLabel") or icon:IsA("ImageButton")) then
		icon.Image = image
	end
end

function ShopItemView.applyButtonStyle(
	button: TextButton,
	isAvailable: boolean,
	active: boolean
): ()
	Instances.setTag(button, Tags.affordable, isAvailable)
	button.Active = active
	button.Interactable = active
end

return ShopItemView
