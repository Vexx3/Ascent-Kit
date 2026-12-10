const Element = require("@Plugin/Element")
const NumberInput = require("@Plugin/NumberInput")
const React = require("@DevPackages/react")
const StudioComponents = require("@DevPackages/studiocomponents")

const e = Element.create

const GAP = 6
const PAD = 10
const CORNER = 6
const ROW_HEIGHT = 24

const CAPTION = 132

const FOLD_HEIGHT = 30
const FOLD_TITLE = 110
const LIST_ROW_HEIGHT = 26
const LIST_NAME = 80
const LIST_TAG = 130

const DOT = 8
const GUTTER = DOT + GAP + 2

-- The arrow StudioComponents' own dropdown draws, so a fold looks like Studio's.
const ARROW_IMAGE = "rbxassetid://7260137654"

const OK_GREEN = Color3.fromRGB(67, 181, 98)

const Components = {}

Components.GAP = GAP

const function statusColor(theme: StudioTheme, status: string): Color3
	if status == "ok" then
		return OK_GREEN
	elseif status == "warn" then
		return theme:GetColor(Enum.StudioStyleGuideColor.WarningText)
	end
	return theme:GetColor(Enum.StudioStyleGuideColor.ErrorText)
end

function Components.Text(props: {
	Text: string,
	Tone: string?,
	Bold: boolean?,
	TextSize: number?,
	LayoutOrder: number?,
	Size: UDim2?,
}): React.ReactNode
	const theme = StudioComponents.useTheme()
	const tone = props.Tone or "normal"
	const style = if tone == "dim"
		then Enum.StudioStyleGuideColor.DimmedText
		elseif tone == "ok" then Enum.StudioStyleGuideColor.DialogMainButton
		elseif tone == "warn" then Enum.StudioStyleGuideColor.WarningText
		elseif tone == "bad" then Enum.StudioStyleGuideColor.ErrorText
		else Enum.StudioStyleGuideColor.MainText

	return e("TextLabel", {
		BackgroundTransparency = 1,
		Size = props.Size or UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = props.LayoutOrder,
		Text = props.Text,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Font = if props.Bold
			then Enum.Font.SourceSansBold
			else StudioComponents.Constants.DefaultFont,
		TextSize = props.TextSize or StudioComponents.Constants.DefaultTextSize,
		TextColor3 = theme:GetColor(style),
	})
end

function Components.Column(props: {
	Gap: number?,
	LayoutOrder: number?,
	children: React.ReactNode,
}): React.ReactNode
	return e("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = props.LayoutOrder,
	}, {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, props.Gap or GAP),
		}),
		Content = e(React.Fragment, nil, props.children),
	})
end

function Components.Row(props: {
	Gap: number?,
	LayoutOrder: number?,
	children: React.ReactNode,
}): React.ReactNode
	return e("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = props.LayoutOrder,
	}, {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, props.Gap or GAP),
			Wraps = true,
		}),
		Content = e(React.Fragment, nil, props.children),
	})
end

function Components.Page(props: { children: React.ReactNode }): React.ReactNode
	return e(StudioComponents.ScrollFrame, {
		Size = UDim2.fromScale(1, 1),
		PaddingTop = UDim.new(0, PAD),
		PaddingBottom = UDim.new(0, PAD),
		PaddingLeft = UDim.new(0, PAD),
		PaddingRight = UDim.new(0, PAD),
		Layout = {
			ClassName = "UIListLayout",
			Padding = UDim.new(0, GAP + 4),
			SortOrder = Enum.SortOrder.LayoutOrder,
		},
	}, props.children)
end

function Components.Section(props: {
	Title: string,
	Hint: string?,
	Status: string?,
	Badge: string?,
	LayoutOrder: number?,
	children: React.ReactNode,
}): React.ReactNode
	const theme = StudioComponents.useTheme()
	const status = props.Status
	const badge = props.Badge

	const titleRow: { [string]: React.ReactNode } = {
		Title = e("TextLabel", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, if badge ~= nil then -140 else 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Text = props.Title,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			Font = Enum.Font.SourceSansBold,
			TextSize = 15,
			TextColor3 = theme:GetColor(Enum.StudioStyleGuideColor.MainText),
		}),
	}
	if badge ~= nil then
		const tint = if status ~= nil
			then statusColor(theme, status)
			else theme:GetColor(Enum.StudioStyleGuideColor.DimmedText)
		titleRow.Badge = e("TextLabel", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromOffset(0, 18),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = tint,
			BackgroundTransparency = 0.82,
			Text = badge,
			Font = Enum.Font.SourceSansSemibold,
			TextSize = 13,
			TextColor3 = tint,
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(1, 0) }),
			Padding = e("UIPadding", {
				PaddingLeft = UDim.new(0, 8),
				PaddingRight = UDim.new(0, 8),
			}),
		})
	end

	const children: { [string]: React.ReactNode } = {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, CORNER) }),
		Stroke = e("UIStroke", {
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = if status ~= nil
				then statusColor(theme, status)
				else theme:GetColor(Enum.StudioStyleGuideColor.Border),
			Transparency = if status ~= nil then 0.35 else 0,
			Thickness = 1,
		}),
		Padding = e("UIPadding", {
			PaddingTop = UDim.new(0, PAD),
			PaddingBottom = UDim.new(0, PAD),
			PaddingLeft = UDim.new(0, PAD + 2),
			PaddingRight = UDim.new(0, PAD + 2),
		}),
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, GAP),
		}),
		Head = e("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = 1,
		}, titleRow),
		Body = e(Components.Column, { LayoutOrder = 3 }, props.children),
	}
	if props.Hint ~= nil then
		children.Hint = e(Components.Text, { Text = props.Hint, Tone = "dim", LayoutOrder = 2 })
	end

	return e("Frame", {
		BackgroundColor3 = theme:GetColor(Enum.StudioStyleGuideColor.Titlebar),
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = props.LayoutOrder,
	}, children)
end

function Components.Field(props: {
	Label: string,
	Height: number?,
	LayoutOrder: number?,
	children: React.ReactNode,
}): React.ReactNode
	const theme = StudioComponents.useTheme()
	const height = props.Height or ROW_HEIGHT

	return e("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, height),
		LayoutOrder = props.LayoutOrder,
	}, {
		Caption = e("TextLabel", {
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(CAPTION, height),
			Text = props.Label,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Center,
			Font = StudioComponents.Constants.DefaultFont,
			TextSize = StudioComponents.Constants.DefaultTextSize,
			TextColor3 = theme:GetColor(Enum.StudioStyleGuideColor.DimmedText),
		}),
		Control = e("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(CAPTION + GAP, 0),
			Size = UDim2.new(1, -(CAPTION + GAP), 1, 0),
		}, props.children),
	})
end

function Components.Action(props: {
	Text: string,
	OnActivated: () -> (),
	Main: boolean?,
	Disabled: boolean?,
	LayoutOrder: number?,
}): React.ReactNode
	const component = if props.Main then StudioComponents.MainButton else StudioComponents.Button
	return e(component, {
		Text = props.Text,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, ROW_HEIGHT),
		Disabled = props.Disabled,
		LayoutOrder = props.LayoutOrder,
		OnActivated = props.OnActivated,
	})
end

const function Input(props: {
	Text: string,
	Placeholder: string?,
	OnCommit: (string) -> (),
}): React.ReactNode
	const text, setText = React.useState(props.Text)

	React.useEffect(function()
		setText(props.Text)
	end, { props.Text })

	return e(StudioComponents.TextInput, {
		Text = text,
		PlaceholderText = props.Placeholder,
		Size = UDim2.fromScale(1, 1),
		OnChanged = setText,
		OnFocusLost = function(typed: string)
			if typed ~= props.Text then
				props.OnCommit(typed)
			end
		end,
	})
end

function Components.TextField(props: {
	Label: string,
	Text: string,
	Placeholder: string?,
	OnCommit: (string) -> (),
	LayoutOrder: number,
}): React.ReactNode
	return e(Components.Field, {
		Label = props.Label,
		LayoutOrder = props.LayoutOrder,
	}, {
		Input = e(Input, {
			Text = props.Text,
			Placeholder = props.Placeholder,
			OnCommit = props.OnCommit,
		}),
	})
end

type NumberProps = {
	Value: number?,
	Rules: NumberInput.Rules,
	Placeholder: string?,
	OnCommit: (number?) -> (),
	OnRefused: ((string?) -> ())?,
}

function Components.NumberBox(props: NumberProps): React.ReactNode
	const shown = NumberInput.format(props.Value)
	const text, setText = React.useState(shown)

	React.useEffect(function()
		setText(shown)
	end, { shown })

	return e(StudioComponents.TextInput, {
		Text = text,
		PlaceholderText = props.Placeholder,
		Size = UDim2.fromScale(1, 1),
		OnChanged = setText,
		OnFocusLost = function(typed: string)
			const ok, value, why = NumberInput.parse(typed, props.Rules)
			if not ok then
				setText(shown)
				if props.OnRefused ~= nil then
					props.OnRefused(why)
				end
				return
			end
			if props.OnRefused ~= nil then
				props.OnRefused(nil)
			end
			if value ~= props.Value then
				props.OnCommit(value)
			else
				setText(shown)
			end
		end,
	})
end

function Components.NumberField(props: {
	Label: string,
	Value: number?,
	Rules: NumberInput.Rules,
	Placeholder: string?,
	OnCommit: (number?) -> (),
	LayoutOrder: number,
}): React.ReactNode
	const refused, setRefused = React.useState(nil :: string?)

	return e(Components.Column, { Gap = 2, LayoutOrder = props.LayoutOrder }, {
		Field = e(Components.Field, { Label = props.Label, LayoutOrder = 1 }, {
			Input = e(Components.NumberBox, {
				Value = props.Value,
				Rules = props.Rules,
				Placeholder = props.Placeholder,
				OnCommit = props.OnCommit,
				OnRefused = setRefused,
			}),
		}),
		Refused = if refused ~= nil
			then e("Frame", {
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				LayoutOrder = 2,
			}, {
				Padding = e("UIPadding", { PaddingLeft = UDim.new(0, CAPTION + GAP) }),
				Text = e(Components.Text, {
					Text = `Not saved: {string.lower(props.Label)} {refused}.`,
					Tone = "bad",
				}),
			})
			else nil,
	})
end

function Components.Choice(props: {
	Items: { string },
	Labels: { [string]: string }?,
	Selected: string?,
	Placeholder: string?,
	OnSelect: (string?) -> (),
}): React.ReactNode
	local ids = props.Items
	const selected = props.Selected
	if selected ~= nil and table.find(ids, selected) == nil then
		ids = table.clone(ids)
		table.insert(ids, 1, selected)
	end

	const labels = props.Labels
	const items: { { Id: string, Text: string } } = {}
	for _, id in ids do
		table.insert(items, { Id = id, Text = if labels ~= nil then labels[id] or id else id })
	end

	return e(StudioComponents.Dropdown, {
		Items = items,
		SelectedItem = selected,
		DefaultText = props.Placeholder or "Not set",
		ClearButton = true,
		Size = UDim2.fromScale(1, 1),
		OnItemSelected = props.OnSelect,
	})
end

function Components.Picker(props: {
	Label: string,
	Items: { string },
	Labels: { [string]: string }?,
	Selected: string?,
	Placeholder: string?,
	OnSelect: (string?) -> (),
	LayoutOrder: number,
}): React.ReactNode
	return e(Components.Field, {
		Label = props.Label,
		LayoutOrder = props.LayoutOrder,
	}, {
		Drop = e(Components.Choice, {
			Items = props.Items,
			Labels = props.Labels,
			Selected = props.Selected,
			Placeholder = props.Placeholder,
			OnSelect = props.OnSelect,
		}),
	})
end

function Components.StatusRow(props: {
	Status: string,
	Text: string,
	Detail: string?,
	LayoutOrder: number?,
}): React.ReactNode
	const theme = StudioComponents.useTheme()

	const body: { [string]: React.ReactNode } = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 2),
		}),
		Title = e(Components.Text, { Text = props.Text, LayoutOrder = 1 }),
	}
	if props.Detail ~= nil then
		body.Detail = e(Components.Text, { Text = props.Detail, Tone = "dim", LayoutOrder = 2 })
	end

	return e("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = props.LayoutOrder,
	}, {
		Dot = e("Frame", {
			BackgroundColor3 = statusColor(theme, props.Status),
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, 4),
			Size = UDim2.fromOffset(DOT, DOT),
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(1, 0) }),
		}),
		Body = e("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(GUTTER, 0),
			Size = UDim2.new(1, -GUTTER, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
		}, body),
	})
end

function Components.Notice(props: {
	Ok: boolean,
	Text: string,
	OnDismiss: () -> (),
	LayoutOrder: number?,
}): React.ReactNode
	return e(Components.Section, {
		Title = if props.Ok then "Done" else "Didn't work",
		Status = if props.Ok then "ok" else "bad",
		LayoutOrder = props.LayoutOrder,
	}, {
		Text = e(Components.Text, { Text = props.Text, LayoutOrder = 1 }),
		Dismiss = e(Components.Row, { LayoutOrder = 2 }, {
			Button = e(Components.Action, {
				Text = "OK",
				OnActivated = props.OnDismiss,
			}),
		}),
	})
end

function Components.Fold(props: {
	Title: string,
	Summary: string?,
	Status: string?,
	Open: boolean,
	OnToggle: () -> (),
	LayoutOrder: number?,
	children: React.ReactNode,
}): React.ReactNode
	const theme = StudioComponents.useTheme()
	const hovered, setHovered = React.useState(false)
	const status = props.Status
	const modifier = if hovered
		then Enum.StudioStyleGuideModifier.Hover
		else Enum.StudioStyleGuideModifier.Default

	const header = e("TextButton", {
		AutoButtonColor = false,
		BackgroundColor3 = theme:GetColor(Enum.StudioStyleGuideColor.Button, modifier),
		BackgroundTransparency = if hovered then 0 else 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, FOLD_HEIGHT),
		Text = "",
		LayoutOrder = 1,
		[React.Event.Activated] = props.OnToggle,
		[React.Event.MouseEnter] = function()
			setHovered(true)
		end,
		[React.Event.MouseLeave] = function()
			setHovered(false)
		end,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, CORNER) }),
		Arrow = e("ImageLabel", {
			Image = ARROW_IMAGE,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, PAD + 4, 0.5, 0),
			Size = UDim2.fromOffset(8, 4),
			Rotation = if props.Open then 0 else -90,
			BackgroundTransparency = 1,
			ImageColor3 = theme:GetColor(Enum.StudioStyleGuideColor.MainText),
		}),
		Title = e("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(PAD + 16, 0),
			Size = UDim2.new(0, FOLD_TITLE, 1, 0),
			Text = props.Title,
			TextXAlignment = Enum.TextXAlignment.Left,
			Font = Enum.Font.SourceSansBold,
			TextSize = 15,
			TextColor3 = theme:GetColor(Enum.StudioStyleGuideColor.MainText),
		}),
		Summary = e("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(PAD + 16 + FOLD_TITLE, 0),
			Size = UDim2.new(1, -(PAD * 2 + 16 + FOLD_TITLE), 1, 0),
			Text = props.Summary or "",
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextXAlignment = Enum.TextXAlignment.Right,
			Font = StudioComponents.Constants.DefaultFont,
			TextSize = StudioComponents.Constants.DefaultTextSize,
			TextColor3 = if status ~= nil and status ~= "ok"
				then statusColor(theme, status)
				else theme:GetColor(Enum.StudioStyleGuideColor.DimmedText),
		}),
	})

	return e("Frame", {
		BackgroundColor3 = theme:GetColor(Enum.StudioStyleGuideColor.Titlebar),
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = props.LayoutOrder,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, CORNER) }),
		Stroke = e("UIStroke", {
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = theme:GetColor(Enum.StudioStyleGuideColor.Border),
			Thickness = 1,
		}),
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		Header = header,
		Body = if props.Open
			then e("Frame", {
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				LayoutOrder = 2,
			}, {
				Padding = e("UIPadding", {
					PaddingTop = UDim.new(0, 4),
					PaddingBottom = UDim.new(0, PAD),
					PaddingLeft = UDim.new(0, PAD + 2),
					PaddingRight = UDim.new(0, PAD + 2),
				}),
				Content = e(Components.Column, nil, props.children),
			})
			else nil,
	})
end

function Components.Link(props: {
	Text: string,
	OnActivated: () -> (),
	LayoutOrder: number?,
}): React.ReactNode
	const theme = StudioComponents.useTheme()
	const hovered, setHovered = React.useState(false)
	return e("TextButton", {
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(0, ROW_HEIGHT),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = props.LayoutOrder,
		Text = props.Text,
		Font = if hovered
			then Enum.Font.SourceSansSemibold
			else StudioComponents.Constants.DefaultFont,
		TextSize = StudioComponents.Constants.DefaultTextSize,
		TextColor3 = theme:GetColor(Enum.StudioStyleGuideColor.LinkText),
		[React.Event.Activated] = props.OnActivated,
		[React.Event.MouseEnter] = function()
			setHovered(true)
		end,
		[React.Event.MouseLeave] = function()
			setHovered(false)
		end,
	})
end

function Components.Swatch(props: { Color: Color3?, LayoutOrder: number? }): React.ReactNode
	const theme = StudioComponents.useTheme()
	return e("Frame", {
		BackgroundColor3 = props.Color or theme:GetColor(Enum.StudioStyleGuideColor.DimmedText),
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(12, 12),
		LayoutOrder = props.LayoutOrder,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, 3) }),
		Stroke = e("UIStroke", {
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = theme:GetColor(Enum.StudioStyleGuideColor.Border),
		}),
	})
end

function Components.ListRow(props: {
	Status: string,
	Name: string,
	Tag: string?,
	TagColor: Color3?,
	Note: string,
	OnActivated: () -> (),
	LayoutOrder: number?,
}): React.ReactNode
	const theme = StudioComponents.useTheme()
	const hovered, setHovered = React.useState(false)

	return e("TextButton", {
		AutoButtonColor = false,
		BackgroundColor3 = theme:GetColor(
			Enum.StudioStyleGuideColor.Button,
			Enum.StudioStyleGuideModifier.Hover
		),
		BackgroundTransparency = if hovered then 0 else 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, LIST_ROW_HEIGHT),
		Text = "",
		LayoutOrder = props.LayoutOrder,
		[React.Event.Activated] = props.OnActivated,
		[React.Event.MouseEnter] = function()
			setHovered(true)
		end,
		[React.Event.MouseLeave] = function()
			setHovered(false)
		end,
	}, {
		Corner = e("UICorner", { CornerRadius = UDim.new(0, 4) }),
		Dot = e("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = statusColor(theme, props.Status),
			BorderSizePixel = 0,
			Position = UDim2.new(0, 8, 0.5, 0),
			Size = UDim2.fromOffset(DOT, DOT),
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(1, 0) }),
		}),
		Name = e("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(24, 0),
			Size = UDim2.new(0, LIST_NAME, 1, 0),
			Text = props.Name,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextXAlignment = Enum.TextXAlignment.Left,
			Font = Enum.Font.SourceSansBold,
			TextSize = StudioComponents.Constants.DefaultTextSize,
			TextColor3 = theme:GetColor(Enum.StudioStyleGuideColor.MainText),
		}),
		-- The colour sits in a swatch rather than on the text: some difficulties are
		-- near-black or deep blue, which a dark theme makes unreadable as text.
		Swatch = e("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 24 + LIST_NAME, 0.5, 0),
			Size = UDim2.fromOffset(12, 12),
		}, {
			Square = e(Components.Swatch, { Color = props.TagColor }),
		}),
		Tag = e("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(24 + LIST_NAME + 18, 0),
			Size = UDim2.new(0, LIST_TAG - 18, 1, 0),
			Text = props.Tag or "",
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextXAlignment = Enum.TextXAlignment.Left,
			Font = StudioComponents.Constants.DefaultFont,
			TextSize = StudioComponents.Constants.DefaultTextSize,
			TextColor3 = theme:GetColor(Enum.StudioStyleGuideColor.MainText),
		}),
		Note = e("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(24 + LIST_NAME + LIST_TAG, 0),
			Size = UDim2.new(1, -(24 + LIST_NAME + LIST_TAG + 22), 1, 0),
			Text = props.Note,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextXAlignment = Enum.TextXAlignment.Right,
			Font = StudioComponents.Constants.DefaultFont,
			TextSize = StudioComponents.Constants.DefaultTextSize,
			TextColor3 = if props.Status == "ok"
				then theme:GetColor(Enum.StudioStyleGuideColor.DimmedText)
				else statusColor(theme, props.Status),
		}),
		Chevron = e("ImageLabel", {
			Image = ARROW_IMAGE,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -11, 0.5, 0),
			Size = UDim2.fromOffset(8, 4),
			Rotation = -90,
			BackgroundTransparency = 1,
			ImageColor3 = theme:GetColor(Enum.StudioStyleGuideColor.DimmedText),
		}),
	})
end

function Components.plural(count: number, word: string): string
	return `{count} {word}{if count == 1 then "" else "s"}`
end

function Components.counts(errors: number, warnings: number): string?
	if errors > 0 and warnings > 0 then
		return `{Components.plural(errors, "error")}, {warnings} to do`
	elseif errors > 0 then
		return Components.plural(errors, "error")
	elseif warnings > 0 then
		return `{warnings} to do`
	end
	return nil
end

function Components.worst(errors: number, warnings: number): string
	return if errors > 0 then "bad" elseif warnings > 0 then "warn" else "ok"
end

return Components
