const Selection = game:GetService("Selection")

const Components = require("@Plugin/Components")
const Element = require("@Plugin/Element")
const NewTowerForm = require("@Plugin/Windows/NewTowerForm")
const React = require("@DevPackages/react")
const TowerEditor = require("@Plugin/Windows/TowerEditor")
const TowerList = require("@Plugin/Windows/TowerList")
const TowerModel = require("@Plugin/TowerModel")
const Window = require("@Plugin/Window")

const e = Element.create

type Said = { ok: boolean, text: string, tower: Instance? }

const function TowersWindow(props: Window.ContentProps): React.ReactNode
	const creating, setCreating = React.useState(false)
	const search, setSearch = React.useState("")
	const open, setOpen = React.useState({} :: { [string]: boolean })
	const said, setSaid = React.useState(nil :: Said?)

	const selected = Selection:Get()[1]
	const tower = if selected ~= nil then TowerModel.owning(selected) else nil

	const function report(ok: boolean, text: string): ()
		setSaid({ ok = ok, text = text, tower = tower })
	end

	-- A message belongs to the page it was said on, so it isn't left over on the next tower.
	local notice: React.ReactNode = nil
	if said ~= nil and said.tower == tower then
		notice = e(Components.Notice, {
			Ok = said.ok,
			Text = said.text,
			LayoutOrder = 0,
			OnDismiss = function()
				setSaid(nil)
			end,
		})
	end

	if creating then
		return e(NewTowerForm, {
			OnDone = function(made: Instance?, text: string?)
				setCreating(false)
				if made ~= nil and text ~= nil then
					setSaid({ ok = true, text = text, tower = made })
					Selection:Set({ made })
				end
			end,
		})
	end

	if tower ~= nil then
		return e(TowerEditor, {
			Tower = tower,
			Open = open,
			OnToggle = function(name: string)
				setOpen(function(old: { [string]: boolean })
					const changed = table.clone(old)
					changed[name] = not old[name]
					return changed
				end)
			end,
			OnOpenSection = function(name: string)
				setOpen(function(old: { [string]: boolean })
					const changed = table.clone(old)
					changed[name] = true
					return changed
				end)
			end,
			OnRefresh = props.OnRefresh,
			OnReport = report,
			Notice = notice,
		})
	end

	return e(TowerList, {
		Revision = props.Revision,
		Search = search,
		OnSearch = setSearch,
		OnNew = function()
			setSaid(nil)
			setCreating(true)
		end,
		OnRefresh = props.OnRefresh,
		Notice = notice,
	})
end

return TowersWindow
