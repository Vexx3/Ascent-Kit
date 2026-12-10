const Components = require("@Plugin/Components")
const ConfigModules = require("@Plugin/ConfigModules")
const Element = require("@Plugin/Element")
const History = require("@Plugin/History")
const HubChecks = require("@Plugin/HubChecks")
const KitCode = require("@Plugin/KitCode")
const PlaceConfig = require("@Plugin/PlaceConfig")
const PluginSettings = require("@Plugin/PluginSettings")
const PluginVersion = require("@Plugin/PluginVersion")
const Problems = require("@Plugin/Problems")
const React = require("@DevPackages/react")
const SupportReport = require("@Plugin/SupportReport")
const TowerModel = require("@Plugin/TowerModel")
const Validate = require("@Plugin/Validate")
const Window = require("@Plugin/Window")

const e = Element.create

const INSTALL_STEPS = table.concat({
	"1. Open the Toolbox and go to Creations > Group Packages.",
	"2. Insert each package listed below.",
	"3. Press Move into place. Each one goes where it belongs.",
	"4. Select each package's PackageLink and turn on AutoUpdate, so fixes reach you by themselves.",
}, "\n")

const function CheckSection(props: {
	Title: string,
	Hint: string,
	Problems: { Validate.Problem },
	Clean: string,
	Handlers: Problems.Handlers,
	LayoutOrder: number,
}): React.ReactNode
	const errors, warnings = Problems.count(props.Problems)
	return e(Components.Section, {
		Title = props.Title,
		Hint = props.Hint,
		Status = if errors + warnings > 0 then Components.worst(errors, warnings) else nil,
		Badge = Components.counts(errors, warnings) or "OK",
		LayoutOrder = props.LayoutOrder,
	}, {
		List = e(Problems.List, {
			Problems = props.Problems,
			Handlers = props.Handlers,
			Clean = props.Clean,
			LayoutOrder = 1,
		}),
	})
end

const function isOlder(version: string, than: string): boolean
	const left = string.split(version, ".")
	const right = string.split(than, ".")
	for index = 1, math.max(#left, #right) do
		const a = tonumber(left[index]) or 0
		const b = tonumber(right[index]) or 0
		if a ~= b then
			return a < b
		end
	end
	return false
end

const function VersionRow(props: { LayoutOrder: number }): React.ReactNode
	const kitVersion = ConfigModules.kitVersion()
	local detail = nil
	if kitVersion ~= nil and kitVersion ~= PluginVersion then
		detail = if isOlder(kitVersion, PluginVersion)
			then "Update the place with the guide's Updating Ascent page. Until then, some checks may "
				.. "ask for things your version doesn't have."
			else "Update the plugin in Plugins > Manage Plugins."
	end
	return e(Components.StatusRow, {
		Status = if kitVersion == PluginVersion then "ok" else "warn",
		Text = if kitVersion == nil
			then `This plugin is from Ascent {PluginVersion}. Can't tell which version the place runs.`
			elseif
				kitVersion == PluginVersion
			then `The place and this plugin are both Ascent {kitVersion}.`
			else `The place runs Ascent {kitVersion}, and this plugin is from {PluginVersion}.`,
		Detail = detail,
		LayoutOrder = props.LayoutOrder,
	})
end

const function PackageRow(
	props: { Package: ConfigModules.PackageState, LayoutOrder: number }
): React.ReactNode
	const package = props.Package
	return e(Components.StatusRow, {
		Status = "ok",
		Text = if package.version ~= nil
			then `Config is a package, version {package.version}.`
			else "Config is a package.",
		Detail = "After a change, right-click Config and choose Publish to Package. Your other "
			.. "places get it when you next open them in Studio.",
		LayoutOrder = props.LayoutOrder,
	})
end

const function AreaRows(props: { OnRefresh: () -> (), LayoutOrder: number }): React.ReactNode
	const detected = PlaceConfig.currentArea()
	const override = PluginSettings.areaOverride()
	const areaIds, areaNames = PlaceConfig.areaChoices()

	return e(Components.Column, { LayoutOrder = props.LayoutOrder }, {
		Detected = e(Components.StatusRow, {
			Status = if detected ~= nil or override ~= nil then "ok" else "warn",
			Text = if override ~= nil
				then `This place is set to {areaNames[override] or override}.`
				elseif detected ~= nil then `This place is {detected.name}.`
				else "Can't tell which Area this place is.",
			Detail = if override == nil and detected == nil
				then "Pick it below. New towers go in this Area."
				elseif override ~= nil then "Clear the box below to go back to the Place ID."
				else "Found by its Place ID in Config > Worlds.",
			LayoutOrder = 1,
		}),
		Area = e(Components.Picker, {
			Label = "Area",
			Items = areaIds,
			Labels = areaNames,
			Selected = override,
			Placeholder = if detected ~= nil then `{detected.name} (from Place ID)` else "Pick one",
			LayoutOrder = 2,
			OnSelect = function(picked)
				PluginSettings.setAreaOverride(picked)
				props.OnRefresh()
			end,
		}),
	})
end

const function InstallCode(props: {
	Missing: { KitCode.Part },
	OnRefresh: () -> (),
	OnReport: ((boolean, string) -> ())?,
	Notice: React.ReactNode,
}): React.ReactNode
	const strays = KitCode.strays(props.Missing)
	const children: { [string]: React.ReactNode } = {
		Intro = e(Components.Text, {
			Text = "This place needs Ascent's code packages. Insert them from the Toolbox.",
			LayoutOrder = 1,
		}),
		Steps = e(Components.Text, { Text = INSTALL_STEPS, LayoutOrder = 2 }),
		Help = e(Components.Text, {
			Text = "Can't find the packages? Ask for access in the Ascent Discord.",
			Tone = "dim",
			LayoutOrder = 3,
		}),
	}
	for index, part in props.Missing do
		const stray = strays[part]
		children[`Part{index}`] = e(Components.StatusRow, {
			Status = if stray ~= nil then "warn" else "bad",
			Text = `{part.name}, in {part.where}`,
			Detail = if stray ~= nil
				then `Inserted at {stray:GetFullName()}. Move into place puts it here.`
				else "Not inserted yet.",
			LayoutOrder = 10 + index,
		})
	end
	children.Actions = e(Components.Row, { LayoutOrder = 100 }, {
		Move = e(Components.Action, {
			Text = "Move into place",
			Main = true,
			Disabled = next(strays) == nil,
			LayoutOrder = 1,
			OnActivated = function()
				const moved = KitCode.moveIntoPlace(strays)
				if props.OnReport ~= nil then
					props.OnReport(
						moved > 0,
						`Moved {Components.plural(moved, "package")} into place.`
					)
				end
				props.OnRefresh()
			end,
		}),
		Refresh = e(Components.Action, {
			Text = "Refresh",
			LayoutOrder = 2,
			OnActivated = props.OnRefresh,
		}),
	})

	return e(Components.Page, nil, {
		Notice = props.Notice,
		Install = e(Components.Section, {
			Title = "Install Ascent's code",
			Status = "bad",
			LayoutOrder = 1,
		}, children),
	})
end

const function Unreadable(): React.ReactNode
	return e(Components.Page, nil, {
		Warning = e(Components.Section, {
			Title = "Can't read Config",
			Status = "bad",
			LayoutOrder = 1,
		}, {
			Row = e(Components.StatusRow, {
				Status = "bad",
				Text = "ReplicatedStorage > Config is missing or has an error",
				Detail = "If this place is from an older Ascent, its Config is in "
					.. "ReplicatedStorage > Shared: drag it out into ReplicatedStorage. If it's "
					.. "there already, the Output window names the line with the error.",
				LayoutOrder = 1,
			}),
		}),
	})
end

const function Summary(props: {
	Title: string,
	Errors: number,
	Warnings: number,
	OnRefresh: () -> (),
	OnReport: ((boolean, string) -> ())?,
	LayoutOrder: number,
	children: React.ReactNode,
}): React.ReactNode
	const errors, warnings = props.Errors, props.Warnings

	const function printReport(): ()
		const made, report = pcall(SupportReport.make)
		const tell = props.OnReport
		if made then
			print(report)
		end
		if tell ~= nil then
			tell(
				made,
				if made
					then "The report is in the Output. Copy all of it, from the first line to the "
						.. "last, and send it to whoever is helping you."
					else `Couldn't make the report: {report}`
			)
		end
	end
	return e(Components.Section, {
		Title = props.Title,
		Status = Components.worst(errors, warnings),
		Badge = Components.counts(errors, warnings) or "Ready",
		LayoutOrder = props.LayoutOrder,
	}, {
		Verdict = e(Components.StatusRow, {
			Status = Components.worst(errors, warnings),
			Text = if errors + warnings == 0
				then "Ready to publish."
				elseif errors == 0 then "It works. Have a look at what's below."
				else "Fix the errors below before you publish.",
			LayoutOrder = 1,
		}),
		Rest = e(Components.Column, { LayoutOrder = 2 }, props.children),
		Refresh = e(Components.Row, { Gap = 14, LayoutOrder = 3 }, {
			Report = e(Components.Action, {
				Text = "Print a report for support",
				LayoutOrder = 1,
				OnActivated = printReport,
			}),
			Button = e(Components.Link, {
				Text = "Refresh",
				LayoutOrder = 2,
				OnActivated = props.OnRefresh,
			}),
		}),
	})
end

const function HubCheck(props: {
	OnRefresh: () -> (),
	Handlers: Problems.Handlers,
	Notice: React.ReactNode?,
}): React.ReactNode
	const package = ConfigModules.package()
	const problems = HubChecks.all()
	const errors, warnings = Problems.count(problems)

	return e(Components.Page, nil, {
		Notice = props.Notice,
		Summary = e(Summary, {
			Title = "This hub",
			Errors = errors,
			Warnings = warnings,
			OnRefresh = props.OnRefresh,
			OnReport = props.Handlers.OnReport,
			LayoutOrder = 1,
		}, {
			Package = if package ~= nil
				then e(PackageRow, { Package = package, LayoutOrder = 1 })
				else nil,
			Version = e(VersionRow, { LayoutOrder = 2 }),
		}),
		RingSelect = e(CheckSection, {
			Title = "Ring select",
			Hint = "The screen, a camera for each Area in Config > Worlds, and their lighting.",
			Problems = problems,
			Clean = "Every Area has its camera, and all the lighting works.",
			Handlers = props.Handlers,
			LayoutOrder = 2,
		}),
	})
end

const function TowerPlaceCheck(props: {
	OnRefresh: () -> (),
	OnOpenWindow: (string) -> (),
	Handlers: Problems.Handlers,
	Notice: React.ReactNode?,
}): React.ReactNode
	const refresh = props.OnRefresh

	const placeProblems = Validate.place()
	const uiProblems = Validate.ui()
	const itemProblems = Validate.items()
	const shownCheckpoints = TowerModel.shownCheckpoints()
	const package = ConfigModules.package()

	local totalErrors = 0
	local totalWarnings = 0
	for _, list in { placeProblems, uiProblems, itemProblems } do
		const errors, warnings = Problems.count(list)
		totalErrors += errors
		totalWarnings += warnings
	end

	const children: { [string]: React.ReactNode } = {
		Notice = props.Notice,
		Summary = e(Summary, {
			Title = "This place",
			Errors = totalErrors,
			Warnings = totalWarnings,
			OnRefresh = refresh,
			OnReport = props.Handlers.OnReport,
			LayoutOrder = 1,
		}, {
			Area = e(AreaRows, { OnRefresh = refresh, LayoutOrder = 1 }),
			Package = if package ~= nil
				then e(PackageRow, { Package = package, LayoutOrder = 2 })
				else nil,
			Version = e(VersionRow, { LayoutOrder = 3 }),
			Towers = e(Components.Row, { LayoutOrder = 4 }, {
				Button = e(Components.Action, {
					Text = "Check the towers",
					OnActivated = function()
						props.OnOpenWindow("Towers")
					end,
				}),
			}),
		}),
		Setup = e(CheckSection, {
			Title = "Setup",
			Hint = "Folders, markers, teams and settings the game needs to start.",
			Problems = placeProblems,
			Clean = "Everything the game needs is here.",
			Handlers = props.Handlers,
			LayoutOrder = 3,
		}),
		Menus = e(CheckSection, {
			Title = "Menus",
			Hint = "Parts of StarterGui the menus find by name.",
			Problems = uiProblems,
			Clean = "Every menu part is here.",
			Handlers = props.Handlers,
			LayoutOrder = 4,
		}),
		Rewards = e(CheckSection, {
			Title = "Rewards",
			Hint = "Shop items, cosmetics, game pass tools and completion tools.",
			Problems = itemProblems,
			Clean = "Every reward has something to give.",
			Handlers = props.Handlers,
			LayoutOrder = 5,
		}),
	}

	if #shownCheckpoints > 0 then
		children.Shown = e(Components.Section, {
			Title = "Checkpoints are out for editing",
			Hint = "The game reads checkpoints from ServerStorage, so put these back before you "
				.. "publish.",
			Status = "warn",
			Badge = Components.plural(#shownCheckpoints, "tower"),
			LayoutOrder = 2,
		}, {
			Button = e(Components.Row, { LayoutOrder = 1 }, {
				PutBack = e(Components.Action, {
					Text = "Put them all back",
					Main = true,
					OnActivated = function()
						History.record("Put checkpoints back", function()
							for _, folder in shownCheckpoints do
								TowerModel.putBackCheckpoints(folder)
							end
						end)
						refresh()
					end,
				}),
			}),
		})
	end

	return e(Components.Page, nil, children)
end

const function CheckWindow(props: Window.ContentProps): React.ReactNode
	const said, setSaid = React.useState(nil :: { ok: boolean, text: string }?)

	local notice: React.ReactNode = nil
	if said ~= nil then
		notice = e(Components.Notice, {
			Ok = said.ok,
			Text = said.text,
			LayoutOrder = 0,
			OnDismiss = function()
				setSaid(nil)
			end,
		})
	end
	const handlers: Problems.Handlers = {
		OnFixed = props.OnRefresh,
		OnReport = function(ok: boolean, text: string)
			setSaid({ ok = ok, text = text })
		end,
	}

	const missing = KitCode.missing()
	if #missing > 0 then
		return e(InstallCode, {
			Missing = missing,
			OnRefresh = props.OnRefresh,
			OnReport = handlers.OnReport,
			Notice = notice,
		})
	end
	if not PlaceConfig.isReadable() then
		return e(Unreadable)
	end
	if PlaceConfig.isHub() then
		return e(HubCheck, { OnRefresh = props.OnRefresh, Handlers = handlers, Notice = notice })
	end
	return e(TowerPlaceCheck, {
		OnRefresh = props.OnRefresh,
		OnOpenWindow = props.OnOpenWindow,
		Handlers = handlers,
		Notice = notice,
	})
end

return CheckWindow
