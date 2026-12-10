const Players = game:GetService("Players")

const BlinkClient = require("@SharedNetwork/BlinkClient")
const EconomyFeatures = require("@Shared/Shop/EconomyFeatures")
const Formatting = require("@Shared/Formatting")
const GamePassesConfig = require("@Config/GamePasses")
const MenuUI = require("@Client/UI/Components/MenuUI")
const MessagesConfig = require("@Config/Messages")
const Notification = require("@Client/UI/Components/Notification")
const Trove = require("@Packages/trove")
const WarnOnce = require("@Client/UI/WarnOnce")

type Parts = {
	gift: TextButton,
	form: GuiObject,
	recipientBox: TextBox,
	description: GuiObject?,
}

const Messages = MessagesConfig.gifts
const localPlayer = Players.LocalPlayer

const GIFT_TEXT = "Gift"

const MAX_NAME_LENGTH = 20
const REPLY_TIMEOUT = 30

const warnOnce = WarnOnce.forPrefix("[Shop]")

const function findParts(modal: GuiObject): Parts?
	const gift = modal:FindFirstChild("Gift", true)
	const form = modal:FindFirstChild("GiftingFrame", true)
	if gift == nil or not gift:IsA("TextButton") or form == nil or not form:IsA("GuiObject") then
		return nil
	end
	const recipientBox = form:FindFirstChild("RecipientBox", true)
	if recipientBox == nil or not recipientBox:IsA("TextBox") then
		warnOnce(
			"missing-gifting-box",
			"InfoModal.GiftingFrame needs a TextBox named RecipientBox."
		)
		return nil
	end
	const description = modal:FindFirstChild("DescriptionFrame", true)
	return {
		gift = gift,
		form = form,
		recipientBox = recipientBox,
		description = if description ~= nil and description:IsA("GuiObject")
			then description
			else nil,
	}
end

const function capLength(box: TextBox, limit: number): RBXScriptConnection
	return box:GetPropertyChangedSignal("Text"):Connect(function()
		const text = box.Text
		const length = utf8.len(text)
		if length ~= nil and length > limit then
			box.Text = string.sub(text, 1, (utf8.offset(text, limit + 1) or #text + 1) - 1)
		end
	end)
end

const Gifting = {}

function Gifting.canGift(passName: string): boolean
	const pass = GamePassesConfig[passName]
	return pass ~= nil and EconomyFeatures.giftProductId(pass) ~= nil
end

function Gifting.reset(modal: GuiObject): ()
	const parts = findParts(modal)
	if parts == nil then
		return
	end
	parts.gift.Visible = false
	parts.gift.Text = GIFT_TEXT
	parts.form.Visible = false
	parts.recipientBox.Text = ""
	if parts.description ~= nil then
		parts.description.Visible = true
	end
end

function Gifting.attach(
	modal: GuiObject,
	modalTrove: Trove.Trove,
	passName: string,
	close: () -> ()
): ()
	const parts = findParts(modal)
	if parts == nil then
		return
	end
	const gift, form = parts.gift, parts.form

	local open = true
	modalTrove:Add(function()
		open = false
	end)
	modalTrove:Add(capLength(parts.recipientBox, MAX_NAME_LENGTH))

	local sending = false
	gift.Visible = true
	modalTrove:Add(gift.Activated:Connect(function()
		MenuUI.playClick()
		if not form.Visible then
			form.Visible = true
			if parts.description ~= nil then
				parts.description.Visible = false
			end
			return
		end
		if sending then
			return
		end

		const recipient = Formatting.trim(parts.recipientBox.Text)
		if recipient == "" then
			Notification.showError(Messages.noRecipient)
			return
		end
		if string.lower(recipient) == string.lower(localPlayer.Name) then
			Notification.showError(Messages.notYourself)
			return
		end

		sending = true
		gift.Text = Messages.sending
		local answered = false
		const function finish(): ()
			answered = true
			sending = false
			gift.Text = GIFT_TEXT
		end

		task.delay(REPLY_TIMEOUT, function()
			if not answered then
				finish()
				Notification.showError(Messages.failed)
			end
		end)
		task.spawn(function()
			const ok, result = pcall(function()
				return BlinkClient.GiftGamePass.Invoke(passName, recipient)
			end)
			if answered then
				return
			end
			finish()
			if not ok then
				Notification.showError(Messages.failed)
			elseif not result.sent then
				Notification.showError(result.message)
			elseif open then
				close()
			end
		end)
	end))
end

return Gifting
