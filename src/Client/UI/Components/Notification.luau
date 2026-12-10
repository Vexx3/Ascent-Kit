const TweenService = game:GetService("TweenService")

const Instances = require("@Shared/Instances")
const MenuUI = require("@Client/UI/Components/MenuUI")
const Screens = require("@Client/UI/Screens")
const Tags = require("@Shared/Tags")
const Theme = require("@Client/UI/Theme")
const VisualsConfig = require("@Config/Visuals")
const WarnOnce = require("@Client/UI/WarnOnce")

const DEFAULT_DURATION = VisualsConfig.timing.notification
const FADE_OUT_TIME = VisualsConfig.timing.notificationFade
const MOVE_TWEEN =
	TweenInfo.new(VisualsConfig.timing.menuOpen, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
const MAX_SHOWN = 5
const STATUS_GAP = 8

type Kind = "Info" | "Award" | "Purchase" | "Error"

type Toast = {
	message: string,
	frame: Frame,
	slot: Frame,
	bar: Frame,
	barSize: UDim2,
	duration: number,
	countdown: Tween?,
}

local notificationHolder: Frame?
local notificationTemplate: Frame?
const warnOnce = WarnOnce.forPrefix("Notification:")
local nextOrder = 0
const shown: { Toast } = {}

const Notification = {}

const function keepBelowStatus(holder: Frame): ()
	const towerGui = Screens.find("TowerGUI")
	const parent = holder.Parent
	if towerGui == nil or parent == nil or not parent:IsA("GuiBase2d") then
		return
	end
	const readouts: { GuiObject } = {}
	for _, name in { "TimerPanel", "CurrentStatus", "TimerStatus" } do
		if const readout = Instances.findGuiObject(towerGui, name) then
			table.insert(readouts, readout)
		end
	end

	const authored = holder.Position
	const function place(): ()
		const scale = Instances.offsetScale(parent)
		const lift = holder.AnchorPoint.Y * holder.AbsoluteSize.Y
		local top = parent.AbsolutePosition.Y
			+ authored.Y.Scale * parent.AbsoluteSize.Y
			+ authored.Y.Offset * scale
			- lift
		if towerGui.Enabled then
			for _, readout in readouts do
				if readout.Visible and readout.AbsoluteSize.Y > 0 then
					const below = readout.AbsolutePosition.Y
						+ readout.AbsoluteSize.Y
						+ STATUS_GAP * scale
					top = math.max(top, below)
				end
			end
		end
		const offset = (top + lift - parent.AbsolutePosition.Y) / scale
		holder.Position = UDim2.new(authored.X, UDim.new(0, offset))
	end

	const connections = {
		towerGui:GetPropertyChangedSignal("Enabled"):Connect(place),
		parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(place),
	}
	for _, readout in readouts do
		table.insert(connections, readout:GetPropertyChangedSignal("AbsoluteSize"):Connect(place))
		table.insert(
			connections,
			readout:GetPropertyChangedSignal("AbsolutePosition"):Connect(place)
		)
		table.insert(connections, readout:GetPropertyChangedSignal("Visible"):Connect(place))
	end
	holder.Destroying:Once(function()
		for _, connection in connections do
			connection:Disconnect()
		end
	end)
	place()
end

const function getUi(): (Frame?, Frame?)
	if
		notificationHolder ~= nil
		and notificationHolder.Parent ~= nil
		and notificationTemplate ~= nil
	then
		return notificationHolder, notificationTemplate
	end

	const mainMenu = Screens.find("MainMenu")
	const holder = if mainMenu ~= nil then mainMenu:FindFirstChild("NotificationHolder") else nil
	const template = if holder ~= nil then holder:FindFirstChild("Notification") else nil

	if holder == nil or not holder:IsA("Frame") or template == nil or not template:IsA("Frame") then
		warnOnce(
			"missing-template",
			"MainMenu.NotificationHolder.Notification is required for notifications."
		)
		return nil, nil
	end

	template.Visible = false
	notificationHolder = holder
	notificationTemplate = template
	keepBelowStatus(holder)
	return holder, template
end

const function fadeOutAndDestroy(frame: Frame, slot: Frame): ()
	const fadeInfo = TweenInfo.new(FADE_OUT_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	const fadeTween = TweenService:Create(frame, fadeInfo, { BackgroundTransparency = 1 })

	for _, child in frame:GetDescendants() do
		if child:IsA("TextLabel") then
			TweenService:Create(
				child,
				fadeInfo,
				{ TextTransparency = 1, TextStrokeTransparency = 1, BackgroundTransparency = 1 }
			):Play()
		elseif child:IsA("Frame") then
			TweenService:Create(child, fadeInfo, { BackgroundTransparency = 1 }):Play()
		elseif child:IsA("ImageLabel") then
			TweenService:Create(child, fadeInfo, { ImageTransparency = 1 }):Play()
		elseif child:IsA("UIStroke") or child:IsA("UIShadow") then
			TweenService:Create(child, fadeInfo, { Transparency = 1 }):Play()
		end
	end

	fadeTween.Completed:Once(function()
		slot:Destroy()
	end)
	fadeTween:Play()
end

const function followSlot(slot: Frame, frame: Frame): ()
	local previousPosition = slot.AbsolutePosition
	local movement: Tween? = nil

	const function move(): ()
		const position = slot.AbsolutePosition
		const delta = (previousPosition - position) / Instances.offsetScale(slot)
		previousPosition = position
		if movement ~= nil then
			movement:Cancel()
		end
		if Theme.reducedMotion() then
			frame.Position = UDim2.fromScale(0, 0)
			return
		end
		frame.Position += UDim2.fromOffset(delta.X, delta.Y)
		const tween = TweenService:Create(frame, MOVE_TWEEN, { Position = UDim2.fromScale(0, 0) })
		movement = tween
		tween:Play()
	end

	slot:GetPropertyChangedSignal("AbsolutePosition"):Connect(move)
	slot.Destroying:Once(function()
		if movement ~= nil then
			movement:Cancel()
		end
	end)
	move()
end

const function createSlot(holder: Frame, frame: Frame): Frame
	nextOrder += 1
	const slot = Instance.new("Frame")
	slot.Name = "NotificationSlot"
	slot.BackgroundTransparency = 1
	slot.Size = frame.Size
	slot.LayoutOrder = nextOrder
	slot.Parent = holder

	frame.AnchorPoint = Vector2.zero
	frame.Position = UDim2.fromScale(0, -0.2)
	if frame.Size.Y.Scale == 0 then
		frame.Size = UDim2.new(UDim.new(1, 0), frame.Size.Y)
		frame.Parent = slot
		const function fit(): ()
			const height = frame.AbsoluteSize.Y / Instances.offsetScale(slot)
			slot.Size = UDim2.new(slot.Size.X, UDim.new(0, height))
		end
		frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
		fit()
	else
		frame.Size = UDim2.fromScale(1, 1)
		frame.Parent = slot
	end

	followSlot(slot, frame)
	return slot
end

const function playSound(kind: Kind?): ()
	if kind == "Award" then
		MenuUI.playAward()
	elseif kind == "Purchase" then
		MenuUI.playPurchase()
	elseif kind == "Error" then
		MenuUI.playError()
	else
		MenuUI.playNotification()
	end
end

const function dismiss(toast: Toast): ()
	const index = table.find(shown, toast)
	if index == nil then
		return
	end
	table.remove(shown, index)
	const countdown = toast.countdown
	toast.countdown = nil
	if countdown ~= nil then
		countdown:Cancel()
	end
	fadeOutAndDestroy(toast.frame, toast.slot)
end

const function startCountdown(toast: Toast): ()
	if toast.countdown ~= nil then
		toast.countdown:Cancel()
	end
	const barSize = toast.barSize
	toast.bar.Size = barSize
	const tween = TweenService:Create(
		toast.bar,
		TweenInfo.new(toast.duration, Enum.EasingStyle.Linear),
		{ Size = UDim2.new(UDim.new(), barSize.Y) }
	)
	toast.countdown = tween
	tween.Completed:Once(function(playbackState)
		if playbackState == Enum.PlaybackState.Completed then
			toast.countdown = nil
			dismiss(toast)
		end
	end)
	tween:Play()
end

function Notification.show(message: string, duration: number?, kind: Kind?): ()
	const holder, template = getUi()
	if holder == nil or template == nil then
		return
	end

	for index = #shown, 1, -1 do
		if not shown[index].slot:IsDescendantOf(holder) then
			table.remove(shown, index)
		end
	end

	for _, toast in shown do
		if toast.message == message then
			playSound(kind)
			toast.duration = duration or DEFAULT_DURATION
			startCountdown(toast)
			return
		end
	end

	const frame = template:Clone()
	const infoLabel = frame:FindFirstChild("Info", true)
	const cooldownBar = frame:FindFirstChild("CooldownBar", true)
	if
		infoLabel == nil
		or not infoLabel:IsA("TextLabel")
		or cooldownBar == nil
		or not cooldownBar:IsA("Frame")
	then
		frame:Destroy()
		warn("The Notification template needs an Info label and a CooldownBar.")
		return
	end

	infoLabel.RichText = true
	infoLabel.Text = message
	Instances.setTag(frame, Tags.error, kind == "Error")
	Instances.setTag(frame, Tags.success, kind == "Award" or kind == "Purchase")
	Instances.setTag(frame, Tags.award, kind == "Award")
	Instances.setTag(frame, Tags.purchase, kind == "Purchase")
	playSound(kind)

	if #shown >= MAX_SHOWN then
		dismiss(shown[1])
	end
	const toast: Toast = {
		message = message,
		frame = frame,
		slot = createSlot(holder, frame),
		bar = cooldownBar,
		barSize = cooldownBar.Size,
		duration = duration or DEFAULT_DURATION,
		countdown = nil,
	}
	table.insert(shown, toast)
	frame.Visible = true
	startCountdown(toast)
end

function Notification.showError(message: string, duration: number?): ()
	Notification.show(message, duration, "Error")
end

return Notification
