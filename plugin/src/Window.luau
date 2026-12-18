const ChangeHistoryService = game:GetService("ChangeHistoryService")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")
const Selection = game:GetService("Selection")
const ServerStorage = game:GetService("ServerStorage")
const StarterGui = game:GetService("StarterGui")
const Workspace = game:GetService("Workspace")

const Element = require("@Plugin/Element")
const React = require("@DevPackages/react")
const ReactRoblox = require("@DevPackages/react-roblox")
const StudioComponents = require("@DevPackages/studiocomponents")

const e = Element.create

export type ContentProps = {
	Revision: number,
	OnRefresh: () -> (),
	OnOpenWindow: (name: string) -> (),
}

export type Options = {
	id: string,
	title: string,
	width: number,
	height: number,
	content: (ContentProps) -> React.ReactNode,
	followsSelection: boolean,
	onOpenWindow: (name: string) -> (),
}

export type Window = {
	widget: DockWidgetPluginGui,
	refresh: () -> (),
	open: () -> (),
	destroy: () -> (),
}

const LIVE_DELAY = 0.4

const WATCHED: { Instance } = { Workspace, ServerStorage, StarterGui, ReplicatedStorage }

const Window = {}

function Window.createAsync(pluginObject: Plugin, options: Options): Window
	const widget = pluginObject:CreateDockWidgetPluginGuiAsync(
		options.id,
		DockWidgetPluginGuiInfo.new(
			Enum.InitialDockState.Float,
			false,
			false,
			options.width,
			options.height,
			360,
			300
		)
	)
	widget.Title = options.title
	widget.Name = options.id
	widget.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	const root = ReactRoblox.createRoot(widget)
	local revision = 0
	const connections: { RBXScriptConnection } = {}

	const function refresh(): ()
		if not widget.Enabled then
			return
		end
		revision += 1
		root:render(e(StudioComponents.PluginProvider, {
			Plugin = pluginObject,
		}, {
			Background = e(StudioComponents.Background, nil, {
				Content = e(options.content, {
					Revision = revision,
					OnRefresh = refresh,
					OnOpenWindow = options.onOpenWindow,
				}),
			}),
		}))
	end

	local scheduled: thread? = nil
	const function schedule(): ()
		if scheduled ~= nil or not widget.Enabled then
			return
		end
		scheduled = task.delay(LIVE_DELAY, function()
			scheduled = nil
			refresh()
		end)
	end

	table.insert(
		connections,
		widget:GetPropertyChangedSignal("Enabled"):Connect(function()
			if widget.Enabled then
				refresh()
			end
		end)
	)
	if options.followsSelection then
		table.insert(connections, Selection.SelectionChanged:Connect(refresh))
	end

	-- Edit mode only: in a playtest the place changes every frame and nothing here applies.
	if RunService:IsEdit() then
		table.insert(connections, ChangeHistoryService.OnUndo:Connect(schedule))
		table.insert(connections, ChangeHistoryService.OnRedo:Connect(schedule))
		table.insert(connections, ChangeHistoryService.OnRecordingFinished:Connect(schedule))
		for _, service in WATCHED do
			table.insert(connections, service.DescendantAdded:Connect(schedule))
			table.insert(connections, service.DescendantRemoving:Connect(schedule))
		end
	end
	refresh()

	return {
		widget = widget,
		refresh = refresh,
		open = function()
			widget.Enabled = true
		end,
		destroy = function()
			if scheduled ~= nil then
				task.cancel(scheduled)
				scheduled = nil
			end
			for _, connection in connections do
				connection:Disconnect()
			end
			root:unmount()
		end,
	}
end

return Window
