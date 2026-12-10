const GuiService = game:GetService("GuiService")
const UserInputService = game:GetService("UserInputService")

const Instances = require("@Shared/Instances")
const MenuUI = require("@Client/UI/Components/MenuUI")
const Screens = require("@Client/UI/Screens")
const Tags = require("@Shared/Tags")
const Theme = require("@Client/UI/Theme")
const Toggle = require("@Client/UI/Components/Toggle")
const WarnOnce = require("@Client/UI/WarnOnce")

type Prompt = {
	title: string,
	body: string,
	confirm: string,
	cancel: string,
	checkbox: string?,
	danger: boolean?,
	onAnswer: (confirmed: boolean, checked: boolean) -> (),
}

type Parts = {
	root: GuiObject,
	title: TextLabel,
	body: TextLabel,
	confirm: GuiButton,
	cancel: GuiButton,
	checkRow: GuiObject?,
	checkLabel: TextLabel?,
	setChecked: ((boolean) -> ())?,
}

const SCREEN_NAME = "AscentPrompt"
const DISPLAY_ORDER = 3_000_000

const warnMissing = WarnOnce.forPrefix("PromptDialog:")
local parts: Parts? = nil
const queue: { Prompt } = {}
local current: Prompt? = nil
local previousSelection: GuiObject?
local checked = false

const PromptDialog = {}

local showNext: () -> ()

const function answer(confirmed: boolean): ()
	const prompt = current
	const found = parts
	if prompt == nil or found == nil then
		return
	end
	MenuUI.playClick()
	current = nil
	const selected = GuiService.SelectedObject
	if selected ~= nil and selected:IsDescendantOf(found.root) then
		const previous = previousSelection
		GuiService.SelectedObject = if previous ~= nil and previous.Parent ~= nil
			then previous
			else nil
	end
	previousSelection = nil
	found.root.Visible = false
	prompt.onAnswer(confirmed, checked)
	showNext()
end

const function resolve(): Parts?
	const known = parts
	if known ~= nil then
		return known
	end
	const menu = Screens.find("MainMenu")
	const template = if menu ~= nil then menu:FindFirstChild("PromptDialog") else nil
	if menu == nil or template == nil or not template:IsA("GuiObject") then
		warnMissing(
			"PromptDialog",
			"MainMenu has no PromptDialog, so the kit's questions are skipped."
		)
		return nil
	end
	template.Visible = false

	const screen = Instance.new("ScreenGui")
	screen.Name = SCREEN_NAME
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.ScreenInsets = Enum.ScreenInsets.None
	screen.ZIndexBehavior = menu.ZIndexBehavior
	screen.DisplayOrder = DISPLAY_ORDER
	if const styleLink = menu:FindFirstChildOfClass("StyleLink") then
		styleLink:Clone().Parent = screen
	end
	Theme.scaleScreen(screen)
	const root = template:Clone()
	root.SelectionGroup = true
	root.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	root.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	root.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	root.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
	root.Parent = screen
	screen.Parent = menu.Parent

	const found: Parts = {
		root = root,
		title = Instances.expectLabel(root, "Title", true),
		body = Instances.expectLabel(root, "Body", true),
		confirm = Instances.expectButton(root, "Confirm", true),
		cancel = Instances.expectButton(root, "Cancel", true),
	}
	const row = Instances.findGuiObject(root, "DontShowAgain", true)
	const box = Instances.findTextButton(row, "ToggleButton")
	if row ~= nil and box ~= nil then
		found.checkRow = row
		found.checkLabel = Instances.findLabel(row, "Label")
		found.setChecked = Toggle(box, function(value)
			checked = value
		end)
	end
	found.confirm.Activated:Connect(function()
		answer(true)
	end)
	found.cancel.Activated:Connect(function()
		answer(false)
	end)
	root.Visible = false
	parts = found
	return found
end

showNext = function(): ()
	const found = parts
	if found == nil or current ~= nil then
		return
	end
	const prompt = table.remove(queue, 1)
	if prompt == nil then
		return
	end
	current = prompt
	found.title.Text = prompt.title
	found.body.Text = prompt.body
	Instances.setButtonText(found.confirm, prompt.confirm)
	Instances.setTag(found.confirm, Tags.danger, prompt.danger == true)
	Instances.setButtonText(found.cancel, prompt.cancel)
	checked = false
	const row = found.checkRow
	if row ~= nil then
		row.Visible = prompt.checkbox ~= nil
		if found.checkLabel ~= nil and prompt.checkbox ~= nil then
			found.checkLabel.Text = prompt.checkbox
		end
		if found.setChecked ~= nil then
			found.setChecked(false)
		end
	end
	found.root.Visible = true
	previousSelection = GuiService.SelectedObject
	if
		previousSelection ~= nil
		or UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	then
		GuiService.SelectedObject = found.cancel
	end
end

function PromptDialog.show(prompt: Prompt): boolean
	if resolve() == nil then
		return false
	end
	table.insert(queue, prompt)
	if current == nil then
		showNext()
	end
	return true
end

return PromptDialog
