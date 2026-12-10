const GuiService = game:GetService("GuiService")
const RunService = game:GetService("RunService")
const UserInputService = game:GetService("UserInputService")

const Instances = require("@Shared/Instances")
const MenuUI = require("@Client/UI/Components/MenuUI")
const Tags = require("@Shared/Tags")

type Parts = {
	current: GuiButton,
	label: TextLabel,
	list: ScrollingFrame,
	template: TextButton,
	holder: GuiObject,
}

const MAX_SHOWN = 6
const GAP = 4

local closeOpen: (() -> ())? = nil

const function findList(container: Instance): ScrollingFrame?
	local node = container.Parent
	while node ~= nil do
		const list = node:FindFirstChild("DropdownList")
		if list ~= nil and list:IsA("ScrollingFrame") then
			return list
		end
		node = node.Parent
	end
	return nil
end

const function isShowing(object: GuiObject): boolean
	local node: Instance? = object
	while node ~= nil do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		elseif node:IsA("LayerCollector") then
			return node.Enabled
		end
		node = node.Parent
	end
	return false
end

const function listHeight(list: ScrollingFrame, template: GuiObject, count: number): number
	const optionHeight = (template:GetStyled("Size") :: UDim2).Y.Offset
	const layout = list:FindFirstChildWhichIsA("UIListLayout")
	const padding = list:FindFirstChildWhichIsA("UIPadding")
	const shown = math.min(count, MAX_SHOWN)
	const gaps = if layout ~= nil then layout.Padding.Offset * (shown - 1) else 0
	const edges = if padding ~= nil
		then padding.PaddingTop.Offset + padding.PaddingBottom.Offset
		else 0
	return optionHeight * shown + gaps + edges
end

const function resolve(container: GuiObject): Parts?
	const current = Instances.findButton(container, "Current")
	const label = Instances.findLabel(current, "CurrentSelected", true)
	const list = findList(container)
	const template = Instances.findTextButton(list, "Option")
	const holder = if list ~= nil then list.Parent else nil
	if
		current == nil
		or label == nil
		or list == nil
		or template == nil
		or holder == nil
		or not holder:IsA("GuiObject")
	then
		return nil
	end
	template.Visible = false
	list.Visible = false
	return { current = current, label = label, list = list, template = template, holder = holder }
end

const function attach(parts: Parts, fill: () -> GuiObject?): (() -> (), () -> ())
	const current, list, holder = parts.current, parts.list, parts.holder
	const watchers: { RBXScriptConnection } = {}
	local catcher: GuiButton? = nil

	const function close(): ()
		if closeOpen ~= close then
			return
		end
		closeOpen = nil
		for _, watcher in watchers do
			watcher:Disconnect()
		end
		table.clear(watchers)
		if catcher ~= nil then
			catcher:Destroy()
			catcher = nil
		end
		const selected = GuiService.SelectedObject
		if selected ~= nil and selected:IsDescendantOf(list) then
			GuiService.SelectedObject = if isShowing(current) then current else nil
		end
		list.Visible = false
		Instances.sweepGenerated(list)
	end

	const function open(): ()
		if closeOpen ~= nil then
			closeOpen()
		end
		closeOpen = close
		MenuUI.playClick()
		const landing = fill()
		local count = 0
		for _, child in list:GetChildren() do
			if child:IsA("GuiButton") and child.Visible then
				count += 1
			end
		end

		const scale = Instances.offsetScale(holder)
		const offset = (current.AbsolutePosition - holder.AbsolutePosition) / scale
		const room = holder.AbsoluteSize / scale
		const width = math.min(current.AbsoluteSize.X / scale, room.X)
		const wantedHeight = listHeight(list, parts.template, count)
		const above = math.clamp(offset.Y - GAP, 0, room.Y)
		const belowStart = math.clamp(offset.Y + current.AbsoluteSize.Y / scale + GAP, 0, room.Y)
		const below = room.Y - belowStart
		const opensBelow = wantedHeight <= below or below >= above
		const height = math.min(wantedHeight, if opensBelow then below else above)
		if width <= 0 or height <= 0 then
			close()
			return
		end
		const x = math.clamp(offset.X, 0, room.X - width)
		const y = if opensBelow then belowStart else above - height
		list.Position = UDim2.fromOffset(x, y)
		list.Size = UDim2.fromOffset(width, height)
		list.CanvasPosition = Vector2.zero
		list.Visible = true

		const blocker = Instance.new("ImageButton")
		blocker.Name = "DropdownCatcher"
		blocker.ImageTransparency = 1
		blocker.BackgroundTransparency = 1
		blocker.Size = UDim2.fromScale(1, 1)
		blocker.ZIndex = list.ZIndex - 1
		blocker.Selectable = false
		blocker.Activated:Connect(close)
		blocker.Parent = holder
		catcher = blocker

		const openedAt = current.AbsolutePosition
		const openedSize = holder.AbsoluteSize
		table.insert(
			watchers,
			RunService.Heartbeat:Connect(function()
				if
					not isShowing(current)
					or current.AbsolutePosition ~= openedAt
					or holder.AbsoluteSize ~= openedSize
				then
					close()
				end
			end)
		)
		table.insert(
			watchers,
			UserInputService.InputBegan:Connect(function(input)
				if
					input.KeyCode == Enum.KeyCode.ButtonB
					or input.KeyCode == Enum.KeyCode.Escape
				then
					close()
				end
			end)
		)
		if GuiService.SelectedObject ~= nil and landing ~= nil then
			GuiService.SelectedObject = landing
		end
	end

	const connections = {
		current.Activated:Connect(function()
			if closeOpen == close then
				MenuUI.playClick()
				close()
			else
				open()
			end
		end),
		current.MouseEnter:Connect(MenuUI.playHover),
	}
	const function destroy(): ()
		close()
		for _, connection in connections do
			connection:Disconnect()
		end
	end
	return close, destroy
end

const function addOption(parts: Parts, option: string, index: number): TextButton
	const item = parts.template:Clone()
	item.Name = option
	item.Text = option
	item.LayoutOrder = index
	item.Visible = true
	Instances.markGenerated(item)
	item.MouseEnter:Connect(MenuUI.playHover)
	item.Parent = parts.list
	return item
end

const Dropdown = {}

function Dropdown.choice(
	container: GuiObject,
	options: { string },
	onSelected: (string) -> ()
): (((string) -> ())?, (() -> ())?)
	const parts = resolve(container)
	if parts == nil or #options == 0 then
		return nil, nil
	end
	const label = parts.label
	label.Text = options[1]

	local close: () -> ()
	local destroy: () -> ()
	close, destroy = attach(parts, function()
		local landing: GuiObject? = nil
		for index, option in options do
			const item = addOption(parts, option, index)
			Instances.setTag(item, Tags.selected, option == label.Text)
			if option == label.Text then
				landing = item
			end
			item.Activated:Connect(function()
				MenuUI.playClick()
				label.Text = option
				close()
				onSelected(option)
			end)
		end
		return landing
	end)

	const function setValue(value: string): ()
		if table.find(options, value) ~= nil then
			label.Text = value
		end
	end
	return setValue, destroy
end

function Dropdown.checklist(
	container: GuiObject,
	options: { string },
	none: string,
	onChanged: (option: string, ticked: boolean) -> (),
	summary: ((ticked: { string }) -> string)?
): (((string, boolean) -> ())?, (() -> ())?)
	const parts = resolve(container)
	if parts == nil or #options == 0 then
		return nil, nil
	end
	const ticked: { [string]: boolean } = {}
	const function summarise(): ()
		const names: { string } = {}
		for _, option in options do
			if ticked[option] then
				table.insert(names, option)
			end
		end
		parts.label.Text = if summary ~= nil
			then summary(names)
			elseif #names > 0 then table.concat(names, ", ")
			else none
	end
	summarise()

	const _, destroy = attach(parts, function()
		local landing: GuiObject? = nil
		for index, option in options do
			const item = addOption(parts, option, index)
			Instances.setTag(item, Tags.checkable, true)
			Instances.setTag(item, Tags.on, ticked[option] == true)
			landing = landing or item
			item.Activated:Connect(function()
				MenuUI.playClick()
				const value = not ticked[option]
				ticked[option] = value
				Instances.setTag(item, Tags.on, value)
				summarise()
				onChanged(option, value)
			end)
		end
		return landing
	end)

	const function setTicked(option: string, value: boolean): ()
		ticked[option] = value
		summarise()
	end
	return setTicked, destroy
end

return Dropdown
