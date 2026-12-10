const ReplicatedStorage = game:GetService("ReplicatedStorage")

const Instances = require("@Shared/Instances")
const Tags = require("@Shared/Tags")
const Theme = require("@Client/UI/Theme")

const WAIT_SECONDS = 10

const BOX = { "BackgroundColor3", "BackgroundTransparency", "BorderSizePixel" }
const TEXT = { "FontFace", "TextColor3", "TextSize", "TextYAlignment" }
const HINT = { "FontFace", "TextColor3" }

const BackpackStyle = {}

const function own(instance: Instance, properties: { string }): ()
	for _, property in properties do
		instance:ResetPropertyToDefault(property)
		instance:GetPropertyChangedSignal(property):Connect(function()
			if instance:IsPropertyModified(property) then
				instance:ResetPropertyToDefault(property)
			end
		end)
	end
end

function BackpackStyle.link(screen: ScreenGui): ()
	Theme.scaleScreen(screen)
	task.spawn(function()
		const design = ReplicatedStorage:WaitForChild("Design", WAIT_SECONDS)
		const sheet = if design ~= nil
			then design:WaitForChild("AscentStyle", WAIT_SECONDS)
			else nil
		if sheet == nil or not sheet:IsA("StyleSheet") then
			return
		end
		const link = Instance.new("StyleLink")
		link.StyleSheet = sheet
		link.Parent = screen
	end)
end

function BackpackStyle.slot(
	slot: GuiButton,
	name: TextLabel,
	number: TextLabel?,
	tip: TextLabel?
): ()
	Instances.setTag(slot, Tags.backpackSlot, true)
	own(slot, BOX)
	Instances.setTag(name, Tags.backpackSlotName, true)
	own(name, TEXT)
	if number ~= nil then
		Instances.setTag(number, Tags.backpackSlotNumber, true)
		own(number, TEXT)
	end
	if tip ~= nil then
		Instances.setTag(tip, Tags.backpackTooltip, true)
		own(tip, BOX)
		own(tip, TEXT)
	end
end

function BackpackStyle.panel(inventory: Frame): ()
	Instances.setTag(inventory, Tags.backpackPanel, true)
	own(inventory, BOX)
end

function BackpackStyle.search(frame: Frame): ()
	Instances.setTag(frame, Tags.backpackSearch, true)
	own(frame, BOX)
	frame.ChildAdded:Connect(function(child)
		if child:IsA("TextBox") or child:IsA("TextButton") then
			own(child, BOX)
			own(child, TEXT)
		end
	end)
end

function BackpackStyle.filter(button: TextButton): ()
	Instances.setTag(button, Tags.backpackFilter, true)
end

function BackpackStyle.hint(label: TextLabel): ()
	Instances.setTag(label, Tags.backpackHint, true)
	own(label, HINT)
end

function BackpackStyle.setEquipped(slot: GuiButton, equipped: boolean): ()
	Instances.setTag(slot, Tags.equipped, equipped)
end

function BackpackStyle.setDisabled(slot: GuiButton, disabled: boolean): ()
	Instances.setTag(slot, Tags.disabled, disabled)
end

function BackpackStyle.setTool(slot: GuiButton, tool: Tool?): ()
	Instances.setTag(slot, Tags.practice, tool ~= nil and tool:HasTag(Tags.practiceTool))
end

return BackpackStyle
