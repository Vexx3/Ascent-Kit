const Players = game:GetService("Players")
const Workspace = game:GetService("Workspace")

const BlinkClient = require("@SharedNetwork/BlinkClient")
const InputActions = require("@Client/Settings/InputActions")
const Instances = require("@Shared/Instances")
const Screens = require("@Client/UI/Screens")

const localPlayer = Players.LocalPlayer

const Elements = {}

export type Entry = BlinkClient.UILayoutEntry
export type Layout = { [string]: Entry }

Elements.MIN_SCALE = 0.5
Elements.MAX_SCALE = 2
Elements.EDGE_MARGIN = 8

const SCALE_NAME = "AscentLayoutScale"
const HOME_ATTRIBUTE = "AscentLayoutHome"
const POINTER_PREFIX = "PC."

type Definition = {
	key: string,
	gui: string,
	path: { string },
	pick: (({ Instance }) -> GuiObject?)?,
	keyboardOnly: boolean?,
	touchOnly: boolean?,
	reveal: { string }?,
}

const function pickMovementPad(candidates: { Instance }): GuiObject?
	local first: GuiObject? = nil
	for _, candidate in candidates do
		if candidate:IsA("GuiObject") and candidate.Name == "DPadFrame" then
			if candidate.Visible then
				return candidate
			end
			if first == nil then
				first = candidate
			end
		end
	end
	return first
end

const DEFINITIONS: { Definition } = {
	{
		key = "Menu",
		gui = "HUD",
		path = { "ButtonsHolder" },
		reveal = { "AJMenuButton" },
	},
	{ key = "Restart", gui = "HUD", path = { "RestartButton" }, touchOnly = true },
	{ key = "Jump", gui = "TouchGui", path = { "TouchControlFrame", "JumpButton" } },
	{ key = "Movement", gui = "TouchGui", path = { "TouchControlFrame" }, pick = pickMovementPad },
	{ key = "ShiftLock", gui = "MobileShiftLock", path = { "ShiftLockButton" } },
	{ key = "Music", gui = "LegacyMusicGui", path = { "Button" } },
	{ key = "Emotes", gui = "HUD", path = { "EmoteFrame" } },
	{ key = "Alignment", gui = "HUD", path = { "AlignmentFrame" }, touchOnly = true },
	{ key = "AllJumpsPlace", gui = "HUD", path = { "AllJumpsMobileFrame", "AJCreate" } },
	{ key = "AllJumpsRemove", gui = "HUD", path = { "AllJumpsMobileFrame", "AJDelete" } },
	{ key = "AllJumpsTeleport", gui = "HUD", path = { "AllJumpsMobileFrame", "AJTeleport" } },
	{ key = "KeyOverlay", gui = "HUD", path = { "KeyOverlay" }, keyboardOnly = true },
}

--- The control, or nil when it does not exist yet. Roblox rebuilds the jump
--- button with the touch controls, so none of these may be held across frames.
const function resolve(definition: Definition): GuiObject?
	const playerGui = localPlayer:FindFirstChild("PlayerGui")
	if playerGui == nil then
		return nil
	end

	local node: Instance? = playerGui:FindFirstChild(definition.gui)
	for _, name in definition.path do
		if node == nil then
			return nil
		end
		node = node:FindFirstChild(name)
	end
	if node == nil then
		return nil
	end

	const pick = definition.pick
	if pick ~= nil then
		return pick(node:GetChildren())
	end

	if node:IsA("GuiObject") then
		return node
	end
	return nil
end

function Elements.scaleOf(element: GuiObject): UIScale
	-- Whatever already scales this control, whoever put it there. A GuiObject
	-- honours one UIScale and ignores the rest, which is why the jump button
	-- could be dragged but never resized.
	if const existing = element:FindFirstChildWhichIsA("UIScale") then
		const ours = element:FindFirstChild(SCALE_NAME)
		if ours ~= nil and ours ~= existing then
			ours:Destroy()
		end
		return existing
	end

	const scale = Instance.new("UIScale")
	scale.Name = SCALE_NAME
	scale.Parent = element
	return scale
end

--[=[
	The screen to measure against, or nil before there is one: a camera reports
	1x1 until the first frame, and a minimised window keeps reporting it.
]=]
function Elements.viewport(): Vector2?
	const camera = Workspace.CurrentCamera
	if camera == nil then
		return nil
	end
	const size = camera.ViewportSize
	if size.X <= 1 or size.Y <= 1 then
		return nil
	end
	return size
end

function Elements.scaleValue(element: GuiObject): number
	return if const existing = element:FindFirstChildWhichIsA("UIScale") then existing.Scale else 1
end

function Elements.centreOf(element: GuiObject): Vector2
	const size = Elements.viewport()
	if size == nil then
		return Vector2.new(0.5, 0.5)
	end

	const centre = element.AbsolutePosition + (element.AbsoluteSize / 2)
	return centre / size
end

function Elements.isMeasurable(element: GuiObject): boolean
	return element.AbsoluteSize.X > 0 and element.AbsoluteSize.Y > 0
end

--- The Position the control was built with, taken before it is first moved. In
--- an attribute, because Roblox rebuilds the jump button and a table would hold
--- a reference to something gone.
function Elements.rememberHome(element: GuiObject): UDim2
	const saved = element:GetAttribute(HOME_ATTRIBUTE)
	if typeof(saved) == "UDim2" then
		return saved
	end
	element:SetAttribute(HOME_ATTRIBUTE, element.Position)
	return element.Position
end

function Elements.reset(element: GuiObject): ()
	element.Position = Elements.rememberHome(element)
	Elements.scaleOf(element).Scale = 1
end

function Elements.apply(element: GuiObject, entry: Entry): ()
	Elements.scaleOf(element).Scale =
		math.clamp(entry.scale, Elements.MIN_SCALE, Elements.MAX_SCALE)
	Elements.rememberHome(element)

	const size = Elements.viewport()
	if size == nil or not Elements.isMeasurable(element) then
		return
	end

	const half = element.AbsoluteSize / 2
	const low = half + Vector2.one * Elements.EDGE_MARGIN
	const high = size - low
	const target = Vector2.new(
		math.clamp(entry.x * size.X, low.X, math.max(high.X, low.X)),
		math.clamp(entry.y * size.Y, low.Y, math.max(high.Y, low.Y))
	)
	const current = element.AbsolutePosition + half
	const delta = (target - current) / Instances.offsetScale(element.Parent)

	element.Position = element.Position + UDim2.fromOffset(delta.X, delta.Y)
end

const ROWS: { { frame: string, keys: { string } } } = {
	{
		frame = "AllJumpsMobileFrame",
		keys = { "AllJumpsPlace", "AllJumpsRemove", "AllJumpsTeleport" },
	},
}

const function releaseRow(frameName: string): ()
	const hud = Screens.find("HUD")
	const frame = if hud ~= nil then hud:FindFirstChild(frameName, true) else nil
	if frame == nil or not frame:IsA("GuiObject") then
		return
	end

	const layout = frame:FindFirstChildWhichIsA("UIListLayout")
	if layout == nil then
		return
	end

	-- Measured while the row is still arranging: read back after dropping it, the
	-- numbers describe a row that no longer exists.
	const pinned: { [GuiObject]: Vector2 } = {}
	for _, child in frame:GetChildren() do
		if child:IsA("GuiObject") and Elements.isMeasurable(child) then
			const offset = child.AbsolutePosition - frame.AbsolutePosition
			pinned[child] = offset + (child.AnchorPoint * child.AbsoluteSize)
		end
	end

	if next(pinned) == nil then
		return
	end

	-- Two buttons in one place means the row has not arranged them yet, since a
	-- UIListLayout never overlaps. Dropping it now stacks them all.
	const occupied: { [string]: boolean } = {}
	for _, offset in pinned do
		const spot = `{offset.X},{offset.Y}`
		if occupied[spot] then
			return
		end
		occupied[spot] = true
	end

	const frameSize = frame.AbsoluteSize
	if frameSize.X <= 0 or frameSize.Y <= 0 then
		return
	end

	layout:Destroy()
	for child, offset in pinned do
		const placed = UDim2.fromScale(offset.X / frameSize.X, offset.Y / frameSize.Y)
		child.Position = placed

		child:SetAttribute(HOME_ATTRIBUTE, placed)
	end
end

function Elements.releaseRows(): ()
	for _, row in ROWS do
		releaseRow(row.frame)
	end
end

function Elements.releaseSavedRows(saved: Layout): ()
	for _, row in ROWS do
		for _, key in row.keys do
			if saved[Elements.keyFor(key)] ~= nil then
				releaseRow(row.frame)
				break
			end
		end
	end
end

function Elements.keyFor(key: string): string
	return if InputActions.isTouch() then key else POINTER_PREFIX .. key
end

function Elements.isThisDevice(savedKey: string): boolean
	const isPointer = string.sub(savedKey, 1, #POINTER_PREFIX) == POINTER_PREFIX
	return isPointer ~= InputActions.isTouch()
end

function Elements.resolveAll(): { { key: string, element: GuiObject } }
	const found = {}
	const touch = InputActions.isTouch()
	for _, definition in DEFINITIONS do
		if (definition.keyboardOnly and touch) or (definition.touchOnly and not touch) then
			continue
		end
		const element = resolve(definition)
		if element ~= nil then
			table.insert(found, { key = definition.key, element = element })
		end
	end
	return found
end

function Elements.revealed(key: string, element: GuiObject): { GuiObject }
	const parts = {}
	for _, definition in DEFINITIONS do
		if definition.key ~= key or definition.reveal == nil then
			continue
		end
		for _, name in definition.reveal do
			const part = element:FindFirstChild(name)
			if part ~= nil and part:IsA("GuiObject") then
				table.insert(parts, part)
			end
		end
	end
	return parts
end

function Elements.save(layout: Layout): ()
	BlinkClient.UpdateUILayout.Fire(layout)
end

function Elements.fromSaved(saved: unknown): Layout
	const layout: Layout = {}
	if type(saved) ~= "table" then
		return layout
	end

	const fields = saved :: { [string]: unknown }
	if type(fields.x) ~= "table" or type(fields.y) ~= "table" or type(fields.scale) ~= "table" then
		return layout
	end
	const x = fields.x :: { [unknown]: unknown }
	const y = fields.y :: { [unknown]: unknown }
	const scale = fields.scale :: { [unknown]: unknown }

	for key, valueX in x do
		const valueY = y[key]
		const valueScale = scale[key]
		if type(key) == "string" and type(valueX) == "number" and type(valueY) == "number" then
			layout[key] = {
				x = valueX,
				y = valueY,
				scale = if type(valueScale) == "number" then valueScale else 1,
			}
		end
	end
	return layout
end

return Elements
