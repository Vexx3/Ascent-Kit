const Selection = game:GetService("Selection")

const Components = require("@Plugin/Components")
const Element = require("@Plugin/Element")
const PlaceConfig = require("@Plugin/PlaceConfig")
const Problems = require("@Plugin/Problems")
const React = require("@DevPackages/react")
const StudioComponents = require("@DevPackages/studiocomponents")
const TowerConfig = require("@Plugin/TowerConfig")
const TowerModel = require("@Plugin/TowerModel")
const Validate = require("@Plugin/Validate")

const e = Element.create

type Row = {
	instance: Instance,
	name: string?,
	difficulty: TowerConfig.RatedName?,
	errors: number,
	warnings: number,
}

const NEW_BUTTON_WIDTH = 110

const function rowOf(towerInstance: Instance): Row
	const info = TowerModel.read(towerInstance)
	const entry = TowerConfig.entry(info.acronym)
	const rating = Validate.ratingOf(info) or (if entry ~= nil then entry.difficulty else nil)
	const errors, warnings = Problems.count(Validate.tower(info))
	return {
		instance = towerInstance,
		name = info.towerName or (if entry ~= nil then entry.name else nil),
		difficulty = if rating ~= nil then TowerConfig.difficultyOf(rating) else nil,
		errors = errors,
		warnings = warnings,
	}
end

const function matches(row: Row, search: string): boolean
	if search == "" then
		return true
	end
	const needle = string.lower(search)
	if string.find(string.lower(row.instance.Name), needle, 1, true) ~= nil then
		return true
	end
	const name = row.name
	return name ~= nil and string.find(string.lower(name), needle, 1, true) ~= nil
end

const function SearchBar(props: {
	Search: string,
	OnSearch: (string) -> (),
	OnNew: () -> (),
	LayoutOrder: number,
}): React.ReactNode
	return e("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 24),
		LayoutOrder = props.LayoutOrder,
	}, {
		Search = e(StudioComponents.TextInput, {
			Text = props.Search,
			PlaceholderText = "Search towers",
			Size = UDim2.new(1, -(NEW_BUTTON_WIDTH + Components.GAP), 1, 0),
			OnChanged = props.OnSearch,
		}),
		New = e(StudioComponents.MainButton, {
			Text = "New tower",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0, NEW_BUTTON_WIDTH, 1, 0),
			OnActivated = props.OnNew,
		}),
	})
end

const function readRows(): { Row }
	const rows: { Row } = {}
	for _, towerInstance in TowerModel.list() do
		table.insert(rows, rowOf(towerInstance))
	end
	table.sort(rows, function(a: Row, b: Row): boolean
		if a.errors ~= b.errors then
			return a.errors > b.errors
		end
		if a.warnings ~= b.warnings then
			return a.warnings > b.warnings
		end
		return a.instance.Name < b.instance.Name
	end)
	return rows
end

const function TowerList(props: {
	Revision: number,
	Search: string,
	OnSearch: (string) -> (),
	OnNew: () -> (),
	OnRefresh: () -> (),
	Notice: React.ReactNode?,
}): React.ReactNode
	const rows = React.useMemo(readRows, { props.Revision } :: { any })

	if #rows == 0 then
		return e(Components.Page, nil, {
			Notice = props.Notice,
			Empty = e(Components.Section, {
				Title = "No towers yet",
				LayoutOrder = 1,
			}, {
				Text = e(Components.Text, {
					Text = "Make your first tower. It's built where you're looking, with a spawn, a "
						.. "winpad and a checkpoints folder.",
					Tone = "dim",
					LayoutOrder = 1,
				}),
				Button = e(Components.Row, { LayoutOrder = 2 }, {
					New = e(Components.Action, {
						Text = "New tower",
						Main = true,
						OnActivated = props.OnNew,
					}),
				}),
			}),
		})
	end

	const listRows: { [string]: React.ReactNode } = {}
	local shown = 0
	local needWork = 0
	for _, row in rows do
		if row.errors + row.warnings > 0 then
			needWork += 1
		end
		if not matches(row, props.Search) then
			continue
		end
		shown += 1
		const difficulty = row.difficulty
		const target = row.instance
		-- Keyed by position: two towers may share a name, and React needs unique keys.
		listRows[`row_{shown}`] = e(Components.ListRow, {
			Status = Components.worst(row.errors, row.warnings),
			Name = target.Name,
			Tag = if difficulty ~= nil then difficulty.name else "No difficulty",
			TagColor = if difficulty ~= nil then difficulty.color else nil,
			Note = Components.counts(row.errors, row.warnings) or "ready",
			LayoutOrder = shown,
			OnActivated = function()
				Selection:Set({ target })
			end,
		})
	end
	if shown == 0 then
		listRows.None = e(Components.Text, {
			Text = `No tower matches "{props.Search}".`,
			Tone = "dim",
			LayoutOrder = 1,
		})
	end

	const here = PlaceConfig.currentArea()
	return e(Components.Page, nil, {
		Notice = props.Notice,
		Head = e(Components.Column, { LayoutOrder = 1 }, {
			Title = e(Components.Text, {
				Text = `{Components.plural(#rows, "tower")} · {if needWork == 0
					then "all ready"
					else `{needWork} need work`}`,
				Bold = true,
				TextSize = 18,
				LayoutOrder = 1,
			}),
			Place = e(Components.Text, {
				Text = if here ~= nil
					then `This place is {here.name}. Click a tower to open it.`
					else "Click a tower to open it.",
				Tone = "dim",
				LayoutOrder = 2,
			}),
			Bar = e(SearchBar, {
				Search = props.Search,
				OnSearch = props.OnSearch,
				OnNew = props.OnNew,
				LayoutOrder = 3,
			}),
		}),
		List = e(Components.Column, { Gap = 2, LayoutOrder = 2 }, listRows),
		Refresh = e(Components.Row, { LayoutOrder = 3 }, {
			Button = e(Components.Link, { Text = "Refresh", OnActivated = props.OnRefresh }),
		}),
	})
end

return TowerList
