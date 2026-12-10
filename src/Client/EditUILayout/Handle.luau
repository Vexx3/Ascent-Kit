const Elements = require("@Client/EditUILayout/Elements")
const Instances = require("@Shared/Instances")
const Snap = require("@Client/EditUILayout/Snap")
const Tags = require("@Shared/Tags")
const VisualsConfig = require("@Config/Visuals")

export type Parts = {
	grip: Frame,
	outline: UIStroke,
}

const Handle = {}

const LOOK = VisualsConfig.layoutEditor
const OUTLINE_COLOR = if LOOK ~= nil then LOOK.outline else Color3.fromRGB(130, 180, 255)
const MATCH_COLOR = if LOOK ~= nil then LOOK.guide else Color3.fromRGB(255, 205, 90)
const IDLE_OUTLINE_TRANSPARENCY = 0.55

const GRIP_FILL = if LOOK ~= nil then LOOK.background else Color3.fromRGB(24, 26, 30)
const GRIP_OFFSET = 11
const RESIZE_TRAVEL = 180
-- How close a size has to come to another control's before it takes it.
const SCALE_SNAP = 0.04

Handle.EDGE_MARGIN = Elements.EDGE_MARGIN

const EDIT_TAG = Tags.layoutEdit

const function scriptedDrag(
	host: GuiObject,
	name: string,
	begin: (Vector2) -> boolean,
	move: (Vector2) -> (),
	finish: () -> ()
): ()
	const detector = Instance.new("UIDragDetector")
	detector.Name = name
	detector.DragStyle = Enum.UIDragDetectorDragStyle.Scriptable
	detector.Parent = host

	local started = false

	detector.DragStart:Connect(function()
		started = false
	end)

	detector.DragEnd:Connect(function()
		started = false
		finish()
	end)

	detector:SetDragStyleFunction(function(inputPosition: Vector2)
		if started then
			move(inputPosition)
		else
			started = begin(inputPosition)
		end
		return nil
	end)
end

const function makeShield(layer: ScreenGui): Frame
	const shield = Instance.new("Frame")
	shield.Name = EDIT_TAG .. "Shield"
	-- A frame ignores presses unless told not to, and a detector on something
	-- that never sees one never fires.
	shield.Active = true
	shield.BackgroundTransparency = 1
	shield.ZIndex = 1
	shield.Parent = layer
	return shield
end

const function makeGrip(layer: ScreenGui, template: Frame): Frame
	const grip = template:Clone()
	grip.Name = EDIT_TAG .. "Grip"
	grip.Active = true
	grip.Visible = false
	const ring = grip:FindFirstChild("Ring")
	if ring ~= nil and ring:IsA("GuiObject") then
		ring.BackgroundColor3 = GRIP_FILL
		if const ringStroke = ring:FindFirstChildOfClass("UIStroke") then
			ringStroke.Color = OUTLINE_COLOR
		end
	end
	grip.Parent = layer
	return grip
end

const function keepOver(
	element: GuiObject,
	shield: Frame,
	grip: Frame,
	layer: ScreenGui,
	isSelected: () -> boolean
): () -> ()
	return function()
		const screen = layer.AbsoluteSize
		const half = grip.Size.X.Offset / 2
		const low = element.AbsolutePosition
		const size = element.AbsoluteSize
		const high = low + size

		const corners = {
			Vector2.new(high.X + GRIP_OFFSET, high.Y + GRIP_OFFSET),
			Vector2.new(high.X + GRIP_OFFSET, low.Y - GRIP_OFFSET),
			Vector2.new(low.X - GRIP_OFFSET, high.Y + GRIP_OFFSET),
			Vector2.new(low.X - GRIP_OFFSET, low.Y - GRIP_OFFSET),
		}

		local chosen = corners[1]
		for _, candidate in corners do
			if
				candidate.X >= half
				and candidate.Y >= half
				and candidate.X <= screen.X - half
				and candidate.Y <= screen.Y - half
			then
				chosen = candidate
				break
			end
		end

		const visible = element.Visible and size.X > 0
		grip.Position = UDim2.fromOffset(
			math.clamp(chosen.X, half, math.max(screen.X - half, half)),
			math.clamp(chosen.Y, half, math.max(screen.Y - half, half))
		)
		grip.Visible = visible and isSelected()
		shield.Position = UDim2.fromOffset(low.X, low.Y)
		shield.Size = UDim2.fromOffset(size.X, size.Y)
		shield.Visible = visible
	end
end

const function bindMove(
	element: GuiObject,
	shield: Frame,
	layer: ScreenGui,
	bounds: GuiObject,
	others: () -> { Snap.Rect },
	showGuides: (number?, number?) -> (),
	onChanged: () -> ()
): ()
	const function clampInto(low: Vector2, size: Vector2): Vector2
		const area = bounds.AbsolutePosition
		const room = bounds.AbsoluteSize
		return Vector2.new(
			math.clamp(low.X, area.X, math.max(area.X + room.X - size.X, area.X)),
			math.clamp(low.Y, area.Y, math.max(area.Y + room.Y - size.Y, area.Y))
		)
	end

	local grab = Vector2.zero
	local hasMoved = false

	scriptedDrag(shield, EDIT_TAG .. "Drag", function(inputPosition: Vector2): boolean
		grab = inputPosition - element.AbsolutePosition
		return true
	end, function(inputPosition: Vector2): ()
		const screen = layer.AbsoluteSize
		if screen.X <= 0 or screen.Y <= 0 then
			return
		end

		const size = element.AbsoluteSize
		const wanted = clampInto(inputPosition - grab, size)
		const settled, guideX, guideY =
			Snap.resolve({ position = wanted, size = size }, others(), screen, Handle.EDGE_MARGIN)
		showGuides(guideX, guideY)

		const moved = clampInto(settled, size) - element.AbsolutePosition
		const offset = moved / Instances.offsetScale(element.Parent)
		element.Position = element.Position + UDim2.fromOffset(offset.X, offset.Y)
		-- A whole pixel: a press reports a drag frame before the finger moves.
		if math.abs(moved.X) >= 1 or math.abs(moved.Y) >= 1 then
			hasMoved = true
		end
	end, function(): ()
		showGuides(nil, nil)
		if hasMoved then
			hasMoved = false
			onChanged()
		end
	end)
end

const function snapScale(wanted: number, peers: { number }): (number, number?)
	local best: number? = nil
	for _, peer in peers do
		if
			math.abs(peer - wanted) <= SCALE_SNAP
			and (best == nil or math.abs(peer - wanted) < math.abs(best - wanted))
		then
			best = peer
		end
	end
	return best or wanted, best
end

const function bindResize(
	element: GuiObject,
	grip: Frame,
	peerScales: () -> { number },
	showMatch: (number?) -> (),
	onChanged: () -> ()
): ()
	const scale = Elements.scaleOf(element)
	local resized = false

	local startScale = scale.Scale
	local startInput = Vector2.zero
	local outward = Vector2.new(1, 0)
	local startCentre = Vector2.new(0.5, 0.5)

	scriptedDrag(grip, EDIT_TAG .. "Resize", function(inputPosition: Vector2): boolean
		if Elements.viewport() == nil then
			return false
		end

		startScale = scale.Scale
		startCentre = Elements.centreOf(element)
		startInput = inputPosition

		const away = inputPosition - (element.AbsolutePosition + (element.AbsoluteSize / 2))
		outward = if away.Magnitude > 0.001 then away.Unit else Vector2.new(1, 0)

		return true
	end, function(inputPosition: Vector2): ()
		const travel = (inputPosition - startInput):Dot(outward)

		const wanted, matched = snapScale(
			math.clamp(startScale + travel / RESIZE_TRAVEL, Elements.MIN_SCALE, Elements.MAX_SCALE),
			peerScales()
		)
		Elements.apply(element, {
			x = startCentre.X,
			y = startCentre.Y,
			scale = wanted,
		})
		showMatch(matched)
		if math.abs(wanted - startScale) >= 0.01 then
			resized = true
		end
	end, function(): ()
		showMatch(nil)
		if resized then
			resized = false
			onChanged()
		end
	end)
end

function Handle.attach(
	element: GuiObject,
	bounds: GuiObject,
	gripLayer: ScreenGui,
	parts: Parts,
	others: () -> { Snap.Rect },
	peerScales: () -> { number },
	showMatch: (number?) -> (),
	showGuides: (number?, number?) -> (),
	onPicked: () -> (),
	onChanged: () -> ()
): (() -> (), () -> (), (boolean) -> (), (boolean) -> ())
	const wasInteractable = element.Interactable
	element.Interactable = false

	const outline = parts.outline:Clone()
	outline.Name = EDIT_TAG .. "Outline"
	outline.Color = OUTLINE_COLOR
	outline.Parent = element

	const shield = makeShield(gripLayer)
	const grip = makeGrip(gripLayer, parts.grip)

	local selected = false
	const function setSelected(wanted: boolean): ()
		selected = wanted
		outline.Transparency = if wanted then 0 else IDLE_OUTLINE_TRANSPARENCY
	end
	setSelected(false)

	const function setMatched(matched: boolean): ()
		outline.Color = if matched then MATCH_COLOR else OUTLINE_COLOR
	end

	shield.InputBegan:Connect(function(input: InputObject): ()
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			onPicked()
		end
	end)

	const follow = keepOver(element, shield, grip, gripLayer, function()
		return selected
	end)
	follow()

	bindMove(element, shield, gripLayer, bounds, others, showGuides, onChanged)
	bindResize(element, grip, peerScales, showMatch, onChanged)

	const function detach(): ()
		element.Interactable = wasInteractable
		outline:Destroy()
		shield:Destroy()
		grip:Destroy()
	end

	return follow, detach, setSelected, setMatched
end

return Handle
