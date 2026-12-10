const ShopCatalog = require("@Client/Shop/ShopCatalog")
const ShopTypes = require("@Shared/Shop/ShopTypes")

type FeaturedWindow = ShopTypes.FeaturedWindow

type FeaturedRotation = {
	sync: (featured: FeaturedWindow?) -> number,
	updateCountdown: (root: GuiObject?) -> (),
	start: (getRoot: () -> GuiObject?, onRefresh: () -> ()) -> (),
	destroy: () -> (),
}

const FeaturedRotation = {}

function FeaturedRotation.new(): FeaturedRotation
	local serverTimeOffset = 0
	local refreshStartedAt = 0
	local refreshEndsAt = 0
	local seed = 0
	local countdown: thread? = nil

	const function getServerNow(): number
		return os.time() + serverTimeOffset
	end

	const function getLocalWindow(): (number, number, number)
		return ShopCatalog.getLocalWindow(getServerNow())
	end

	const function sync(featured: FeaturedWindow?): number
		if featured ~= nil then
			serverTimeOffset = featured.serverTime - os.time()
			refreshStartedAt = featured.refreshStartedAt
			refreshEndsAt = featured.refreshEndsAt
			seed = featured.seed
		else
			refreshStartedAt, refreshEndsAt, seed = getLocalWindow()
		end

		if refreshEndsAt <= refreshStartedAt then
			refreshStartedAt, refreshEndsAt, seed = getLocalWindow()
		end

		return seed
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
			while true do
				if getServerNow() >= refreshEndsAt then
					onRefresh()
				else
					updateCountdown(getRoot())
				end

				task.wait(1)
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
