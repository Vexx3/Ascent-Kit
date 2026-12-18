const Workspace = game:GetService("Workspace")

const EconomyConfig = require("@Config/Economy")
const Featured = require("@Shared/Shop/Featured")
const Formatting = require("@Shared/Formatting")
const MessagesConfig = require("@Config/Messages")
const Notification = require("@Client/UI/Components/Notification")
const ShopCatalog = require("@Client/Shop/ShopCatalog")

const WARN_BEFORE_SECONDS = EconomyConfig.shop.featured.refreshWarning or 30
const NOTICE_SECONDS = 6

type FeaturedRotation = {
	sync: () -> number,
	updateCountdown: (root: GuiObject?) -> (),
	start: (getRoot: () -> GuiObject?, onRefresh: () -> ()) -> (),
	destroy: () -> (),
}

const FeaturedRotation = {}

function FeaturedRotation.new(): FeaturedRotation
	local refreshStartedAt = 0
	local refreshEndsAt = 0
	local countdown: thread? = nil

	const function getServerNow(): number
		return math.floor(Workspace:GetServerTimeNow())
	end

	const function sync(): number
		const start, duration = Featured.getWindow(getServerNow())
		refreshStartedAt = start
		refreshEndsAt = start + duration
		return start
	end

	const function updateCountdown(root: GuiObject?): ()
		if root == nil then
			return
		end

		const countdownFrame = root:FindFirstChild("CountdownFrame", true)
		if countdownFrame == nil then
			return
		end

		const duration = math.max(1, refreshEndsAt - refreshStartedAt)
		const remaining = math.max(0, refreshEndsAt - getServerNow())
		const ratio = math.clamp(remaining / duration, 0, 1)

		const label = countdownFrame:FindFirstChild("CountdownLabel", true)
		if label ~= nil and label:IsA("TextLabel") then
			label.Text = ShopCatalog.formatCountdown(remaining)
		end

		const fill = countdownFrame:FindFirstChild("Fill", true)
		if fill ~= nil and fill:IsA("GuiObject") then
			fill.AnchorPoint = Vector2.new(0, fill.AnchorPoint.Y)
			fill.Position = UDim2.new(0, 0, fill.Position.Y.Scale, fill.Position.Y.Offset)
			fill.Size = UDim2.new(ratio, 0, fill.Size.Y.Scale, fill.Size.Y.Offset)
		end
	end

	const function destroy(): ()
		if countdown ~= nil then
			task.cancel(countdown)
			countdown = nil
		end
	end

	const function start(getRoot: () -> GuiObject?, onRefresh: () -> ()): ()
		destroy()
		countdown = task.spawn(function()
			local previous = refreshEndsAt - getServerNow()
			while true do
				task.wait(1)
				const remaining = refreshEndsAt - getServerNow()
				if remaining <= 0 then
					onRefresh()
					previous = refreshEndsAt - getServerNow()
					Notification.show(MessagesConfig.shopRotation.refreshed, NOTICE_SECONDS)
				else
					if previous > WARN_BEFORE_SECONDS and remaining <= WARN_BEFORE_SECONDS then
						Notification.show(
							Formatting.fill(MessagesConfig.shopRotation.warning, {
								time = `{remaining} seconds`,
							}),
							NOTICE_SECONDS
						)
					end
					previous = remaining
					updateCountdown(getRoot())
				end
			end
		end)
	end

	return {
		sync = sync,
		updateCountdown = updateCountdown,
		start = start,
		destroy = destroy,
	}
end

return FeaturedRotation
