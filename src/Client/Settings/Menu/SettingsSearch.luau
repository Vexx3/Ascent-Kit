const RunService = game:GetService("RunService")
const UserInputService = game:GetService("UserInputService")

const Formatting = require("@Shared/Formatting")
const Instances = require("@Shared/Instances")
const MenuUI = require("@Client/UI/Components/MenuUI")
const Trove = require("@Packages/trove")

export type Tab = { button: GuiButton, frame: ScrollingFrame }

const SettingsSearch = {}

const function isAvailable(row: GuiObject, tab: Tab): boolean
	local parent: Instance? = row
	while parent ~= nil and parent ~= tab.frame do
		if parent:IsA("GuiObject") and not parent.Visible then
			return false
		end
		parent = parent.Parent
	end
	return parent == tab.frame and tab.button.Visible
end

const function scrollToAsync(frame: ScrollingFrame, row: GuiObject): ()
	RunService.PreRender:Wait()
	if not frame.Visible or not row:IsDescendantOf(frame) then
		return
	end
	const scale = Instances.offsetScale(frame)
	const offset = (row.AbsolutePosition.Y - frame.AbsolutePosition.Y) / scale
	frame.CanvasPosition = Vector2.new(0, math.max(0, frame.CanvasPosition.Y + offset - 8))
end

function SettingsSearch.setup(menu: Frame, tabs: { Tab }, trove: Trove.Trove): ()
	const search = menu:FindFirstChild("SettingsSearch", true)
	const results = menu:FindFirstChild("SettingsSearchResults")
	const template = Instances.findTextButton(results, "Template")
	const empty = Instances.findLabel(results, "NoMatches")
	if
		search == nil
		or not search:IsA("TextBox")
		or results == nil
		or not results:IsA("ScrollingFrame")
		or template == nil
		or empty == nil
	then
		return
	end

	const entries: { { tab: Tab, label: TextLabel, row: GuiObject, button: TextButton? } } = {}
	for _, tab in tabs do
		for _, item in tab.frame:QueryDescendants("TextLabel#SettingsName") do
			const row = item.Parent
			if row ~= nil and row:IsA("GuiObject") then
				table.insert(entries, { tab = tab, label = item :: TextLabel, row = row })
			end
		end
	end

	const function refresh(): ()
		const query = string.lower(Formatting.trim(search.Text))
		results.Visible = query ~= ""
		if query == "" then
			return
		end

		local hasMatches = false
		for order, entry in entries do
			const tab = entry.tab
			const category = if tab.button:IsA("TextButton")
				then tab.button.Text
				else tab.frame.Name
			const title = `{entry.label.Text} · {category}`
			const matches = entry.label.Text ~= ""
				and string.find(string.lower(title), query, 1, true) ~= nil
				and isAvailable(entry.row, tab)
			if not matches then
				if const button = entry.button then
					button.Visible = false
				end
				continue
			end

			hasMatches = true
			const button = entry.button or trove:Clone(template)
			if entry.button == nil then
				button.LayoutOrder = order
				button.Parent = results
				button.Activated:Connect(function()
					search.Text = ""
					search:ReleaseFocus()
					MenuUI.openFrame(tab.frame, tab.button, true)
					scrollToAsync(tab.frame, entry.row)
				end)
				entry.button = button
			end
			button.Text = title
			button.Visible = true
		end
		empty.Visible = not hasMatches
		results.CanvasPosition = Vector2.zero
	end

	trove:Add(search:GetPropertyChangedSignal("Text"):Connect(refresh))
	trove:Add(UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh))
	refresh()
end

return SettingsSearch
