--[=[
MIT License

Copyright (c) 2026 Zylx Studios

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
]=]

const RunService = game:GetService("RunService")
const Selection = game:GetService("Selection")

const CameraGuides = require("@Plugin/CameraGuides")
const CheckWindow = require("@Plugin/Windows/CheckWindow")
const ConfigMenu = require("@Plugin/ConfigMenu")
const ConfigModules = require("@Plugin/ConfigModules")
const History = require("@Plugin/History")
const PlaceConfig = require("@Plugin/PlaceConfig")
const PlaytestLog = require("@Plugin/PlaytestLog")
const PluginSettings = require("@Plugin/PluginSettings")
const RingCameras = require("@Plugin/RingCameras")
const TestTower = require("@Plugin/TestTower")
const TowerActions = require("@Plugin/TowerActions")
const TowerModel = require("@Plugin/TowerModel")
const TowersWindow = require("@Plugin/Windows/TowersWindow")
const Window = require("@Plugin/Window")

-- Material icons, uploaded to Roblox as images. A Creator Store image rather
-- than an rbxasset path: Studio refuses most of its own texture paths to a
-- plugin and logs "Unable to load plugin icon".
const ICONS = {
	towers = "rbxassetid://6035107922",
	addCheckpoint = "rbxassetid://6034483678",
	checkpoints = "rbxassetid://6031075931",
	testTower = "rbxassetid://6026663699",
	check = "rbxassetid://6023426951",
	config = "rbxassetid://6031280882",
	cameras = "rbxassetid://6026671213",
	lookThrough = "rbxassetid://6031763426",
	aimHere = "rbxassetid://6034509987",
}

PluginSettings.setStore(plugin)
CameraGuides.start()

const isHub = PlaceConfig.isHub()
const toolbar = plugin:CreateToolbar("Ascent")
const windows: { [string]: Window.Window? } = {}
const cleanups: { () -> () } = {}

-- The plugin runs inside a playtest's server and client too. There it records
-- their errors for the support report, which is printed back in edit mode.
if not RunService:IsEdit() then
	table.insert(cleanups, PlaytestLog.start())
end

const function tell(message: string): ()
	warn(`[Ascent Setup] {message}`)
end

const function refreshWindows(): ()
	for _, window in windows do
		window.refresh()
	end
end

const function openWindow(name: string): ()
	const window = windows[name]
	if window ~= nil then
		window.open()
	end
end

const function tool(
	id: string,
	text: string,
	tip: string,
	icon: string,
	run: () -> (),
	shortcut: boolean?
): PluginToolbarButton
	const button = toolbar:CreateButton(`Ascent{id}`, tip, icon, text)
	button.ClickableWhenViewportHidden = true
	button.Click:Connect(run)
	if shortcut == true then
		const action = plugin:CreatePluginAction(`Ascent{id}`, `Ascent: {text}`, tip, icon, true)
		action.Triggered:Connect(run)
	end
	return button
end

const function windowTool(
	id: string,
	text: string,
	tip: string,
	icon: string,
	window: Window.Window
): ()
	const button = tool(id, text, tip, icon, function()
		window.widget.Enabled = not window.widget.Enabled
	end)
	const function sync(): ()
		button:SetActive(window.widget.Enabled)
	end
	window.widget:GetPropertyChangedSignal("Enabled"):Connect(sync)
	sync()
end

if not isHub then
	const towersWindow = Window.createAsync(plugin, {
		id = "AscentTowers",
		title = "Towers",
		width = 480,
		height = 680,
		content = TowersWindow,
		followsSelection = true,
		onOpenWindow = openWindow,
	})
	windows.Towers = towersWindow
	windowTool(
		"Towers",
		"Towers",
		"List your towers, or edit the one you have selected",
		ICONS.towers,
		towersWindow
	)

	tool(
		"AddCheckpoint",
		"Add Checkpoint",
		"Add a checkpoint to the selected tower, where you're looking",
		ICONS.addCheckpoint,
		function()
			const tower = TowerActions.selectedTower()
			if tower == nil then
				tell("Select a tower, or anything in it, first.")
				return
			end
			TowerActions.addCheckpoint(TowerModel.read(tower))
			refreshWindows()
		end,
		true
	)

	local checkpointsButton: PluginToolbarButton
	const function syncCheckpoints(): ()
		const tower = TowerActions.selectedTower()
		const folder = if tower ~= nil then TowerModel.workspaceCheckpoints(tower) else nil
		checkpointsButton:SetActive(
			folder ~= nil and folder:GetAttribute(TowerModel.SHOWN_ATTRIBUTE) ~= nil
		)
	end
	checkpointsButton = tool(
		"Checkpoints",
		"Checkpoints",
		"Show the selected tower's checkpoints so you can move them, or put them back",
		ICONS.checkpoints,
		function()
			const tower = TowerActions.selectedTower()
			if tower == nil then
				tell("Select a tower, or anything in it, first.")
				return
			end
			print(`[Ascent Setup] {TowerActions.toggleCheckpoints(TowerModel.read(tower))}`)
			syncCheckpoints()
			refreshWindows()
		end,
		true
	)
	const selectionWatch = Selection.SelectionChanged:Connect(syncCheckpoints)
	table.insert(cleanups, function()
		selectionWatch:Disconnect()
	end)

	tool(
		"TestTower",
		"Test Tower",
		"Play the selected tower, starting on the selected part if you picked one",
		ICONS.testTower,
		function()
			const why = TestTower.start()
			if why ~= nil then
				tell(why)
			end
		end,
		true
	)
else
	local camerasButton: PluginToolbarButton
	camerasButton = tool(
		"Cameras",
		"Cameras",
		"Show which way each ring camera points",
		ICONS.cameras,
		function()
			PluginSettings.setCameraGuides(not PluginSettings.cameraGuides())
			CameraGuides.sync()
			camerasButton:SetActive(PluginSettings.cameraGuides())
		end
	)
	camerasButton:SetActive(PluginSettings.cameraGuides())

	tool(
		"LookThrough",
		"Look Through",
		"Look through the selected ring camera. Press again for the next one",
		ICONS.lookThrough,
		function()
			const camera = RingCameras.nextToView(Selection:Get()[1])
			if camera == nil then
				tell("This place has no ring cameras yet. The Check window can add them.")
				return
			end
			Selection:Set({ camera.part })
			RingCameras.lookThrough(camera.part)
		end,
		true
	)

	tool(
		"AimHere",
		"Aim Here",
		"Move the selected ring camera to your current view",
		ICONS.aimHere,
		function()
			const selected = Selection:Get()[1]
			const camera = if selected ~= nil then RingCameras.owning(selected) else nil
			if camera == nil then
				tell("Select a ring camera first. Look Through selects one for you.")
				return
			end
			History.record("Aim ring camera", function()
				RingCameras.moveToView(camera.part)
			end)
			refreshWindows()
		end,
		true
	)
end

const checkWindow = Window.createAsync(plugin, {
	id = "AscentCheck",
	title = if isHub then "Hub Check" else "Place Check",
	width = 460,
	height = 620,
	content = CheckWindow,
	followsSelection = false,
	onOpenWindow = openWindow,
})
windows.Check = checkWindow
windowTool("Check", "Check", "Check this place is ready to publish", ICONS.check, checkWindow)

tool("Config", "Config", "Open one of the Config scripts", ICONS.config, function()
	ConfigMenu.showAsync(plugin)
end)

plugin.Unloading:Connect(function()
	for _, cleanup in cleanups do
		cleanup()
	end
	for _, window in windows do
		window.destroy()
	end
	ConfigModules.forget()
	CameraGuides.destroy()
end)
