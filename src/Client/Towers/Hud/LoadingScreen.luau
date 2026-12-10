const RunService = game:GetService("RunService")
const TweenService = game:GetService("TweenService")

const Instances = require("@Shared/Instances")
const LoadingDots = require("@Client/UI/LoadingDots")
const TeleportScreen = require("@Client/Teleport/TeleportScreen")
const VisualsConfig = require("@Config/Visuals")

type Activity = "Teleport" | "Visibility" | "Tower" | "Everpresent" | "PlayerData"
type Transparencies = { [string]: number }

const TOGGLE_TWEEN = TweenInfo.new(
	VisualsConfig.timing.loadingScreenFade,
	Enum.EasingStyle.Quad,
	Enum.EasingDirection.InOut
)

-- Over the open menu, and under PromptDialog and the layout editor.
const COVER_ORDER = 1_000_000
const SHOW_DELAY = 0.3
const LARGE_FOLDER = 5_000

const PRIORITY: { Activity } = { "Teleport", "Visibility", "Tower", "Everpresent", "PlayerData" }

const PLAIN = { "BackgroundTransparency" }
const TEXT = { "BackgroundTransparency", "TextTransparency", "TextStrokeTransparency" }
const IMAGE = { "BackgroundTransparency", "ImageTransparency" }
const STROKE = { "Transparency" }

local loadingScreen: GuiObject?
local loadingLabel: TextLabel?
local stopDots: (() -> ())? = nil
local activeTween: Tween?
const parts: { [Instance]: { string }? } = {}
const authored: { [Instance]: Transparencies? } = {}
const targets: { [Instance]: Transparencies? } = {}
local released = true
local fading = false
const shown = Instance.new("NumberValue")
const stages: { [Activity]: string? } = {}
local displayed: string? = nil
local pendingShow: thread? = nil
local restingOrder: number? = nil

const LoadingScreen = {}

const function propertiesOf(instance: Instance): { string }?
	if instance:IsA("UIStroke") then
		return STROKE
	elseif instance:IsA("TextLabel") or instance:IsA("TextButton") or instance:IsA("TextBox") then
		return TEXT
	elseif instance:IsA("ImageLabel") or instance:IsA("ImageButton") then
		return IMAGE
	elseif instance:IsA("GuiObject") then
		return PLAIN
	end
	return nil
end

const function capture(instance: Instance): ()
	const properties = propertiesOf(instance)
	if properties == nil then
		return
	end
	const current = (instance :: unknown) :: Transparencies
	const own: Transparencies = {}
	for _, property in properties do
		if instance:IsPropertyModified(property) then
			own[property] = current[property]
		end
	end
	parts[instance] = properties
	authored[instance] = own
end

const function measure(): ()
	if not released then
		return
	end
	for instance, properties in parts do
		const own = authored[instance] or {}
		const target: Transparencies = {}
		for _, property in properties do
			target[property] = own[property] or instance:GetStyled(property) :: number
		end
		targets[instance] = target
	end
end

const function settle(): ()
	for instance, properties in parts do
		const own = authored[instance] or {}
		const writable = (instance :: unknown) :: Transparencies
		for _, property in properties do
			const value = own[property]
			if value ~= nil then
				writable[property] = value
			else
				instance:ResetPropertyToDefault(property)
			end
		end
	end
	released = true
end

const function write(): ()
	if not fading then
		return
	end
	for instance, target in targets do
		const writable = (instance :: unknown) :: Transparencies
		for property, value in target do
			writable[property] = math.lerp(1, value, shown.Value)
		end
		released = false
	end
end

shown.Changed:Connect(write)

const function cover(screen: GuiObject, on: boolean): ()
	const gui = screen:FindFirstAncestorOfClass("ScreenGui")
	if gui == nil then
		return
	end
	if on then
		if restingOrder == nil then
			restingOrder = gui.DisplayOrder
		end
		gui.DisplayOrder = COVER_ORDER
	elseif restingOrder ~= nil then
		gui.DisplayOrder = restingOrder
		restingOrder = nil
	end
end

const function setVisible(visible: boolean): ()
	const screen = loadingScreen
	if screen == nil then
		return
	end
	if activeTween ~= nil then
		activeTween:Cancel()
		activeTween = nil
	end

	if visible then
		cover(screen, true)
		fading = false
		if not released then
			settle()
		end
		measure()
		shown.Value = 1
		if screen:IsA("CanvasGroup") then
			screen.GroupTransparency = 0
		end
		screen.Visible = true
		return
	end

	local tween: Tween
	if screen:IsA("CanvasGroup") then
		tween = TweenService:Create(screen, TOGGLE_TWEEN, { GroupTransparency = 1 })
	else
		measure()
		fading = true
		tween = TweenService:Create(shown, TOGGLE_TWEEN, { Value = 0 })
	end

	activeTween = tween
	tween.Completed:Once(function(playbackState)
		if activeTween ~= tween then
			return
		end
		activeTween = nil
		if playbackState ~= Enum.PlaybackState.Completed then
			return
		end
		fading = false
		screen.Visible = false
		shown.Value = 1
		cover(screen, false)
		settle()
	end)
	tween:Play()
end

function LoadingScreen.setup(screenGui: ScreenGui): ()
	loadingScreen = Instances.findGuiObject(screenGui, "LoadingScreen", true)

	table.clear(parts)
	table.clear(authored)
	table.clear(targets)
	released = true
	fading = false
	shown.Value = 1
	const screen = loadingScreen
	if screen ~= nil and not screen:IsA("CanvasGroup") then
		capture(screen)
		for _, descendant in screen:GetDescendants() do
			capture(descendant)
		end
	end

	loadingLabel = Instances.findLabel(screen, "LoadingLabel")
end

const function stopAnimating(): ()
	if stopDots ~= nil then
		stopDots()
		stopDots = nil
	end
end

const function refresh(): ()
	local nextMessage: string? = nil
	for _, candidate in PRIORITY do
		if stages[candidate] ~= nil then
			nextMessage = stages[candidate]
			break
		end
	end
	if nextMessage == displayed then
		return
	end

	const wasVisible = displayed ~= nil
	displayed = nextMessage
	stopAnimating()
	if nextMessage ~= nil and loadingLabel ~= nil then
		if stages.Teleport ~= nil then
			loadingLabel.Text = LoadingDots.full(nextMessage)
		else
			stopDots = LoadingDots.animate(loadingLabel, nextMessage)
		end
	end
	if wasVisible ~= (nextMessage ~= nil) then
		setVisible(nextMessage ~= nil)
	end
end

const function cancelPendingShow(): ()
	if pendingShow ~= nil then
		task.cancel(pendingShow)
		pendingShow = nil
	end
end

function LoadingScreen.setStage(activity: Activity, message: string?, immediate: boolean?): ()
	stages[activity] = message
	if displayed == nil and next(stages) ~= nil and not immediate then
		if pendingShow == nil then
			pendingShow = task.delay(SHOW_DELAY, function()
				pendingShow = nil
				refresh()
			end)
		end
		return
	end
	cancelPendingShow()
	refresh()
end

-- Large synchronous moves can finish before a delayed screen gets a frame.
function LoadingScreen.presentAsync(activity: Activity, message: string, descendants: number): ()
	const large = descendants >= LARGE_FOLDER
	LoadingScreen.setStage(activity, message, large)
	if large then
		RunService.PreRender:Wait()
		task.wait()
	end
end

function LoadingScreen.showTeleport(destination: string?): ()
	const line = TeleportScreen.line(destination)
	LoadingScreen.setStage("Teleport", line, true)
	const screen = loadingScreen
	if screen == nil then
		return
	end

	const copy = TeleportScreen.carry(screen)
	const sources = screen:GetDescendants()
	const copies = copy:GetDescendants()
	table.insert(sources, 1, screen)
	table.insert(copies, 1, copy)
	for index, source in sources do
		const whole = targets[source]
		const target: Instance? = copies[index]
		if whole ~= nil and target ~= nil then
			const writable = (target :: unknown) :: Transparencies
			for property, value in whole do
				writable[property] = value
			end
		end
	end
	const copiedLabel = copy:FindFirstChild("LoadingLabel")
	if copiedLabel ~= nil and copiedLabel:IsA("TextLabel") then
		copiedLabel.Text = LoadingDots.full(line)
	end
end

function LoadingScreen.hideTeleport(): ()
	TeleportScreen.drop()
	LoadingScreen.setStage("Teleport", nil)
end

function LoadingScreen.destroy(): ()
	cancelPendingShow()
	table.clear(stages)
	displayed = nil
	if loadingScreen ~= nil then
		loadingScreen.Visible = false
		cover(loadingScreen, false)
	end
	stopAnimating()
	if activeTween ~= nil then
		activeTween:Cancel()
		activeTween = nil
	end
	fading = false
	shown.Value = 1
	settle()
	table.clear(parts)
	table.clear(authored)
	table.clear(targets)
	TeleportScreen.drop()
	loadingScreen = nil
	loadingLabel = nil
end

return LoadingScreen
