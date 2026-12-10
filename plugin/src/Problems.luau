const ScriptEditorService = game:GetService("ScriptEditorService")

const Components = require("@Plugin/Components")
const ConfigModules = require("@Plugin/ConfigModules")
const Element = require("@Plugin/Element")
const History = require("@Plugin/History")
const NumberInput = require("@Plugin/NumberInput")
const React = require("@DevPackages/react")
const StudioComponents = require("@DevPackages/studiocomponents")
const Validate = require("@Plugin/Validate")
const Viewport = require("@Plugin/Viewport")

const e = Element.create

type Problem = Validate.Problem

export type Handlers = {
	OnFixed: () -> (),
	OnReport: ((ok: boolean, text: string) -> ())?,
	OnOpenSection: ((name: string) -> ())?,
}

const INDENT = 14
const NUMBER_WIDTH = 90
const CHOICE_WIDTH = 190

const Problems = {}

function Problems.count(problems: { Problem }): (number, number)
	local errors, warnings = 0, 0
	for _, problem in problems do
		if problem.severity == "error" then
			errors += 1
		else
			warnings += 1
		end
	end
	return errors, warnings
end

function Problems.sorted(problems: { Problem }): { Problem }
	const list: { Problem } = {}
	for _, severity in { "error", "warning" } do
		for _, problem in problems do
			if problem.severity == severity then
				table.insert(list, problem)
			end
		end
	end
	return list
end

const function Caption(props: { Text: string, LayoutOrder: number? }): React.ReactNode
	const theme = StudioComponents.useTheme()
	return e("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(0, 24),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = props.LayoutOrder,
		Text = props.Text,
		Font = StudioComponents.Constants.DefaultFont,
		TextSize = StudioComponents.Constants.DefaultTextSize,
		TextColor3 = theme:GetColor(Enum.StudioStyleGuideColor.DimmedText),
	})
end

const function NumberAsk(props: {
	Ask: Validate.NumberAsk,
	OnDone: () -> (),
	LayoutOrder: number?,
}): React.ReactNode
	const ask = props.Ask
	const text, setText = React.useState("")
	const refused, setRefused = React.useState(nil :: string?)

	const function commit(typed: string): ()
		const ok, value, why = NumberInput.parse(typed, ask.rules)
		if not ok then
			setRefused(why)
			return
		end
		setRefused(nil)
		History.record("Set value", function()
			ask.apply(value)
		end)
		props.OnDone()
	end

	const label = ask.label
	return e(Components.Column, { Gap = 2, LayoutOrder = props.LayoutOrder }, {
		Inputs = e(Components.Row, { LayoutOrder = 1 }, {
			Box = e("Frame", {
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(NUMBER_WIDTH, 24),
				LayoutOrder = 1,
			}, {
				Input = e(StudioComponents.TextInput, {
					Text = text,
					PlaceholderText = ask.placeholder,
					Size = UDim2.fromScale(1, 1),
					OnChanged = setText,
					OnFocusLost = function(typed: string, enterPressed: boolean)
						if enterPressed then
							commit(typed)
						end
					end,
				}),
			}),
			Unit = if label ~= nil then e(Caption, { Text = label, LayoutOrder = 2 }) else nil,
			Set = e(Components.Action, {
				Text = "Set",
				Main = true,
				LayoutOrder = 3,
				OnActivated = function()
					commit(text)
				end,
			}),
		}),
		Refused = if refused ~= nil
			then e(
				Components.Text,
				{ Text = `That number {refused}.`, Tone = "bad", LayoutOrder = 2 }
			)
			else nil,
	})
end

const function ChoiceAsk(props: {
	Ask: Validate.ChoiceAsk,
	OnDone: () -> (),
	LayoutOrder: number?,
}): React.ReactNode
	const ask = props.Ask
	return e("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(CHOICE_WIDTH, 24),
		LayoutOrder = props.LayoutOrder,
	}, {
		Drop = e(Components.Choice, {
			Items = ask.items,
			Labels = ask.labels,
			Placeholder = "Pick one",
			OnSelect = function(picked)
				History.record("Pick value", function()
					ask.apply(picked)
				end)
				props.OnDone()
			end,
		}),
	})
end

const function sectionName(section: string): string
	return string.upper(string.sub(section, 1, 1)) .. string.sub(section, 2)
end

function Problems.Row(props: {
	Problem: Problem,
	Handlers: Handlers,
	LayoutOrder: number?,
}): React.ReactNode
	const problem = props.Problem
	const handlers = props.Handlers
	const busy, setBusy = React.useState(false)

	const actions: { [string]: React.ReactNode } = {}
	const number = problem.number
	if number ~= nil then
		actions.Number = e(NumberAsk, { Ask = number, OnDone = handlers.OnFixed, LayoutOrder = 1 })
	end
	const choice = problem.choice
	if choice ~= nil then
		actions.Choice = e(ChoiceAsk, { Ask = choice, OnDone = handlers.OnFixed, LayoutOrder = 2 })
	end

	const fix = problem.fix
	const fixAsync = problem.fixAsync
	const label = problem.fixLabel or "Fix"
	local run: (() -> ())? = nil
	if fixAsync ~= nil then
		const write: () -> (boolean, string) = fixAsync
		run = function()
			setBusy(true)
			task.spawn(function()
				const ok, said = write()
				setBusy(false)
				const report = handlers.OnReport
				if report ~= nil then
					report(ok, said)
				end
				handlers.OnFixed()
			end)
		end
	elseif fix ~= nil then
		const change: () -> () = fix
		run = function()
			History.record(label, change)
			handlers.OnFixed()
		end
	end
	if run ~= nil then
		actions.Fix = e(Components.Action, {
			Text = if busy then "Working..." else label,
			Main = true,
			Disabled = busy,
			LayoutOrder = 3,
			OnActivated = run,
		})
	end

	const show = problem.show
	if show ~= nil and #show > 0 then
		const targets: { Instance } = show
		actions.Show = e(Components.Action, {
			Text = problem.showLabel or "Show me",
			LayoutOrder = 4,
			OnActivated = function()
				Viewport.show(targets)
			end,
		})
	end

	const open = problem.open
	const module = if open ~= nil then ConfigModules.find(open) else nil
	if open ~= nil and module ~= nil then
		const target: ModuleScript = module
		actions.Open = e(Components.Action, {
			Text = `Open Config > {open}`,
			LayoutOrder = 5,
			OnActivated = function()
				task.spawn(function()
					ScriptEditorService:OpenScriptDocumentAsync(target)
				end)
			end,
		})
	end

	const section = problem.section
	const openSection = handlers.OnOpenSection
	if section ~= nil and openSection ~= nil then
		const name: string = section
		const go: (string) -> () = openSection
		actions.Section = e(Components.Action, {
			Text = `Go to {sectionName(name)}`,
			LayoutOrder = 6,
			OnActivated = function()
				go(name)
			end,
		})
	end

	const children: { [string]: React.ReactNode } = {
		Layout = e("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, Components.GAP),
		}),
		Status = e(Components.StatusRow, {
			Status = if problem.severity == "error" then "bad" else "warn",
			Text = problem.title,
			Detail = problem.detail,
			LayoutOrder = 1,
		}),
	}
	if next(actions) ~= nil then
		children.Actions = e("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = 2,
		}, {
			Padding = e("UIPadding", { PaddingLeft = UDim.new(0, INDENT) }),
			Buttons = e(Components.Row, nil, actions),
		})
	end

	return e("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = props.LayoutOrder,
	}, children)
end

function Problems.List(props: {
	Problems: { Problem },
	Handlers: Handlers,
	Clean: string?,
	LayoutOrder: number?,
}): React.ReactNode
	if #props.Problems == 0 then
		return e(Components.StatusRow, {
			Status = "ok",
			Text = props.Clean or "Nothing to fix.",
			LayoutOrder = props.LayoutOrder,
		})
	end

	const rows: { [string]: React.ReactNode } = {}
	for index, problem in Problems.sorted(props.Problems) do
		rows[`{index}_{problem.title}`] = e(Problems.Row, {
			Problem = problem,
			Handlers = props.Handlers,
			LayoutOrder = index,
		})
	end

	return e(Components.Column, { Gap = Components.GAP + 4, LayoutOrder = props.LayoutOrder }, rows)
end

return Problems
