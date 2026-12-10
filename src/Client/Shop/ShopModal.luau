const Gifting = require("@Client/Shop/Gifting")
const Instances = require("@Shared/Instances")
const MenuUI = require("@Client/UI/Components/MenuUI")
const Trove = require("@Packages/trove")
const WarnOnce = require("@Client/UI/WarnOnce")

type Callbacks = {
	onOpened: () -> (),
	onClosed: () -> (),
}

const trove = Trove.new()

local shopMenu: GuiObject? = nil
local callbacks: Callbacks? = nil
local warnOnce = WarnOnce.forPrefix("[Shop]")

const ShopModal = {}

const function findModal(): GuiObject?
	if shopMenu == nil then
		return nil
	end

	return Instances.findGuiObject(shopMenu, "InfoModal", true)
end

function ShopModal.setup(menu: GuiObject, modalCallbacks: Callbacks): ()
	shopMenu = menu
	callbacks = modalCallbacks
	warnOnce = WarnOnce.forPrefix("[Shop]")
end

function ShopModal.close(): ()
	trove:Clean()

	const modal = findModal()
	if modal ~= nil then
		modal.Visible = false
	end

	if callbacks ~= nil then
		callbacks.onClosed()
	end
end

function ShopModal.show(fill: (modal: GuiObject, modalTrove: Trove.Trove) -> ()): boolean
	const modal = findModal()
	if modal == nil then
		warnOnce("missing-info-modal", "ShopMenu needs its existing InfoModal to show an item.")
		return false
	end

	trove:Clean()
	Gifting.reset(modal)
	fill(modal, trove)

	const cancel = modal:FindFirstChild("Cancel", true)
	if cancel ~= nil and cancel:IsA("GuiButton") then
		trove:Add(cancel.Activated:Connect(function()
			MenuUI.playClick()
			ShopModal.close()
		end))
	else
		warn("[Shop] InfoModal.Options needs a GuiButton named Cancel.")
	end

	if callbacks ~= nil then
		callbacks.onOpened()
	end
	modal.Visible = true
	return true
end

function ShopModal.destroy(): ()
	trove:Clean()
	shopMenu = nil
	callbacks = nil
end

return ShopModal
