const GuiService = game:GetService("GuiService")
const RunService = game:GetService("RunService")
const UserInputService = game:GetService("UserInputService")

const Instances = require("@Shared/Instances")
const Trove = require("@Packages/trove")

const POINTER_GAP = Vector2.new(14, 18)

export type Tooltip = {
	show: (text: string) -> (),
	hide: () -> (),
	destroy: () -> (),
}

const Tooltip = {}

function Tooltip.new(label: TextLabel): Tooltip
	const trove = Trove.new()
	label.AnchorPoint = Vector2.zero
	label.RichText = true
	label.Visible = false

	const function follow(): ()
		const container = label.Parent
		if container == nil or not container:IsA("GuiObject") then
			return
		end
		const origin = container.AbsolutePosition
		const room = container.AbsoluteSize
		const size = label.AbsoluteSize
		const pointer = UserInputService:GetMouseLocation() - GuiService:GetGuiInset() - origin

		local x = pointer.X + POINTER_GAP.X
		if x + size.X > room.X then
			x = pointer.X - POINTER_GAP.X - size.X
		end
		local y = pointer.Y + POINTER_GAP.Y
		if y + size.Y > room.Y then
			y = pointer.Y - size.Y
		end
		const scale = Instances.offsetScale(container)
		label.Position = UDim2.fromOffset(math.max(x, 0) / scale, math.max(y, 0) / scale)
	end

	const function show(text: string): ()
		label.Text = text
		label.Visible = true
		follow()
		trove:Clean()
		trove:Add(RunService.PreRender:Connect(follow))
	end

	const function hide(): ()
		label.Visible = false
		trove:Clean()
	end

	return {
		show = show,
		hide = hide,
		destroy = function()
			hide()
			trove:Destroy()
		end,
	}
end

return Tooltip
