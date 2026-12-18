const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const RunService = game:GetService("RunService")
const UserInputService = game:GetService("UserInputService")
const Workspace = game:GetService("Workspace")

const Elements = require("@Client/EditUILayout/Elements")
const Handle = require("@Client/EditUILayout/Handle")
const InputActions = require("@Client/Settings/InputActions")
const Instances = require("@Shared/Instances")
const MessagesConfig = require("@Config/Messages")
const Screens = require("@Client/UI/Screens")
const Snap = require("@Client/EditUILayout/Snap")
const Trove = require("@Packages/trove")
const VisualsConfig = require("@Config/Visuals")
const WarnOnce = require("@Client/UI/WarnOnce")

type Resolved = { key: string, element: GuiObject }

type EditorParts = {
	scrim: Frame,
	guideX: Frame,
	guideY: Frame,
	handle: Handle.Parts,
}

type EditorLayers = {
	overlay: ScreenGui,
	scrim: Frame,
	grips: ScreenGui,
	panel: ScreenGui,
}

type UndoStep = { entry: Resolved, was: Elements.Entry }

type Undo = {
	picked: (entry: Resolved?) -> (),
	moved: (entry: Resolved) -> (),
	record: (entry: Resolved, was: Elements.Entry) -> (),
	undo: () -> (),
}

const localPlayer = Players.LocalPlayer

const EditUILayoutController = {}

const LOOK = VisualsConfig.layoutEditor
const SCRIM_COLOR = if LOOK ~= nil then LOOK.background else Color3.fromRGB(24, 26, 30)

const BLOCK_ACTION = "AscentLayoutEditorBlockInput"

const GUIDE_COLOR = if LOOK ~= nil then LOOK.guide else Color3.fromRGB(255, 205, 90)
const DISPLAY_ORDER = 2_000_000
const PANEL_MARGIN = 12
const BAR_TEMPLATE = "EditLayoutBar"
const PARTS_FOLDER = "EditLayoutParts"
const BAR_BUTTONS = { "UndoButton", "ResetButton", "CancelButton", "SaveButton" }

const PART_NAMES = { "Scrim", "GuideX", "GuideY", "Grip", "Outline" }

const warnMissing = WarnOnce.forPrefix("EditUILayout:")

local saved: Elements.Layout = {}
local editing = false
local discard: (() -> ())? = nil

const function endSession(): ()
	const cancel = discard
	if cancel ~= nil then
		cancel()
	end
end

const function applyAll(): ()
	for _, found in Elements.resolveAll() do
		Elements.rememberHome(found.element)

		const entry = saved[Elements.keyFor(found.key)]
		if entry ~= nil then
			Elements.apply(found.element, entry)
		end
	end
end

const function reapply(): ()
	if editing then
		return
	end
	Elements.releaseSavedRows(saved)
	applyAll()
end

--[=[
	Re-applies once the engine has laid the screen out for its new size: a
	render step and a heartbeat, since AbsolutePosition settles in the render.
]=]
const function reapplyAfterLayout(): ()
	task.spawn(function()
		RunService.PreRender:Wait()
		RunService.Heartbeat:Wait()
		reapply()
	end)
end

function EditUILayoutController.load(data: unknown): ()
	saved = Elements.fromSaved(data)
	reapply()
end

const function entryOf(element: GuiObject): Elements.Entry?
	if not Elements.isMeasurable(element) then
		return nil
	end
	const centre = Elements.centreOf(element)
	return { x = centre.X, y = centre.Y, scale = Elements.scaleOf(element).Scale }
end

const function readCurrent(): Elements.Layout
	const layout: Elements.Layout = {}
	for key, entry in saved do
		if not Elements.isThisDevice(key) then
			layout[key] = entry
		end
	end
	if Elements.viewport() == nil then
		return layout
	end
	for _, found in Elements.resolveAll() do
		const entry = entryOf(found.element)
		if entry ~= nil then
			layout[Elements.keyFor(found.key)] = entry
		end
	end
	return layout
end

const function isolate(
	trove: Trove.Trove,
	found: { Resolved },
	mine: { [ScreenGui]: boolean }
): () -> ()
	const keep: { [Instance]: boolean } = {}
	const editable: { [Instance]: boolean } = {}
	for _, entry in found do
		editable[entry.element] = true
		local node: Instance? = entry.element
		while node ~= nil and not node:IsA("PlayerGui") do
			keep[node] = true
			node = node.Parent
		end
	end

	const playerGui = localPlayer:FindFirstChild("PlayerGui")
	if playerGui == nil then
		return function() end
	end

	const wantVisible: { { object: GuiObject, visible: boolean } } = {}
	const wantEnabled: { { gui: ScreenGui, enabled: boolean } } = {}

	const function holdVisible(object: GuiObject, visible: boolean): ()
		const was = object.Visible
		table.insert(wantVisible, { object = object, visible = visible })
		trove:Add(function()
			object.Visible = was
		end)
	end

	const function holdEnabled(gui: ScreenGui, enabled: boolean): ()
		const was = gui.Enabled
		table.insert(wantEnabled, { gui = gui, enabled = enabled })
		trove:Add(function()
			gui.Enabled = was
		end)
	end

	const function descend(parent: Instance): ()
		for _, child in parent:GetChildren() do
			if not child:IsA("GuiObject") then
				continue
			end
			holdVisible(child, keep[child] == true)
			if keep[child] and not editable[child] then
				descend(child)
			end
		end
	end

	for _, entry in found do
		for _, part in Elements.revealed(entry.key, entry.element) do
			holdVisible(part, true)
		end
	end

	for _, gui in playerGui:GetChildren() do
		if not gui:IsA("ScreenGui") or mine[gui] then
			continue
		end
		if not keep[gui] then
			holdEnabled(gui, false)
			continue
		end

		holdEnabled(gui, true)

		const wasOrder = gui.DisplayOrder
		gui.DisplayOrder = DISPLAY_ORDER + 1
		trove:Add(function()
			gui.DisplayOrder = wasOrder
		end)
		descend(gui)
	end

	return function()
		for _, entry in wantVisible do
			if entry.object.Visible ~= entry.visible then
				entry.object.Visible = entry.visible
			end
		end
		for _, entry in wantEnabled do
			if entry.gui.Enabled ~= entry.enabled then
				entry.gui.Enabled = entry.enabled
			end
		end
	end
end

--[=[
	Stops anything the player does reaching the game. The player module is never
	asked to turn the controls off: it does not reliably turn the pad back on.
]=]
const function lockDown(trove: Trove.Trove): ()
	-- The camera is told to hold still. Left alone it turns with a finger
	-- dragged across a blanked screen, which the player cannot see.
	if const camera = Workspace.CurrentCamera then
		const wasType = camera.CameraType
		camera.CameraType = Enum.CameraType.Scriptable
		trove:Add(function()
			if camera.Parent ~= nil then
				camera.CameraType = wasType
			end
		end)
	end

	InputActions.blockMovement(trove, BLOCK_ACTION)

	trove:Add(localPlayer.CharacterRemoving:Connect(endSession))
end

const function buildGuides(layer: ScreenGui, parts: EditorParts): (number?, number?) -> ()
	const function makeGuide(template: Frame): Frame
		const guide = template:Clone()
		guide.BackgroundColor3 = GUIDE_COLOR
		guide.Visible = false
		guide.Parent = layer
		return guide
	end

	const guideX = makeGuide(parts.guideX)
	const guideY = makeGuide(parts.guideY)

	return function(x: number?, y: number?): ()
		guideX.Visible = x ~= nil
		if x ~= nil then
			guideX.Position = UDim2.fromOffset(math.round(x), 0)
		end
		guideY.Visible = y ~= nil
		if y ~= nil then
			guideY.Position = UDim2.fromOffset(0, math.round(y))
		end
	end
end

const function hasBarButtons(bar: Instance): boolean
	for _, name in BAR_BUTTONS do
		const button = bar:FindFirstChild(name, true)
		if button == nil or not button:IsA("GuiButton") then
			return false
		end
	end
	return true
end

const function barTemplate(): GuiObject?
	const hud = Screens.find("HUD")
	const template = if hud ~= nil then hud:FindFirstChild(BAR_TEMPLATE) else nil
	if template ~= nil and template:IsA("GuiObject") and hasBarButtons(template) then
		return template
	end
	warnMissing(
		BAR_TEMPLATE,
		"Edit UI Layout cannot open: HUD needs an EditLayoutBar holding buttons named "
			.. table.concat(BAR_BUTTONS, ", ")
			.. "."
	)
	return nil
end

const function partsTemplate(): EditorParts?
	const hud = Screens.find("HUD")
	const folder = if hud ~= nil then hud:FindFirstChild(PARTS_FOLDER) else nil
	const scrim = Instances.findFrame(folder, "Scrim")
	const guideX = Instances.findFrame(folder, "GuideX")
	const guideY = Instances.findFrame(folder, "GuideY")
	const grip = Instances.findFrame(folder, "Grip")
	const outline = if folder ~= nil then folder:FindFirstChild("Outline") else nil
	if
		scrim == nil
		or guideX == nil
		or guideY == nil
		or grip == nil
		or outline == nil
		or not outline:IsA("UIStroke")
	then
		warnMissing(
			PARTS_FOLDER,
			"Edit UI Layout cannot open: HUD needs an EditLayoutParts folder holding "
				.. table.concat(PART_NAMES, ", ")
				.. "."
		)
		return nil
	end
	return {
		scrim = scrim,
		guideX = guideX,
		guideY = guideY,
		handle = { grip = grip, outline = outline },
	}
end

const function buildPanel(
	parent: ScreenGui,
	template: GuiObject,
	onUndo: () -> (),
	onReset: () -> (),
	onCancel: () -> (),
	onSave: () -> ()
): ((boolean) -> (), (boolean) -> (), GuiObject)
	const hud = template:FindFirstAncestorOfClass("ScreenGui")
	const styleLink = if hud ~= nil then hud:FindFirstChildOfClass("StyleLink") else nil
	if styleLink ~= nil then
		styleLink:Clone().Parent = parent
	end
	const bar = template:Clone()
	bar.Visible = true
	bar.Parent = parent

	const labels = MessagesConfig.editLayout
	const function bind(name: string, text: string, onPress: () -> ()): GuiButton
		const button = Instances.expectButton(bar, name, true)
		Instances.setButtonText(button, text)
		button.Activated:Connect(function()
			onPress()
		end)
		return button
	end
	const undo = bind("UndoButton", labels.undo, onUndo)
	undo.Visible = false
	const reset = bind("ResetButton", labels.resetThis, onReset)
	reset.Visible = false
	bind("CancelButton", labels.cancel, onCancel)
	bind("SaveButton", labels.save, onSave)

	return function(shown: boolean)
		undo.Visible = shown
	end,
		function(shown: boolean)
			reset.Visible = shown
		end,
		bar
end

const function placePanel(footer: GuiObject, found: { Resolved }): ()
	const screen = footer.Parent
	if screen == nil or not screen:IsA("GuiBase2d") then
		return
	end
	const height = screen.AbsoluteSize.Y
	const corner, size = footer.AbsolutePosition, footer.AbsoluteSize
	const left = corner.X
	local atBottom = footer.AnchorPoint.Y == 1
	const layerTop = if atBottom
		then corner.Y + size.Y + PANEL_MARGIN - height
		else corner.Y - PANEL_MARGIN

	const function covered(top: number): number
		local total = 0
		for _, entry in found do
			const element = entry.element
			if element.Visible and Elements.isMeasurable(element) then
				const at, extent = element.AbsolutePosition, element.AbsoluteSize
				const overlapWidth = math.min(left + size.X, at.X + extent.X) - math.max(left, at.X)
				const overlapHeight = math.min(top + size.Y, at.Y + extent.Y) - math.max(top, at.Y)
				if overlapWidth > 0 and overlapHeight > 0 then
					total += overlapWidth * overlapHeight
				end
			end
		end
		return total
	end

	const here = covered(corner.Y)
	const there = covered(
		if atBottom then layerTop + PANEL_MARGIN else layerTop + height - size.Y - PANEL_MARGIN
	)
	if there < here then
		atBottom = not atBottom
		footer.AnchorPoint = Vector2.new(0.5, if atBottom then 1 else 0)
		footer.Position = if atBottom
			then UDim2.new(0.5, 0, 1, -PANEL_MARGIN)
			else UDim2.new(0.5, 0, 0, PANEL_MARGIN)
	end
end

const function buildLayers(
	playerGui: Instance,
	trove: Trove.Trove,
	parts: EditorParts
): EditorLayers
	const function makeLayer(name: string, ignoreInset: boolean, order: number): ScreenGui
		const layer = Instance.new("ScreenGui")
		layer.Name = name
		layer.ResetOnSpawn = false
		layer.IgnoreGuiInset = ignoreInset
		layer.DisplayOrder = order
		layer.Parent = playerGui
		trove:Add(layer)
		return layer
	end

	const overlay = makeLayer("UILayoutEditor", true, DISPLAY_ORDER)

	const scrim = parts.scrim:Clone()
	scrim.Active = true
	scrim.Visible = true
	scrim.BackgroundColor3 = SCRIM_COLOR
	scrim.Parent = overlay

	return {
		overlay = overlay,
		scrim = scrim,
		grips = makeLayer("UILayoutEditorGrips", false, DISPLAY_ORDER + 2),
		panel = makeLayer("UILayoutEditorPanel", false, DISPLAY_ORDER + 3),
	}
end

const function buildBounds(overlay: ScreenGui): Frame
	const inset = GuiService:GetGuiInset()
	const bounds = Instance.new("Frame")
	bounds.Name = "Bounds"
	bounds.BackgroundTransparency = 1
	bounds.Position = UDim2.fromOffset(Handle.EDGE_MARGIN, inset.Y + Handle.EDGE_MARGIN)
	bounds.Size = UDim2.new(1, -Handle.EDGE_MARGIN * 2, 1, -inset.Y - Handle.EDGE_MARGIN * 2)
	bounds.Parent = overlay
	return bounds
end

const function attachHandles(
	trove: Trove.Trove,
	found: { Resolved },
	bounds: Frame,
	grips: ScreenGui,
	handleParts: Handle.Parts,
	showGuides: (number?, number?) -> (),
	onPickChanged: (Resolved?) -> (),
	onElementChanged: (Resolved) -> ()
): ({ () -> () }, () -> ())
	const placers: { () -> () } = {}
	const selectors: { (boolean) -> () } = {}
	const matchers: { (boolean) -> () } = {}

	-- Lights up every control at the size a resize just snapped to.
	const function showMatch(scale: number?): ()
		for index, entry in found do
			const matcher = matchers[index]
			if matcher ~= nil then
				matcher(
					scale ~= nil and math.abs(Elements.scaleValue(entry.element) - scale) < 0.001
				)
			end
		end
	end
	local picked: number? = nil

	const function pick(index: number?): ()
		if picked == index then
			return
		end
		if picked ~= nil then
			selectors[picked](false)
		end
		picked = index
		if index ~= nil then
			selectors[index](true)
		end
		onPickChanged(if index ~= nil then found[index] else nil)
	end

	for order, entry in found do
		const function others(): { Snap.Rect }
			const list: { Snap.Rect } = {}
			for _, other in found do
				if other.element ~= entry.element and Elements.isMeasurable(other.element) then
					table.insert(list, {
						position = other.element.AbsolutePosition,
						size = other.element.AbsoluteSize,
					})
				end
			end
			return list
		end

		const function peerScales(): { number }
			const scales: { number } = {}
			for _, other in found do
				if other.element ~= entry.element then
					table.insert(scales, Elements.scaleValue(other.element))
				end
			end
			return scales
		end

		const follow, detach, setSelected, setMatched = Handle.attach(
			entry.element,
			bounds,
			grips,
			handleParts,
			others,
			peerScales,
			showMatch,
			showGuides,
			function()
				pick(order)
			end,
			function()
				onElementChanged(entry)
			end
		)
		table.insert(placers, follow)
		selectors[order] = setSelected
		matchers[order] = setMatched
		trove:Add(detach :: Trove.Trackable)
	end

	return placers, function()
		pick(nil)
	end
end

const function newUndo(showUndo: (boolean) -> ()): Undo
	local pendingBefore: UndoStep? = nil
	local undoStep: UndoStep? = nil

	return {
		picked = function(entry: Resolved?): ()
			pendingBefore = nil
			if entry ~= nil then
				const was = entryOf(entry.element)
				if was ~= nil then
					pendingBefore = { entry = entry, was = was }
				end
			end
		end,
		moved = function(entry: Resolved): ()
			if pendingBefore ~= nil and pendingBefore.entry == entry then
				undoStep = pendingBefore
				pendingBefore = nil
				showUndo(true)
			end
		end,
		record = function(entry: Resolved, was: Elements.Entry): ()
			undoStep = { entry = entry, was = was }
			showUndo(true)
		end,
		undo = function(): ()
			const step = undoStep
			undoStep = nil
			showUndo(false)
			if step ~= nil then
				Elements.apply(step.entry.element, step.was)
			end
		end,
	}
end

const function bindScrim(trove: Trove.Trove, scrim: Frame, clearPick: () -> ()): ()
	trove:Add(scrim.InputBegan:Connect(function(input: InputObject): ()
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			clearPick()
		end
	end))
end

const function restoreLayout(layout: Elements.Layout): ()
	for _, entry in Elements.resolveAll() do
		const wanted = layout[Elements.keyFor(entry.key)]
		if wanted ~= nil then
			Elements.apply(entry.element, wanted)
		end
	end
end

function EditUILayoutController.open(): ()
	if editing then
		return
	end
	const playerGui = localPlayer:FindFirstChild("PlayerGui")
	const template = barTemplate()
	const parts = partsTemplate()
	if playerGui == nil or template == nil or parts == nil then
		return
	end

	Elements.releaseRows()
	const found = Elements.resolveAll()
	if #found == 0 then
		return
	end

	for _, entry in found do
		Elements.rememberHome(entry.element)
	end

	editing = true
	const trove = Trove.new()
	const before = readCurrent()

	const layers = buildLayers(playerGui, trove, parts)
	const enforce = isolate(
		trove,
		found,
		{ [layers.overlay] = true, [layers.grips] = true, [layers.panel] = true }
	)

	lockDown(trove)

	local showUndo: (boolean) -> () = function(_shown: boolean) end
	local showReset: (boolean) -> () = function(_shown: boolean) end

	local pickedEntry: Resolved? = nil
	const history = newUndo(function(shown)
		showUndo(shown)
	end)

	const placers, clearPick = attachHandles(
		trove,
		found,
		buildBounds(layers.overlay),
		layers.grips,
		parts.handle,
		buildGuides(layers.grips, parts),
		function(entry: Resolved?)
			pickedEntry = entry
			showReset(entry ~= nil)
			history.picked(entry)
		end,
		history.moved
	)

	bindScrim(trove, layers.scrim, clearPick)

	const function close(): ()
		editing = false
		discard = nil
		trove:Destroy()
	end

	const function cancel(): ()
		restoreLayout(before)
		close()
	end

	const function save(): ()
		saved = readCurrent()
		Elements.save(saved)
		close()
	end

	const function resetPicked(): ()
		const entry = pickedEntry
		if entry == nil then
			return
		end
		const was = entryOf(entry.element)
		Elements.reset(entry.element)
		if was ~= nil then
			history.record(entry, was)
		end
	end

	discard = cancel
	local footer: GuiObject
	showUndo, showReset, footer =
		buildPanel(layers.panel, template, history.undo, resetPicked, cancel, save)
	trove:Add(RunService.Heartbeat:Connect(function()
		enforce()
		for _, place in placers do
			place()
		end
		placePanel(footer, found)
	end))
end

function EditUILayoutController.isEditing(): boolean
	return editing
end

function EditUILayoutController.reset(): ()
	for _, entry in Elements.resolveAll() do
		Elements.reset(entry.element)
	end
	const kept: Elements.Layout = {}
	for key, entry in saved do
		if not Elements.isThisDevice(key) then
			kept[key] = entry
		end
	end
	saved = kept
	Elements.save(kept)
end

--[=[
	Keeps the layout on screen. Roblox rebuilds its jump button whenever the
	touch controls change, dropping what was set on it, so arrivals reapply it.
]=]
function EditUILayoutController.startAsync(): ()
	const playerGui = localPlayer:WaitForChild("PlayerGui", 10)
	if playerGui == nil then
		return
	end

	reapplyAfterLayout()

	playerGui.DescendantAdded:Connect(function(descendant)
		if
			descendant.Name == "JumpButton"
			or descendant.Name == "AllJumpsMobileFrame"
			or descendant.Name == "ShiftLockButton"
			or descendant.Name == "DPadFrame"
		then
			reapplyAfterLayout()
		end
	end)

	const cameraTrove = Trove.new()
	const function watchViewport(): ()
		cameraTrove:Clean()
		const camera = Workspace.CurrentCamera
		if camera == nil then
			return
		end
		cameraTrove:Add(camera:GetPropertyChangedSignal("ViewportSize"):Connect(reapplyAfterLayout))
		reapplyAfterLayout()
	end

	watchViewport()
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchViewport)

	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		if editing then
			return
		end
		for _, found in Elements.resolveAll() do
			Elements.reset(found.element)
		end
		reapplyAfterLayout()
	end)
end

return EditUILayoutController
