const Areas = require("@Shared/Teleport/Areas")
const Catalog = require("@Client/Towers/Completions/Catalog")
const Difficulty = require("@Shared/Towers/Difficulty")
const Instances = require("@Shared/Instances")
const MenuUI = require("@Client/UI/Components/MenuUI")
const Tags = require("@Shared/Tags")
const TowersConfig = require("@Config/Towers")
const Trove = require("@Packages/trove")

type Kind = "Tower" | "Rush"

export type Choice = {
	kind: Kind,
	name: string,
}

export type TowerPicker = {
	select: (choice: Choice) -> (),
	first: Choice?,
	destroy: () -> (),
}

const TowerPicker = {}

const function kindOf(acronym: string): Kind
	return if Difficulty.isRush(acronym) then "Rush" else "Tower"
end

function TowerPicker.new(
	list: ScrollingFrame,
	rushesTitle: string,
	onPick: (choice: Choice) -> (),
	includes: ((acronym: string) -> boolean)?
): TowerPicker
	const groupTemplate = Instances.expectLabel(list, "GroupTemplate")
	const towerTemplate = Instances.expectButton(list, "TowerTemplate")
	groupTemplate.Visible = false
	towerTemplate.Visible = false

	const trove = Trove.new()
	const buttons: { [string]: GuiButton? } = {}
	local order = 0
	local first: Choice? = nil
	local selected: GuiButton? = nil

	const function addGroup(title: string): ()
		order += 1
		const heading = trove:Clone(groupTemplate)
		heading.Name = "Group"
		heading.Text = title
		heading.LayoutOrder = order
		heading.Visible = true
		heading.Parent = list
	end

	const function highlight(choice: Choice): ()
		const button = buttons[`{choice.kind}/{choice.name}`]
		if selected ~= nil then
			Instances.setTag(selected, Tags.selected, false)
		end
		selected = button
		if button ~= nil then
			Instances.setTag(button, Tags.selected, true)
		end
	end

	const function addTower(acronym: string): ()
		order += 1
		const choice: Choice = { kind = kindOf(acronym), name = acronym }
		const button = trove:Clone(towerTemplate)
		button.Name = acronym
		button.LayoutOrder = order
		button.Visible = true
		const label = Instances.expectLabel(button, "TowerName")
		label.Text = acronym
		label.TextColor3, label.TextStrokeColor3 = Difficulty.getTowerColors(acronym)
		button.Parent = list
		buttons[`{choice.kind}/{acronym}`] = button
		if first == nil then
			first = choice
		end

		trove:Add(button.Activated:Connect(function()
			MenuUI.playClick()
			highlight(choice)
			onPick(choice)
		end))
		trove:Add(button.MouseEnter:Connect(MenuUI.playHover))
	end

	const function included(acronym: string): boolean
		return includes == nil or includes(acronym)
	end

	const listed: { [string]: boolean } = {}
	for _, area in Areas.list() do
		const acronyms: { string } = {}
		for _, entry in Catalog.buildAreaEntries(area.id, true) do
			listed[entry.acronym] = true
			if included(entry.acronym) then
				table.insert(acronyms, entry.acronym)
			end
		end
		if #acronyms == 0 then
			continue
		end
		addGroup(area.name)
		for _, acronym in acronyms do
			addTower(acronym)
		end
	end

	const loose: { string } = {}
	for rush in TowersConfig.rushes do
		if not listed[rush] and included(rush) then
			table.insert(loose, rush)
		end
	end
	if #loose > 0 then
		table.sort(loose)
		addGroup(rushesTitle)
		for _, rush in loose do
			addTower(rush)
		end
	end

	return {
		select = highlight,
		first = first,
		destroy = function()
			trove:Destroy()
		end,
	}
end

return TowerPicker
