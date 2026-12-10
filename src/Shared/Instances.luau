const Tags = require("@Shared/Tags")

const WAIT_SECONDS = 10

const GENERATED_ATTRIBUTE = "AscentGenerated"

const Instances = {}

function Instances.expectChild(parent: Instance, name: string, recursive: boolean?): Instance
	const child = parent:FindFirstChild(name, recursive == true)
	if child == nil then
		error(`{parent:GetFullName()} is missing {name}`)
	end
	return child
end

function Instances.expectFrame(parent: Instance, name: string, recursive: boolean?): Frame
	const child = Instances.expectChild(parent, name, recursive)
	if not child:IsA("Frame") then
		error(`{child:GetFullName()} must be a Frame`)
	end
	return child
end

function Instances.expectLabel(parent: Instance, name: string, recursive: boolean?): TextLabel
	const child = Instances.expectChild(parent, name, recursive)
	if not child:IsA("TextLabel") then
		error(`{child:GetFullName()} must be a TextLabel`)
	end
	return child
end

function Instances.expectButton(parent: Instance, name: string, recursive: boolean?): GuiButton
	const child = Instances.expectChild(parent, name, recursive)
	if not child:IsA("GuiButton") then
		error(`{child:GetFullName()} must be a GuiButton`)
	end
	return child
end

function Instances.expectImage(parent: Instance, name: string, recursive: boolean?): ImageLabel
	const child = Instances.expectChild(parent, name, recursive)
	if not child:IsA("ImageLabel") then
		error(`{child:GetFullName()} must be an ImageLabel`)
	end
	return child
end

function Instances.expectScrollingFrame(
	parent: Instance,
	name: string,
	recursive: boolean?
): ScrollingFrame
	const child = Instances.expectChild(parent, name, recursive)
	if not child:IsA("ScrollingFrame") then
		error(`{child:GetFullName()} must be a ScrollingFrame`)
	end
	return child
end

function Instances.expectTextBox(parent: Instance, name: string, recursive: boolean?): TextBox
	const child = Instances.expectChild(parent, name, recursive)
	if not child:IsA("TextBox") then
		error(`{child:GetFullName()} must be a TextBox`)
	end
	return child
end

const function find(parent: Instance?, name: string, recursive: boolean?): Instance?
	return if parent ~= nil then parent:FindFirstChild(name, recursive == true) else nil
end

function Instances.findGuiObject(parent: Instance?, name: string, recursive: boolean?): GuiObject?
	const child = find(parent, name, recursive)
	return if child ~= nil and child:IsA("GuiObject") then child else nil
end

function Instances.findFrame(parent: Instance?, name: string, recursive: boolean?): Frame?
	const child = find(parent, name, recursive)
	return if child ~= nil and child:IsA("Frame") then child else nil
end

function Instances.findLabel(parent: Instance?, name: string, recursive: boolean?): TextLabel?
	const child = find(parent, name, recursive)
	return if child ~= nil and child:IsA("TextLabel") then child else nil
end

function Instances.findButton(parent: Instance?, name: string, recursive: boolean?): GuiButton?
	const child = find(parent, name, recursive)
	return if child ~= nil and child:IsA("GuiButton") then child else nil
end

function Instances.findTextButton(parent: Instance?, name: string, recursive: boolean?): TextButton?
	const child = find(parent, name, recursive)
	return if child ~= nil and child:IsA("TextButton") then child else nil
end

function Instances.findScrollingFrame(
	parent: Instance?,
	name: string,
	recursive: boolean?
): ScrollingFrame?
	const child = find(parent, name, recursive)
	return if child ~= nil and child:IsA("ScrollingFrame") then child else nil
end

function Instances.findImage(parent: Instance?, name: string, recursive: boolean?): ImageLabel?
	const child = find(parent, name, recursive)
	return if child ~= nil and child:IsA("ImageLabel") then child else nil
end

function Instances.waitForChildAsync(parent: Instance, name: string): Instance
	const child = parent:WaitForChild(name, WAIT_SECONDS)
	if child == nil then
		error(
			`Ascent needs {parent:GetFullName()}.{name}, and it is missing. See the Studio Structure guide.`
		)
	end
	return child
end

function Instances.setButtonText(button: GuiButton, text: string): ()
	const label = button:FindFirstChild("TextLabel")
	if label ~= nil and label:IsA("TextLabel") then
		label.Text = text
	elseif button:IsA("TextButton") then
		button.Text = text
	end
end

function Instances.setOutlineColor(label: TextLabel, color: Color3): ()
	label.TextStrokeColor3 = color
	const stroke = label:FindFirstChildOfClass("UIStroke")
	if stroke ~= nil then
		stroke.Color = color
	end
end

function Instances.getButtonText(button: GuiButton): string
	const label = button:FindFirstChild("TextLabel")
	if label ~= nil and label:IsA("TextLabel") then
		return label.Text
	elseif button:IsA("TextButton") then
		return button.Text
	end
	return button.Name
end

--[=[
	A property by name, where the name comes from an attribute or the
	framework's own list: one this class lacks, or Roblox has renamed, is a
	`false` rather than an error.
]=]
function Instances.readProperty(instance: Instance, property: string): (boolean, unknown)
	return pcall(function(): unknown
		return ((instance :: unknown) :: { [string]: unknown })[property]
	end)
end

function Instances.writeProperty(instance: Instance, property: string, value: unknown): boolean
	const written = pcall(function()
		((instance :: unknown) :: { [string]: unknown })[property] = value
	end)
	return written
end

function Instances.rememberProperty(instance: Instance, property: string): () -> ()
	if not instance:IsPropertyModified(property) then
		return function()
			instance:ResetPropertyToDefault(property)
		end
	end
	const properties = (instance :: unknown) :: { [string]: unknown }
	const value = properties[property]
	return function()
		properties[property] = value
	end
end

function Instances.setTag(instance: Instance, tag: Tags.Name, on: boolean): ()
	if on then
		instance:AddTag(tag)
	else
		instance:RemoveTag(tag)
	end
end

function Instances.offsetScale(container: Instance?): number
	local scale = 1
	local current: Instance? = container
	while current ~= nil do
		const uiScale = current:FindFirstChildOfClass("UIScale")
		if uiScale ~= nil then
			scale *= uiScale.Scale
		end
		if current:IsA("LayerCollector") then
			break
		end
		current = current.Parent
	end
	return scale
end

function Instances.fitToContent(frame: GuiObject, room: GuiObject?, margin: number?): () -> ()
	const layout = frame:FindFirstChildOfClass("UIListLayout")
	if layout == nil then
		return function() end
	end
	const padding = frame:FindFirstChildOfClass("UIPadding")
	frame.AutomaticSize = Enum.AutomaticSize.None

	const function resize(): ()
		const scale = Instances.offsetScale(frame)
		local height = layout.AbsoluteContentSize.Y / scale
		if padding ~= nil then
			height += padding.PaddingTop.Offset + padding.PaddingBottom.Offset
		end
		if room ~= nil then
			height = math.min(height, room.AbsoluteSize.Y / scale - (margin or 0))
		end
		frame.Size = UDim2.new(frame.Size.X, UDim.new(0, math.max(0, height)))
	end

	const connections = { layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(resize) }
	if room ~= nil then
		table.insert(connections, room:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize))
	end
	resize()
	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
	end
end

function Instances.markGenerated(instance: Instance): ()
	instance:SetAttribute(GENERATED_ATTRIBUTE, true)
end

function Instances.sweepGenerated(root: Instance): ()
	for _, descendant in root:GetDescendants() do
		if descendant:GetAttribute(GENERATED_ATTRIBUTE) == true then
			descendant:Destroy()
		end
	end
end

return Instances
