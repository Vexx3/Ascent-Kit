const GuiService = game:GetService("GuiService")
const MarketplaceService = game:GetService("MarketplaceService")
const Players = game:GetService("Players")
const SoundService = game:GetService("SoundService")
const TweenService = game:GetService("TweenService")
const UserInputService = game:GetService("UserInputService")

const InputActions = require("@Client/Settings/InputActions")
const Instances = require("@Shared/Instances")
const Tags = require("@Shared/Tags")
const Theme = require("@Client/UI/Theme")
const Trove = require("@Packages/trove")
const VisualsConfig = require("@Config/Visuals")

type LayerData = {
	frame: GuiObject?,
	button: GuiButton?,
}

const FRAME_OFFSET = 8
const CLOSED_SCALE = 0.96
const MENU_OPEN_TWEEN =
	TweenInfo.new(VisualsConfig.timing.menuOpen, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
const MENU_CLOSE_TWEEN =
	TweenInfo.new(VisualsConfig.timing.menuClose, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
const FRAME_OPEN_TWEEN =
	TweenInfo.new(VisualsConfig.timing.menuClose, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
const SOUND_FOLDER = "Menu"

const function sound(name: string): Sound?
	const folder = SoundService:FindFirstChild(SOUND_FOLDER)
	const found = if folder ~= nil then folder:FindFirstChild(name) else nil
	return if found ~= nil and found:IsA("Sound") then found else nil
end

const function replay(target: Sound?): ()
	if target ~= nil then
		target.TimePosition = 0
		target:Play()
	end
end

const mainLayer: LayerData = { frame = nil, button = nil }
const subLayers: { [Instance]: LayerData? } = {}
const activeTweens: { [Instance]: Tween? } = {}
const originalPositions: { [GuiObject]: UDim2? } = {}
const visibilityTargets: { [GuiObject]: boolean? } = {}
local inputConnection: RBXScriptConnection?
local purchaseConnection: RBXScriptConnection?
local previousSelection: GuiObject?
local usingGamepad = false

const MenuUI = {}

const function isVisibleInHierarchy(guiObject: GuiObject): boolean
	local current: Instance? = guiObject
	while current ~= nil do
		if current:IsA("GuiObject") and not current.Visible then
			return false
		elseif current:IsA("LayerCollector") then
			return current.Enabled
		end
		current = current.Parent
	end

	return true
end

function MenuUI.observeVisibility(
	trove: Trove.Trove,
	frame: GuiObject,
	changed: (boolean) -> ()
): ()
	local previous: boolean? = nil
	const function update(): ()
		const visible = isVisibleInHierarchy(frame)
		if visible ~= previous then
			previous = visible
			changed(visible)
		end
	end

	local ancestor: Instance? = frame
	while ancestor ~= nil do
		if ancestor:IsA("GuiObject") then
			trove:Add(ancestor:GetPropertyChangedSignal("Visible"):Connect(update))
		elseif ancestor:IsA("LayerCollector") then
			trove:Add(ancestor:GetPropertyChangedSignal("Enabled"):Connect(update))
			break
		end
		ancestor = ancestor.Parent
	end
	update()
end

const function isUsableButton(button: GuiButton): boolean
	return button.Selectable and button.Interactable and isVisibleInHierarchy(button)
end

const function findFirstButton(root: GuiObject): GuiButton?
	const buttons: { GuiButton } = {}
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("GuiButton") and isUsableButton(descendant) then
			table.insert(buttons, descendant)
		end
	end

	table.sort(buttons, function(left: GuiButton, right: GuiButton): boolean
		if left.LayoutOrder ~= right.LayoutOrder then
			return left.LayoutOrder < right.LayoutOrder
		end
		if left.AbsolutePosition.Y ~= right.AbsolutePosition.Y then
			return left.AbsolutePosition.Y < right.AbsolutePosition.Y
		end
		if left.AbsolutePosition.X ~= right.AbsolutePosition.X then
			return left.AbsolutePosition.X < right.AbsolutePosition.X
		end
		return left.Name < right.Name
	end)

	return buttons[1]
end

const function focusFirstButton(root: GuiObject): ()
	if not usingGamepad then
		return
	end

	task.defer(function()
		if root.Parent ~= nil and isVisibleInHierarchy(root) then
			GuiService.SelectedObject = findFirstButton(root)
		end
	end)
end

const function cancelTween(instance: Instance): ()
	const tween = activeTweens[instance]
	if tween == nil then
		return
	end

	activeTweens[instance] = nil
	tween:Cancel()
end

const function playTween(
	instance: Instance,
	tweenInfo: TweenInfo,
	properties: { [string]: unknown },
	onComplete: (() -> ())?
): ()
	cancelTween(instance)

	const tween = TweenService:Create(instance, tweenInfo, properties)
	activeTweens[instance] = tween
	tween.Completed:Once(function(playbackState)
		if activeTweens[instance] ~= tween then
			return
		end

		activeTweens[instance] = nil
		if playbackState == Enum.PlaybackState.Completed and onComplete ~= nil then
			onComplete()
		end
	end)
	tween:Play()
end

const function getOriginalPosition(frame: GuiObject): UDim2
	const cached = originalPositions[frame]
	if cached ~= nil then
		return cached
	end

	const original = frame.Position
	originalPositions[frame] = original
	return original
end

const function offsetPosition(position: UDim2): UDim2
	return position + UDim2.fromOffset(0, FRAME_OFFSET)
end

const function hideImmediately(frame: GuiObject): ()
	cancelTween(frame)
	frame.Position = getOriginalPosition(frame)
	frame.Visible = false
end

const function animateFrameOpen(frame: GuiObject): ()
	const original = getOriginalPosition(frame)
	if Theme.reducedMotion() then
		cancelTween(frame)
		frame.Position = original
		frame.Visible = true
		return
	end
	if not frame.Visible then
		frame.Position = offsetPosition(original)
		frame.Visible = true
	end

	playTween(frame, FRAME_OPEN_TWEEN, { Position = original }, nil)
end

const function layerFor(targetFrame: GuiObject, isSubMenu: boolean): LayerData
	const holder = targetFrame.Parent
	if not isSubMenu or holder == nil then
		return mainLayer
	end
	const existing = subLayers[holder]
	if existing ~= nil then
		return existing
	end
	const layer: LayerData = {}
	subLayers[holder] = layer
	return layer
end

function MenuUI.start(): ()
	if inputConnection ~= nil then
		return
	end

	usingGamepad = InputActions.isGamepad(UserInputService:GetLastInputType())
	inputConnection = UserInputService.LastInputTypeChanged:Connect(function(inputType)
		usingGamepad = InputActions.isGamepad(inputType)
	end)

	purchaseConnection = MarketplaceService.PromptGamePassPurchaseFinished:Connect(
		function(player, _, purchased)
			if purchased and player == Players.LocalPlayer then
				replay(sound("Purchase"))
			end
		end
	)
end

function MenuUI.playClick(): ()
	replay(sound("Click"))
end

function MenuUI.playHover(): ()
	replay(sound("Hover"))
end

function MenuUI.playTab(): ()
	replay(sound("Tab") or sound("Click"))
end

function MenuUI.playNotification(): ()
	replay(sound("Notification"))
end

function MenuUI.playAward(): ()
	replay(sound("Award") or sound("Notification"))
end

function MenuUI.playPurchase(): ()
	replay(sound("Purchase") or sound("Notification"))
end

function MenuUI.playError(): ()
	replay(sound("Error") or sound("Notification"))
end

function MenuUI.playVictory(): ()
	replay(sound("Victory"))
end

function MenuUI.playDeath(): ()
	replay(sound("Death"))
end

function MenuUI.setVisible(frame: GuiObject, visible: boolean): ()
	local currentTarget = visibilityTargets[frame]
	if currentTarget == nil then
		currentTarget = frame.Visible
	end
	if currentTarget == visible and (activeTweens[frame] ~= nil or frame.Visible == visible) then
		return
	end

	visibilityTargets[frame] = visible
	const original = getOriginalPosition(frame)
	const scale = frame:FindFirstChildOfClass("UIScale")

	if visible then
		if usingGamepad then
			previousSelection = GuiService.SelectedObject
		end
		if Theme.reducedMotion() then
			cancelTween(frame)
			frame.Position = original
			frame.Visible = true
			if scale ~= nil then
				cancelTween(scale)
				scale.Scale = 1
			end
		else
			if not frame.Visible then
				frame.Position = offsetPosition(original)
				if scale ~= nil then
					scale.Scale = CLOSED_SCALE
				end
				frame.Visible = true
			end
			playTween(frame, MENU_OPEN_TWEEN, { Position = original }, nil)
			if scale ~= nil then
				playTween(scale, MENU_OPEN_TWEEN, { Scale = 1 }, nil)
			end
		end
		focusFirstButton(mainLayer.frame or frame)
		return
	end

	if not frame.Visible then
		frame.Position = original
		return
	end

	if GuiService.SelectedObject ~= nil and GuiService.SelectedObject:IsDescendantOf(frame) then
		GuiService.SelectedObject = nil
	end
	if Theme.reducedMotion() then
		hideImmediately(frame)
	else
		playTween(frame, MENU_CLOSE_TWEEN, { Position = offsetPosition(original) }, function()
			if visibilityTargets[frame] == false then
				frame.Visible = false
				frame.Position = original
			end
		end)
		if scale ~= nil then
			playTween(scale, MENU_CLOSE_TWEEN, { Scale = CLOSED_SCALE }, nil)
		end
	end

	if usingGamepad and previousSelection ~= nil and previousSelection.Parent ~= nil then
		GuiService.SelectedObject = previousSelection
	end
	previousSelection = nil
end

function MenuUI.closeMenuOf(page: Instance?): ()
	const main = if page ~= nil then page:FindFirstAncestor("Main") else nil
	if main ~= nil and main:IsA("GuiObject") then
		MenuUI.setVisible(main, false)
	end
end

function MenuUI.toggle(frame: GuiObject): boolean
	const target = visibilityTargets[frame]
	const visible = if target == nil then frame.Visible else target
	MenuUI.setVisible(frame, not visible)
	return not visible
end

function MenuUI.selectFrame(targetFrame: GuiObject, targetButton: GuiButton, isSubMenu: boolean): ()
	const layer = layerFor(targetFrame, isSubMenu)
	const previousButton = layer.button
	if previousButton ~= nil and previousButton ~= targetButton then
		Instances.setTag(previousButton, Tags.selected, false)
	end
	layer.button = targetButton
	Instances.setTag(targetButton, Tags.selected, true)

	if layer.frame ~= nil and layer.frame ~= targetFrame then
		hideImmediately(layer.frame)
	end
	if layer.frame ~= targetFrame or not targetFrame.Visible then
		animateFrameOpen(targetFrame)
	end
	layer.frame = targetFrame
	focusFirstButton(targetFrame)
end

function MenuUI.openFrame(targetFrame: GuiObject, targetButton: GuiButton, isSubMenu: boolean): ()
	MenuUI.playTab()
	MenuUI.selectFrame(targetFrame, targetButton, isSubMenu)
end

function MenuUI.destroy(): ()
	if inputConnection ~= nil then
		inputConnection:Disconnect()
		inputConnection = nil
	end
	if purchaseConnection ~= nil then
		purchaseConnection:Disconnect()
		purchaseConnection = nil
	end

	for instance, tween in activeTweens do
		activeTweens[instance] = nil
		if tween ~= nil then
			tween:Cancel()
		end
	end
	for frame, original in originalPositions do
		if original ~= nil then
			frame.Position = original
		end
	end
	for _, layer in subLayers do
		if layer.button ~= nil then
			Instances.setTag(layer.button, Tags.selected, false)
		end
	end
	if mainLayer.button ~= nil then
		Instances.setTag(mainLayer.button, Tags.selected, false)
	end
	mainLayer.frame = nil
	mainLayer.button = nil

	table.clear(subLayers)
	table.clear(originalPositions)
	table.clear(visibilityTargets)
	previousSelection = nil
end

return MenuUI
