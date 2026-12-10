const CollectionService = game:GetService("CollectionService")
const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const RunService = game:GetService("RunService")
const TweenService = game:GetService("TweenService")
const UserInputService = game:GetService("UserInputService")

const EditUILayoutController = require("@Client/EditUILayout/EditUILayoutController")
const Tags = require("@Shared/Tags")
const Trove = require("@Packages/trove")
const VisualsConfig = require("@Config/Visuals")

type Target = { gui: string, path: { string } }

type Transparencies = { [string]: number }

--[=[
	One property as authored: the value faded from, and whether a stylesheet
	gave it. A styled one goes back to the sheet once shown rather than being
	pinned at that value, or it would stop following `:Hover`.
]=]
type Original = { value: number, styled: boolean }

type Faded = {
	shown: number,
	revealUntil: number,
	originals: { [Instance]: { [string]: Original } },
	trove: Trove.Trove,
}

const TARGETS: { Target } = {
	{ gui = "HUD", path = { "ButtonsHolder", "MenuButton" } },
	{ gui = "HUD", path = { "ButtonsHolder", "SpectateButton" } },
	{ gui = "HUD", path = { "ButtonsHolder", "AJMenuButton" } },
	{ gui = "LegacyMusicGui", path = { "Button" } },
}

const PLAIN = { "BackgroundTransparency" }
const TEXT = { "BackgroundTransparency", "TextTransparency", "TextStrokeTransparency" }
const IMAGE = { "BackgroundTransparency", "ImageTransparency" }
const OVERLAY = { "Transparency" }

const FADE_IN = VisualsConfig.timing.hideUIFadeIn or 0.15
const FADE_OUT = VisualsConfig.timing.hideUIFadeOut or 0.4
const LINGER = VisualsConfig.timing.hideUILinger or 0.6
const TAP_LINGER = VisualsConfig.timing.hideUITapLinger or 3
const MARGIN = Vector2.new(16, 16)

const localPlayer = Players.LocalPlayer

local enabled = false
const faded: { [GuiObject]: Faded? } = {}
const tagged: { [GuiObject]: boolean? } = {}
local pointer: Vector2? = nil
local running: Trove.Trove? = nil

const HideUI = {}

const function propertiesOf(instance: Instance): { string }?
	if instance:IsA("UIStroke") or instance:IsA("UIShadow") then
		return OVERLAY
	elseif instance:IsA("TextLabel") or instance:IsA("TextButton") or instance:IsA("TextBox") then
		return TEXT
	elseif
		instance:IsA("ImageLabel")
		or instance:IsA("ImageButton")
		or instance:IsA("ViewportFrame")
	then
		return IMAGE
	elseif instance:IsA("GuiObject") then
		return PLAIN
	end
	return nil
end

const function capture(record: Faded, instance: Instance): ()
	const properties = propertiesOf(instance)
	if properties == nil then
		return
	end
	const original: { [string]: Original } = {}
	for _, property in properties do
		original[property] = {
			value = instance:GetStyled(property) :: number,
			styled = not instance:IsPropertyModified(property),
		}
	end
	record.originals[instance] = original
end

const function write(record: Faded): ()
	const shown =
		TweenService:GetValue(record.shown, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	for instance, original in record.originals do
		const target = (instance :: unknown) :: Transparencies
		for property, entry in original do
			if shown >= 1 and entry.styled then
				instance:ResetPropertyToDefault(property)
			else
				target[property] = math.lerp(1, entry.value, shown)
			end
		end
	end
end

const function track(root: GuiObject): Faded
	const record: Faded = { shown = 1, revealUntil = 0, originals = {}, trove = Trove.new() }
	capture(record, root)
	for _, descendant in root:GetDescendants() do
		capture(record, descendant)
	end
	record.trove:Add(root.DescendantAdded:Connect(function(descendant)
		capture(record, descendant)
		write(record)
	end))
	record.trove:Add(root.DescendantRemoving:Connect(function(descendant)
		record.originals[descendant] = nil
	end))
	return record
end

const function forget(root: GuiObject): ()
	const record = faded[root]
	if record == nil then
		return
	end
	faded[root] = nil
	record.shown = 1
	write(record)
	record.trove:Destroy()
end

const function resolve(): { GuiObject }
	const found: { GuiObject } = {}
	const playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if playerGui == nil then
		return found
	end

	for _, target in TARGETS do
		local node: Instance? = playerGui:FindFirstChild(target.gui)
		for _, name in target.path do
			if node == nil then
				break
			end
			node = node:FindFirstChild(name)
		end
		if node ~= nil and node:IsA("GuiObject") then
			table.insert(found, node)
		end
	end
	for element in tagged do
		if element:IsDescendantOf(playerGui) and table.find(found, element) == nil then
			table.insert(found, element)
		end
	end

	const roots: { GuiObject } = {}
	for _, element in found do
		local nested = false
		for _, other in found do
			if other ~= element and element:IsDescendantOf(other) then
				nested = true
				break
			end
		end
		if not nested then
			table.insert(roots, element)
		end
	end
	return roots
end

const function isNear(element: GuiObject, point: Vector2): boolean
	const topLeft = element.AbsolutePosition - MARGIN
	const bottomRight = element.AbsolutePosition + element.AbsoluteSize + MARGIN
	return point.X >= topLeft.X
		and point.X <= bottomRight.X
		and point.Y >= topLeft.Y
		and point.Y <= bottomRight.Y
end

const function isOver(root: GuiObject, record: Faded, point: Vector2): boolean
	if not root.Visible then
		return false
	end
	for instance in record.originals do
		if instance:IsA("GuiObject") and instance.Visible and isNear(instance, point) then
			return true
		end
	end
	return false
end

const function stop(): ()
	const trove = running
	if trove == nil then
		return
	end
	running = nil
	trove:Destroy()
end

const function refreshTargets(now: number): ()
	const selected = GuiService.SelectedObject

	const present: { [GuiObject]: boolean } = {}
	for _, root in resolve() do
		present[root] = true
		if enabled and faded[root] == nil then
			faded[root] = track(root)
		end
	end

	for root, record in faded do
		if present[root] ~= true then
			forget(root)
			continue
		end

		const point = pointer
		const pointedAt = point ~= nil and isOver(root, record, point)
		const selectedIn = selected ~= nil and (selected == root or selected:IsDescendantOf(root))
		if pointedAt or selectedIn then
			record.revealUntil = math.max(record.revealUntil, now + LINGER)
		end
	end
end

local nextRefresh = 0

const function step(deltaTime: number): ()
	const now = os.clock()
	if now >= nextRefresh then
		nextRefresh = now + 0.1
		refreshTargets(now)
	end
	const editing = EditUILayoutController.isEditing()
	for root, record in faded do
		const wanted = if not enabled or editing or now < record.revealUntil then 1 else 0
		if record.shown == wanted then
			if not enabled then
				forget(root)
			end
			continue
		end
		const duration = if wanted > record.shown then FADE_IN else FADE_OUT
		record.shown =
			math.clamp(record.shown + math.sign(wanted - record.shown) * deltaTime / duration, 0, 1)
		write(record)
	end

	if not enabled and next(faded) == nil then
		stop()
	end
end

const function start(): ()
	if running ~= nil then
		return
	end
	const trove = Trove.new()
	running = trove
	nextRefresh = 0

	for _, instance in CollectionService:GetTagged(Tags.hideUI) do
		if instance:IsA("GuiObject") then
			tagged[instance] = true
		end
	end
	trove:Add(CollectionService:GetInstanceAddedSignal(Tags.hideUI):Connect(function(instance)
		if instance:IsA("GuiObject") then
			tagged[instance] = true
		end
	end))
	trove:Add(CollectionService:GetInstanceRemovedSignal(Tags.hideUI):Connect(function(instance)
		if instance:IsA("GuiObject") then
			tagged[instance] = nil
		end
	end))

	trove:Add(UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			pointer = Vector2.new(input.Position.X, input.Position.Y)
		end
	end))
	trove:Add(UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		pointer = nil
		const point = Vector2.new(input.Position.X, input.Position.Y)
		const now = os.clock()
		for root, record in faded do
			if isOver(root, record, point) then
				record.revealUntil = now + TAP_LINGER
			end
		end
	end))

	trove:Add(RunService.Heartbeat:Connect(step))
	trove:Add(function()
		table.clear(tagged)
		pointer = nil
	end)
end

function HideUI.setEnabled(on: boolean): ()
	enabled = on
	if on then
		start()
	end
end

function HideUI.destroy(): ()
	enabled = false
	for root in faded do
		forget(root)
	end
	stop()
end

return HideUI
