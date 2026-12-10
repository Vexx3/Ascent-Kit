const Selection = game:GetService("Selection")

const Components = require("@Plugin/Components")
const Element = require("@Plugin/Element")
const History = require("@Plugin/History")
const PlaceConfig = require("@Plugin/PlaceConfig")
const PluginSettings = require("@Plugin/PluginSettings")
const Problems = require("@Plugin/Problems")
const React = require("@DevPackages/react")
const SignModel = require("@Plugin/SignModel")
const StudioComponents = require("@DevPackages/studiocomponents")
const TestTower = require("@Plugin/TestTower")
const TowerActions = require("@Plugin/TowerActions")
const TowerConfig = require("@Plugin/TowerConfig")
const TowerModel = require("@Plugin/TowerModel")
const Validate = require("@Plugin/Validate")
const Viewport = require("@Plugin/Viewport")

const e = Element.create

type Report = (ok: boolean, text: string) -> ()

type FoldProps = {
	Info: TowerModel.TowerInfo,
	Open: boolean,
	OnToggle: () -> (),
	OnRefresh: () -> (),
	OnReport: Report,
	LayoutOrder: number,
}

const ID_RULES = { whole = true, min = 1, optional = true }

const RENAME_WIDTH = 90

const ENDING_ATTRIBUTES = {
	"EndingID",
	"EndingName",
	"Difficulty",
	"BadgeID",
	"PreventTowerBadge",
	"WinroomMarker",
	"Winroom",
}

const function setOn(instance: Instance, name: string, value: string | number | boolean | nil): ()
	History.record(`Set {name}`, function()
		TowerModel.setValue(instance, name, value)
	end)
end

const function areaName(areaId: string?): string?
	if areaId == nil then
		return nil
	end
	for _, area in PlaceConfig.areas() do
		if area.id == areaId then
			return area.name
		end
	end
	return areaId
end

const function addEnding(info: TowerModel.TowerInfo): ()
	const existing = info.winpads[1]
	local made: BasePart
	if existing ~= nil then
		made = existing.part:Clone()
		made.Position = existing.part.Position + Vector3.new(existing.part.Size.X + 4, 0, 0)
		for _, attribute in ENDING_ATTRIBUTES do
			made:SetAttribute(attribute, nil)
		end
		made.Parent = existing.part.Parent
	else
		made = TowerModel.makeWinpad(TowerActions.cameraFocus(), info.instance)
	end

	const taken: { [string]: boolean } = {}
	for _, winpad in info.winpads do
		taken[winpad.endingId] = true
	end
	local suffix = 2
	while taken[`{info.acronym}{suffix}`] do
		suffix += 1
	end
	made:SetAttribute("EndingID", `{info.acronym}{suffix}`)
	Viewport.show({ made })
end

const function Header(props: {
	Info: TowerModel.TowerInfo,
	OnReport: Report,
	OnRefresh: () -> (),
	LayoutOrder: number,
}): React.ReactNode
	const info = props.Info
	const entry = TowerConfig.entry(info.acronym)
	const name = info.towerName or (if entry ~= nil then entry.name else nil)
	const rating = Validate.ratingOf(info) or (if entry ~= nil then entry.difficulty else nil)
	const difficulty = if rating ~= nil then TowerConfig.difficultyOf(rating) else nil
	const area = areaName(info.area or (if entry ~= nil then entry.area else nil))

	const facts: { string } = {}
	if rating ~= nil then
		table.insert(
			facts,
			if difficulty ~= nil then `{difficulty.name} {rating}` else tostring(rating)
		)
	else
		table.insert(facts, "No difficulty")
	end
	table.insert(facts, area or "No Area")

	return e(Components.Column, { LayoutOrder = props.LayoutOrder }, {
		Links = e(Components.Row, { Gap = 14, LayoutOrder = 1 }, {
			Back = e(Components.Link, {
				Text = "← All towers",
				LayoutOrder = 1,
				OnActivated = function()
					Selection:Set({})
				end,
			}),
			Refresh = e(Components.Link, {
				Text = "Refresh",
				LayoutOrder = 2,
				OnActivated = props.OnRefresh,
			}),
		}),
		Title = e(Components.Text, {
			Text = if name ~= nil and name ~= info.acronym
				then `{info.acronym} · {name}`
				else info.acronym,
			Bold = true,
			TextSize = 20,
			LayoutOrder = 2,
		}),
		Facts = e(Components.Row, { LayoutOrder = 3 }, {
			Swatch = e(Components.Swatch, {
				Color = if difficulty ~= nil then difficulty.color else nil,
				LayoutOrder = 1,
			}),
			Text = e("Frame", {
				BackgroundTransparency = 1,
				Size = UDim2.new(1, -20, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				LayoutOrder = 2,
			}, {
				Label = e(Components.Text, { Text = table.concat(facts, " · "), Tone = "dim" }),
			}),
		}),
		Buttons = e(Components.Row, { LayoutOrder = 4 }, {
			Test = e(Components.Action, {
				Text = "Test tower",
				Main = true,
				LayoutOrder = 1,
				OnActivated = function()
					const why = TestTower.start()
					if why ~= nil then
						props.OnReport(false, why)
					end
				end,
			}),
			Select = e(Components.Action, {
				Text = "Select in Explorer",
				LayoutOrder = 2,
				OnActivated = function()
					Selection:Set({ info.instance })
				end,
			}),
		}),
	})
end

const function ToDo(props: {
	Info: TowerModel.TowerInfo,
	Handlers: Problems.Handlers,
	LayoutOrder: number,
}): React.ReactNode
	const problems = Validate.tower(props.Info)
	const errors, warnings = Problems.count(problems)
	return e(Components.Section, {
		Title = if #problems > 0 then "To do" else "Ready",
		Status = Components.worst(errors, warnings),
		Badge = Components.counts(errors, warnings),
		LayoutOrder = props.LayoutOrder,
	}, {
		List = e(Problems.List, {
			Problems = problems,
			Handlers = props.Handlers,
			Clean = "Nothing left to do. Press Test tower to play it.",
			LayoutOrder = 1,
		}),
	})
end

const function RenameRow(props: {
	Info: TowerModel.TowerInfo,
	OnReport: Report,
	OnRefresh: () -> (),
	LayoutOrder: number,
}): React.ReactNode
	const info = props.Info
	const typed, setTyped = React.useState(info.acronym)
	const busy, setBusy = React.useState(false)

	React.useEffect(function()
		setTyped(info.acronym)
	end, { info.acronym })

	return e(Components.Column, { Gap = 2, LayoutOrder = props.LayoutOrder }, {
		Field = e(Components.Field, { Label = "Acronym", LayoutOrder = 1 }, {
			Input = e(StudioComponents.TextInput, {
				Text = typed,
				Size = UDim2.new(1, -(RENAME_WIDTH + Components.GAP), 1, 0),
				OnChanged = setTyped,
			}),
			Rename = e(StudioComponents.Button, {
				Text = if busy then "Renaming..." else "Rename",
				Disabled = busy or TowerActions.trimmed(typed) == info.acronym,
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.fromScale(1, 0),
				Size = UDim2.new(0, RENAME_WIDTH, 1, 0),
				OnActivated = function()
					setBusy(true)
					task.spawn(function()
						const ok, said = TowerActions.renameAsync(info.instance, typed)
						setBusy(false)
						props.OnReport(ok, said)
						props.OnRefresh()
					end)
				end,
			}),
		}),
		Warning = e(Components.Text, {
			Text = "Wins are saved under the acronym. Rename a tower before anyone plays it, "
				.. "not after.",
			Tone = "dim",
			LayoutOrder = 2,
		}),
	})
end

const function DetailsFold(props: FoldProps): React.ReactNode
	const info = props.Info
	const refresh = props.OnRefresh
	const entry = TowerConfig.entry(info.acronym)
	const areaIds, areaNames = PlaceConfig.areaChoices()

	const function set(name: string, value: string | number | boolean | nil): ()
		setOn(info.instance, name, value)
		refresh()
	end

	const rating = Validate.ratingOf(info) or (if entry ~= nil then entry.difficulty else nil)
	const difficulty = if rating ~= nil then TowerConfig.difficultyOf(rating) else nil
	local summary = info.towerName or (if entry ~= nil then entry.name else info.acronym)
	if difficulty ~= nil then
		summary ..= ` · {difficulty.name}`
	end

	const children: { [string]: React.ReactNode } = {
		Listed = e(Components.Text, {
			Text = if entry ~= nil
				then `Config > Towers lists it as {entry.name}, difficulty {entry.difficulty}, in `
					.. `{areaName(entry.area) or entry.area}. Leave a box empty to use that.`
				else "It isn't in Config > Towers yet, so these are its only details.",
			Tone = "dim",
			LayoutOrder = 1,
		}),
		Name = e(Components.TextField, {
			Label = "Name",
			Text = info.towerName or "",
			Placeholder = if entry ~= nil then entry.name else "Tower of Hell",
			LayoutOrder = 2,
			OnCommit = function(text)
				const trimmed = TowerActions.trimmed(text)
				set("TowerName", if trimmed ~= "" then trimmed else nil)
			end,
		}),
		Difficulty = e(Components.NumberField, {
			Label = "Difficulty",
			Value = info.difficulty,
			Rules = { min = TowerConfig.firstRating(), optional = true },
			Placeholder = if entry ~= nil then tostring(entry.difficulty) else "5.33",
			LayoutOrder = 3,
			OnCommit = function(value)
				set("Difficulty", value)
			end,
		}),
		Area = e(Components.Picker, {
			Label = "Area",
			Items = areaIds,
			Labels = areaNames,
			Selected = info.area,
			Placeholder = if entry ~= nil then areaName(entry.area) else "Not set",
			LayoutOrder = 4,
			OnSelect = function(picked)
				set("Area", picked)
			end,
		}),
		Type = e(Components.Picker, {
			Label = "Type",
			Items = TowerConfig.typeNames(),
			Selected = info.towerType,
			Placeholder = "Normal",
			LayoutOrder = 5,
			OnSelect = function(picked)
				set("TowerType", picked)
			end,
		}),
		Badge = e(Components.NumberField, {
			Label = "Badge ID",
			Value = info.badgeId,
			Rules = ID_RULES,
			Placeholder = "None",
			LayoutOrder = 6,
			OnCommit = function(value)
				set("BadgeID", value)
			end,
		}),
		Rename = e(RenameRow, {
			Info = info,
			OnReport = props.OnReport,
			OnRefresh = refresh,
			LayoutOrder = 7,
		}),
	}
	if info.clientObjects == nil then
		children.ClientObjects = e(Components.Row, { LayoutOrder = 8 }, {
			Text = e(Components.Text, {
				Text = "No ClientSidedObjects folder.",
				Tone = "dim",
				Size = UDim2.fromOffset(180, 0),
				LayoutOrder = 1,
			}),
			Add = e(Components.Action, {
				Text = "Add it",
				LayoutOrder = 2,
				OnActivated = function()
					History.record("Add ClientSidedObjects", function()
						const folder = Instance.new("Folder")
						folder.Name = TowerModel.CLIENT_OBJECTS_NAME
						folder.Parent = info.instance
					end)
					refresh()
				end,
			}),
		})
	end

	return e(Components.Fold, {
		Title = "Details",
		Summary = summary,
		Open = props.Open,
		OnToggle = props.OnToggle,
		LayoutOrder = props.LayoutOrder,
	}, children)
end

const function SizeField(props: {
	Value: Vector3,
	OnChanged: (Vector3) -> (),
	LayoutOrder: number,
}): React.ReactNode
	const size = props.Value

	const function axis(value: number, order: number, rebuild: (number) -> Vector3): React.ReactNode
		return e("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1 / 3, -4, 1, 0),
			LayoutOrder = order,
		}, {
			Input = e(Components.NumberBox, {
				Value = value,
				Rules = { min = 0.05, max = 2048 },
				OnCommit = function(picked)
					if picked ~= nil then
						props.OnChanged(rebuild(picked))
					end
				end,
			}),
		})
	end

	return e(Components.Field, { Label = "New ones' size", LayoutOrder = props.LayoutOrder }, {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 6),
		}),
		X = axis(size.X, 1, function(picked)
			return Vector3.new(picked, size.Y, size.Z)
		end),
		Y = axis(size.Y, 2, function(picked)
			return Vector3.new(size.X, picked, size.Z)
		end),
		Z = axis(size.Z, 3, function(picked)
			return Vector3.new(size.X, size.Y, picked)
		end),
	})
end

const function CheckpointsFold(props: FoldProps): React.ReactNode
	const info = props.Info
	const refresh = props.OnRefresh
	const count = #info.checkpointNumbers
	const editable = info.editableCheckpoints
	const shown = info.checkpointsShown

	const buttons: { [string]: React.ReactNode } = {
		Add = e(Components.Action, {
			Text = "Add one where I'm looking",
			Main = true,
			LayoutOrder = 1,
			OnActivated = function()
				TowerActions.addCheckpoint(info)
				refresh()
			end,
		}),
		Renumber = e(Components.Action, {
			Text = "Renumber by height",
			Disabled = count == 0,
			LayoutOrder = 2,
			OnActivated = function()
				History.record("Renumber checkpoints", function()
					Validate.renumberCheckpoints(info)
				end)
				refresh()
			end,
		}),
		Toggle = if shown or info.checkpointFolder ~= nil
			then e(Components.Action, {
				Text = if shown then "Put back" else "Show in tower",
				Main = shown,
				LayoutOrder = 4,
				OnActivated = function()
					props.OnReport(true, TowerActions.toggleCheckpoints(info))
					refresh()
				end,
			})
			else nil,
	}
	if editable ~= nil and count > 0 then
		const folder: Folder = editable
		buttons.Select = e(Components.Action, {
			Text = "Select them",
			LayoutOrder = 3,
			OnActivated = function()
				Selection:Set(folder:GetChildren())
			end,
		})
	end

	return e(Components.Fold, {
		Title = "Checkpoints",
		Summary = if shown
			then `{Components.plural(count, "checkpoint")}, out for editing`
			elseif count == 0 then "None"
			else Components.plural(count, "checkpoint"),
		Status = if shown or count == 0 then "warn" else nil,
		Open = props.Open,
		OnToggle = props.OnToggle,
		LayoutOrder = props.LayoutOrder,
	}, {
		Text = e(Components.Text, {
			Text = "Players have to touch these in order. New ones appear where your camera is "
				.. "looking. Show them in the tower to move them, then put them back.",
			Tone = "dim",
			LayoutOrder = 1,
		}),
		Buttons = e(Components.Row, { LayoutOrder = 2 }, buttons),
		Size = e(SizeField, {
			Value = PluginSettings.checkpointSize(),
			LayoutOrder = 3,
			OnChanged = function(size)
				PluginSettings.setCheckpointSize(size)
				refresh()
			end,
		}),
	})
end

const function EndingCard(props: {
	Winpad: TowerModel.WinpadInfo,
	Index: number,
	Total: number,
	Acronym: string,
	Difficulties: { string },
	OnRefresh: () -> (),
	LayoutOrder: number,
}): React.ReactNode
	const winpad = props.Winpad
	const refresh = props.OnRefresh

	const function set(name: string, value: string | number | boolean | nil): ()
		setOn(winpad.part, name, value)
		refresh()
	end

	return e(Components.Section, {
		Title = if props.Total == 1 then "WinPad" else `Ending {props.Index} of {props.Total}`,
		Badge = if props.Total == 1 then nil else winpad.endingId,
		LayoutOrder = props.LayoutOrder,
	}, {
		EndingId = e(Components.TextField, {
			Label = "Ending ID",
			Text = winpad.endingId,
			Placeholder = props.Acronym,
			LayoutOrder = 1,
			OnCommit = function(text)
				const trimmed = TowerActions.trimmed(text)
				set("EndingID", if trimmed ~= "" then trimmed else nil)
			end,
		}),
		EndingName = e(Components.TextField, {
			Label = "Ending name",
			Text = winpad.endingName or "",
			Placeholder = "The tower's name",
			LayoutOrder = 2,
			OnCommit = function(text)
				const trimmed = TowerActions.trimmed(text)
				set("EndingName", if trimmed ~= "" then trimmed else nil)
			end,
		}),
		Difficulty = e(Components.Picker, {
			Label = "Difficulty",
			Items = props.Difficulties,
			Selected = winpad.difficulty,
			Placeholder = "The tower's own",
			LayoutOrder = 3,
			OnSelect = function(picked)
				set("Difficulty", picked)
			end,
		}),
		Badge = e(Components.NumberField, {
			Label = "Badge ID",
			Value = winpad.badgeId,
			Rules = ID_RULES,
			Placeholder = "None",
			LayoutOrder = 4,
			OnCommit = function(value)
				set("BadgeID", value)
			end,
		}),
		Winroom = e(Components.TextField, {
			Label = "Winroom marker",
			Text = winpad.winroomMarker or "",
			Placeholder = "WinroomSpawn",
			LayoutOrder = 5,
			OnCommit = function(text)
				const trimmed = TowerActions.trimmed(text)
				set("WinroomMarker", if trimmed ~= "" then trimmed else nil)
			end,
		}),
		PreventBadge = e(StudioComponents.Checkbox, {
			Label = "Don't give the tower's badge",
			Value = winpad.preventTowerBadge == true,
			LayoutOrder = 6,
			OnChanged = function()
				set("PreventTowerBadge", if winpad.preventTowerBadge == true then nil else true)
			end,
		}),
		Buttons = e(Components.Row, { LayoutOrder = 7 }, {
			Select = e(Components.Action, {
				Text = "Show me",
				LayoutOrder = 1,
				OnActivated = function()
					Viewport.show({ winpad.part })
				end,
			}),
			Remove = if props.Total > 1
				then e(Components.Action, {
					Text = "Delete this ending",
					LayoutOrder = 2,
					OnActivated = function()
						History.record("Delete ending", function()
							winpad.part:Destroy()
						end)
						refresh()
					end,
				})
				else nil,
		}),
	})
end

const function EndingsFold(props: FoldProps): React.ReactNode
	const info = props.Info
	const refresh = props.OnRefresh
	const count = #info.winpads

	const difficulties: { string } = {}
	for _, named in TowerConfig.difficultyNames() do
		table.insert(difficulties, named.name)
	end

	const children: { [string]: React.ReactNode } = {
		Text = e(Components.Text, {
			Text = if count == 0
				then "This tower has no winpad, so it can't be finished."
				else "Each winpad is a way to finish the tower. Add another for a secret ending, "
					.. "with its own name, badge and winroom.",
			Tone = "dim",
			LayoutOrder = 1,
		}),
		Add = e(Components.Row, { LayoutOrder = 100 }, {
			Button = e(Components.Action, {
				Text = if count == 0 then "Add a winpad" else "Add another ending",
				Main = count == 0,
				OnActivated = function()
					History.record("Add ending", function()
						addEnding(info)
					end)
					refresh()
				end,
			}),
		}),
	}
	for index, winpad in info.winpads do
		children[`ending_{index}`] = e(EndingCard, {
			Winpad = winpad,
			Index = index,
			Total = count,
			Acronym = info.acronym,
			Difficulties = difficulties,
			OnRefresh = refresh,
			LayoutOrder = 1 + index,
		})
	end

	return e(Components.Fold, {
		Title = "Endings",
		Summary = if count == 0
			then "No winpad"
			elseif count == 1 then "1 winpad"
			else `{count} endings`,
		Status = if count == 0 then "bad" else nil,
		Open = props.Open,
		OnToggle = props.OnToggle,
		LayoutOrder = props.LayoutOrder,
	}, children)
end

const function PortalsFold(props: FoldProps): React.ReactNode
	const info = props.Info
	const refresh = props.OnRefresh
	const portals = TowerActions.portalsTo(info.acronym)

	const children: { [string]: React.ReactNode } = {
		Text = e(Components.Text, {
			Text = if #portals == 0
				then "No portal leads here yet, so players can't get in."
				else "Touching one of these takes players into the tower.",
			Tone = "dim",
			LayoutOrder = 1,
		}),
		Add = e(Components.Row, { LayoutOrder = 100 }, {
			Button = e(Components.Action, {
				Text = "Add one where I'm looking",
				Main = #portals == 0,
				OnActivated = function()
					TowerActions.addPortal(info)
					refresh()
				end,
			}),
		}),
	}
	for index, portal in portals do
		children[`portal_{index}`] = e(Components.Row, { LayoutOrder = 1 + index }, {
			Name = e(Components.Text, {
				Text = portal.Name,
				Size = UDim2.new(1, -90, 0, 0),
				LayoutOrder = 1,
			}),
			Show = e(Components.Action, {
				Text = "Show me",
				LayoutOrder = 2,
				OnActivated = function()
					Viewport.show({ portal })
				end,
			}),
		})
	end

	return e(Components.Fold, {
		Title = "Portals",
		Summary = if #portals == 0 then "None" else Components.plural(#portals, "portal"),
		Status = if #portals == 0 then "warn" else nil,
		Open = props.Open,
		OnToggle = props.OnToggle,
		LayoutOrder = props.LayoutOrder,
	}, children)
end

const function SignRow(props: {
	Sign: SignModel.Sign,
	OnRefresh: () -> (),
	LayoutOrder: number,
}): React.ReactNode
	const pointer = props.Sign.instance
	const target = props.Sign.target
	const changes = if target ~= nil then SignModel.changes(pointer, target) else nil

	const buttons: { [string]: React.ReactNode } = {
		Remove = e(Components.Action, {
			Text = "Remove",
			LayoutOrder = 3,
			OnActivated = function()
				History.record("Remove sign", function()
					pointer:Destroy()
				end)
				props.OnRefresh()
			end,
		}),
	}
	if target ~= nil then
		const shown: Instance = target
		buttons.Show = e(Components.Action, {
			Text = "Show me",
			LayoutOrder = 1,
			OnActivated = function()
				Viewport.show({ shown })
			end,
		})
	end

	return e(Components.Column, { Gap = 4, LayoutOrder = props.LayoutOrder }, {
		Status = e(Components.StatusRow, {
			Status = if target == nil then "bad" elseif changes == nil then "warn" else "ok",
			Text = if target ~= nil then target.Name else `{pointer.Name} points at nothing`,
			Detail = if target == nil
				then nil
				elseif changes == nil then `A {target.ClassName}, which has no colour to change.`
				else `A {target.ClassName}. Its {changes} changes.`,
			LayoutOrder = 1,
		}),
		Buttons = e(Components.Row, { LayoutOrder = 2 }, buttons),
	})
end

const function SignsFold(props: FoldProps): React.ReactNode
	const info = props.Info
	const signs = SignModel.read(info.instance)

	const children: { [string]: React.ReactNode } = {
		Text = e(Components.Text, {
			Text = "These change colour once a player beats the tower. Select anything with a "
				.. "colour, such as parts, a model, a Highlight, a light or a text label, then "
				.. "press Add selected.",
			Tone = "dim",
			LayoutOrder = 1,
		}),
		Add = e(Components.Row, { LayoutOrder = 100 }, {
			Button = e(Components.Action, {
				Text = "Add selected",
				Main = #signs == 0,
				OnActivated = function()
					const selected = Selection:Get()
					if #selected == 0 then
						props.OnReport(false, "Select what should change colour first.")
						return
					end
					local added = 0
					History.record("Add signs", function()
						added = SignModel.add(info.instance, selected)
					end)
					props.OnReport(
						added > 0,
						if added > 0
							then `Added {Components.plural(added, "sign")}.`
							else "Those are already signs, or are the tower itself."
					)
					props.OnRefresh()
				end,
			}),
		}),
		Tip = e(Components.Text, {
			Text = "To change a different colour, such as a Highlight's OutlineColor, give the "
				.. "sign a SignProperty attribute. BeatenColor and AllJumpsColor attributes give "
				.. "it its own colours.",
			Tone = "dim",
			LayoutOrder = 101,
		}),
	}
	for index, sign in signs do
		children[`sign_{index}`] = e(SignRow, {
			Sign = sign,
			OnRefresh = props.OnRefresh,
			LayoutOrder = 1 + index,
		})
	end

	return e(Components.Fold, {
		Title = "Signs",
		Summary = if #signs == 0 then "None" else Components.plural(#signs, "sign"),
		Open = props.Open,
		OnToggle = props.OnToggle,
		LayoutOrder = props.LayoutOrder,
	}, children)
end

const function RulesFold(props: FoldProps): React.ReactNode
	const info = props.Info
	const refresh = props.OnRefresh

	const function set(name: string, value: string | number | boolean | nil): ()
		setOn(info.instance, name, value)
		refresh()
	end

	const minimum = info.minimumTime
	const parts: { string } = {
		if minimum ~= nil and minimum > 0 then `Min time {minimum}s` else "No min time",
	}
	if info.noBoostsTag then
		table.insert(parts, "boosts banned")
	end

	return e(Components.Fold, {
		Title = "Rules",
		Summary = table.concat(parts, " · "),
		Open = props.Open,
		OnToggle = props.OnToggle,
		LayoutOrder = props.LayoutOrder,
	}, {
		MinimumTime = e(Components.NumberField, {
			Label = "Minimum time (s)",
			Value = minimum,
			Rules = { min = 0, optional = true },
			Placeholder = "0 means any time counts",
			LayoutOrder = 1,
			OnCommit = function(value)
				set("MinimumTime", value)
			end,
		}),
		AllJumpsBadge = e(Components.NumberField, {
			Label = "All Jumps badge ID",
			Value = info.ajBadgeId,
			Rules = ID_RULES,
			Placeholder = "None",
			LayoutOrder = 2,
			OnCommit = function(value)
				set("AJBadgeID", value)
			end,
		}),
		Multiplier = e(Components.NumberField, {
			Label = "Ticket multiplier",
			Value = info.ticketMultiplier,
			Rules = { min = 0, optional = true },
			Placeholder = "1",
			LayoutOrder = 3,
			OnCommit = function(value)
				set("TicketMultiplier", value)
			end,
		}),
		Rebeats = e(StudioComponents.Checkbox, {
			Label = "Pay tickets every time it's beaten",
			Value = info.allowRebeats == true,
			LayoutOrder = 4,
			OnChanged = function()
				set("AllowRebeats", if info.allowRebeats == true then nil else true)
			end,
		}),
		NoBoosts = e(StudioComponents.Checkbox, {
			Label = "Ban boost items",
			Value = info.noBoostsTag,
			LayoutOrder = 5,
			OnChanged = function()
				const enabled = not info.noBoostsTag
				History.record("Set NoBoosts", function()
					TowerModel.setNoBoosts(info.instance, enabled)
				end)
				refresh()
			end,
		}),
	})
end

const FOLDS: { { name: string, component: (FoldProps) -> React.ReactNode } } = {
	{ name = "details", component = DetailsFold },
	{ name = "checkpoints", component = CheckpointsFold },
	{ name = "endings", component = EndingsFold },
	{ name = "portals", component = PortalsFold },
	{ name = "signs", component = SignsFold },
	{ name = "rules", component = RulesFold },
}

const function TowerEditor(props: {
	Tower: Instance,
	Open: { [string]: boolean },
	OnToggle: (string) -> (),
	OnOpenSection: (string) -> (),
	OnRefresh: () -> (),
	OnReport: Report,
	Notice: React.ReactNode?,
}): React.ReactNode
	const info = TowerModel.read(props.Tower)
	const refresh = props.OnRefresh

	const children: { [string]: React.ReactNode } = {
		Notice = props.Notice,
		Header = e(Header, {
			Info = info,
			OnReport = props.OnReport,
			OnRefresh = refresh,
			LayoutOrder = 1,
		}),
		ToDo = e(ToDo, {
			Info = info,
			Handlers = {
				OnFixed = refresh,
				OnReport = props.OnReport,
				OnOpenSection = props.OnOpenSection,
			},
			LayoutOrder = 2,
		}),
	}
	for index, fold in FOLDS do
		const name = fold.name
		children[name] = e(fold.component, {
			Info = info,
			Open = props.Open[name] == true,
			OnToggle = function()
				props.OnToggle(name)
			end,
			OnRefresh = refresh,
			OnReport = props.OnReport,
			LayoutOrder = 10 + index,
		})
	end

	return e(Components.Page, nil, children)
end

return TowerEditor
