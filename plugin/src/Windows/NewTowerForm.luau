const Components = require("@Plugin/Components")
const Element = require("@Plugin/Element")
const NumberInput = require("@Plugin/NumberInput")
const PlaceConfig = require("@Plugin/PlaceConfig")
const React = require("@DevPackages/react")
const StudioComponents = require("@DevPackages/studiocomponents")
const TowerActions = require("@Plugin/TowerActions")
const TowerConfig = require("@Plugin/TowerConfig")

const e = Element.create

const function TextBox(props: {
	Label: string,
	Text: string,
	Placeholder: string,
	OnChanged: (string) -> (),
	LayoutOrder: number,
}): React.ReactNode
	return e(Components.Field, { Label = props.Label, LayoutOrder = props.LayoutOrder }, {
		Input = e(StudioComponents.TextInput, {
			Text = props.Text,
			PlaceholderText = props.Placeholder,
			Size = UDim2.fromScale(1, 1),
			OnChanged = props.OnChanged,
		}),
	})
end

const function NewTowerForm(props: {
	OnDone: (Instance?, string?) -> (),
}): React.ReactNode
	const here = PlaceConfig.currentArea()
	const acronym, setAcronym = React.useState("")
	const name, setName = React.useState("")
	const difficultyText, setDifficultyText = React.useState("")
	const area, setArea = React.useState(if here ~= nil then here.id else nil :: string?)
	const catalogue, setCatalogue = React.useState(true)
	const problem, setProblem = React.useState(nil :: string?)
	const busy, setBusy = React.useState(false)

	const areaIds, areaNames = PlaceConfig.areaChoices()

	const parsedOk, difficulty =
		NumberInput.parse(difficultyText, { min = TowerConfig.firstRating(), optional = true })
	const named = if parsedOk and difficulty ~= nil
		then TowerConfig.difficultyOf(difficulty)
		else nil

	const function create(): ()
		const trimmed = TowerActions.trimmed(acronym)
		const why = TowerActions.acronymProblem(trimmed)
		if why ~= nil then
			setProblem(why)
			return
		end
		if not parsedOk then
			setProblem("The difficulty has to be a number, such as 5.33.")
			return
		end
		if catalogue and (difficulty == nil or area == nil) then
			setProblem("To add it to Config > Towers, give it a difficulty and an Area.")
			return
		end
		setProblem(nil)
		setBusy(true)
		const typedName = TowerActions.trimmed(name)
		task.spawn(function()
			const made, said = TowerActions.newTowerAsync({
				acronym = trimmed,
				name = if typedName ~= "" then typedName else nil,
				difficulty = difficulty,
				area = area,
				catalogue = catalogue,
			})
			setBusy(false)
			if made == nil then
				setProblem(said)
				return
			end
			props.OnDone(made, said)
		end)
	end

	return e(Components.Page, nil, {
		Form = e(Components.Section, {
			Title = "New tower",
			Hint = "It's built where your camera is looking, with a spawn, a winpad 40 studs up and "
				.. "an empty checkpoints folder.",
			LayoutOrder = 1,
		}, {
			Acronym = e(TextBox, {
				Label = "Acronym",
				Text = acronym,
				Placeholder = "ToH",
				OnChanged = setAcronym,
				LayoutOrder = 1,
			}),
			AcronymNote = e(Components.Text, {
				Text = "Wins are saved under the acronym, so pick one you'll keep.",
				Tone = "dim",
				LayoutOrder = 2,
			}),
			Name = e(TextBox, {
				Label = "Name",
				Text = name,
				Placeholder = "Tower of Hell",
				OnChanged = setName,
				LayoutOrder = 3,
			}),
			Difficulty = e(TextBox, {
				Label = "Difficulty",
				Text = difficultyText,
				Placeholder = "5.33",
				OnChanged = setDifficultyText,
				LayoutOrder = 4,
			}),
			DifficultyName = if named ~= nil
				then e(Components.Row, { LayoutOrder = 5 }, {
					Swatch = e(Components.Swatch, { Color = named.color, LayoutOrder = 1 }),
					Text = e(Components.Text, {
						Text = named.name,
						Tone = "dim",
						Size = UDim2.fromOffset(200, 0),
						LayoutOrder = 2,
					}),
				})
				else nil,
			Area = e(Components.Picker, {
				Label = "Area",
				Items = areaIds,
				Labels = areaNames,
				Selected = area,
				LayoutOrder = 6,
				OnSelect = setArea,
			}),
			Catalogue = e(StudioComponents.Checkbox, {
				Label = "Add it to Config > Towers",
				Value = catalogue,
				LayoutOrder = 7,
				OnChanged = function()
					setCatalogue(not catalogue)
				end,
			}),
			Problem = if problem ~= nil
				then e(Components.StatusRow, { Status = "bad", Text = problem, LayoutOrder = 8 })
				else nil,
			Buttons = e(Components.Row, { LayoutOrder = 9 }, {
				Create = e(Components.Action, {
					Text = if busy then "Making it..." else "Make tower",
					Main = true,
					Disabled = busy,
					LayoutOrder = 1,
					OnActivated = create,
				}),
				Cancel = e(Components.Action, {
					Text = "Cancel",
					Disabled = busy,
					LayoutOrder = 2,
					OnActivated = function()
						props.OnDone(nil, nil)
					end,
				}),
			}),
		}),
	})
end

return NewTowerForm
