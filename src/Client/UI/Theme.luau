const GuiService = game:GetService("GuiService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const UserInputService = game:GetService("UserInputService")
const Workspace = game:GetService("Workspace")

const ConfigTypes = require("@Shared/ConfigTypes")
const Screens = require("@Client/UI/Screens")
const VisualsConfig = require("@Config/Visuals")

const WAIT_SECONDS = 10

const BACKGROUND_TOKENS = { "BaseTransparency", "HudTransparency" }

const MOTION_TOKENS = { "Quick", "Smooth" }
const NO_MOTION = TweenInfo.new(0)

const SCALE_NAME = "PlayerScale"

const REFERENCE_SCREEN = Vector2.new(1920, 1080)
const TOUCH_REFERENCE_SCREEN = Vector2.new(852, 393)
const MAX_SCREEN_FACTOR = 2
const MUSIC_SCREEN = "LegacyMusicGui"

const motionChanged = Instance.new("BindableEvent")
const Theme = { motionChanged = motionChanged.Event }

local started = false
local reduceMotionSetting = false
local scaleSetting = 1
local screenFactor = 1
local safeScreenFactor = 1
local safeArea: Vector2? = nil
local isTouch = false
const backgrounds: { [string]: number? } = {}
const motions: { [string]: TweenInfo? } = {}
local tokenSheet: StyleSheet? = nil
const playerScales: { UIScale } = {}

const function applyTransparency(): ()
	const sheet = tokenSheet
	if sheet == nil then
		return
	end
	const preferred = GuiService.PreferredTransparency
	for token, value in backgrounds do
		sheet:SetAttribute(token, value * preferred)
	end
end

const function applyPlayerScale(playerScale: UIScale): ()
	local scalar = playerScale:GetAttribute("Scalar")
	local scale = scaleSetting * screenFactor
	if typeof(scalar) == "number" then
		const mobileScalar = playerScale:GetAttribute("MobileScalar")
		if isTouch and typeof(mobileScalar) == "number" then
			scalar = mobileScalar
		end
		scale = scaleSetting * safeScreenFactor * scalar
	end

	const available = safeArea
	if available ~= nil then
		const minimum = playerScale:GetAttribute("MinimumScale")
		if typeof(minimum) == "number" then
			scale = math.max(scale, minimum)
		end
		const fitSize = playerScale:GetAttribute("FitSize")
		if typeof(fitSize) == "Vector2" and fitSize.X > 0 and fitSize.Y > 0 then
			scale = math.min(scale, available.X / fitSize.X, available.Y / fitSize.Y)
		end
	end
	playerScale.Scale = scale
end

const function applyScale(): ()
	for _, playerScale in playerScales do
		applyPlayerScale(playerScale)
	end
end

const function measureScreen(): ()
	isTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	const camera = Workspace.CurrentCamera
	if camera == nil or VisualsConfig.screenScaling ~= true then
		screenFactor = 1
		safeScreenFactor = 1
		safeArea = nil
	else
		const size = camera.ViewportSize
		const factor = math.min(size.X / REFERENCE_SCREEN.X, size.Y / REFERENCE_SCREEN.Y)
		screenFactor = math.clamp(factor, 1, MAX_SCREEN_FACTOR)
		const topLeft, bottomRight = GuiService:GetGuiInset()
		const available = size - topLeft - bottomRight
		const reference = if isTouch then TOUCH_REFERENCE_SCREEN else REFERENCE_SCREEN
		if available.X > 1 and available.Y > 1 then
			safeArea = available
			const fit = math.min(available.X / reference.X, available.Y / reference.Y)
			safeScreenFactor = math.min(fit, MAX_SCREEN_FACTOR)
		end
	end
	applyScale()
end

const function applyMotion(): ()
	const sheet = tokenSheet
	if sheet ~= nil then
		const reduced = Theme.reducedMotion()
		for token, value in motions do
			sheet:SetAttribute(token, if reduced then NO_MOTION else value)
		end
	end
	motionChanged:Fire()
end

const function loadDesignAsync(): ()
	const design = ReplicatedStorage:WaitForChild("Design", WAIT_SECONDS)
	const tokens = if design ~= nil then design:WaitForChild("TokenSheet", WAIT_SECONDS) else nil
	if tokens == nil or not tokens:IsA("StyleSheet") then
		return
	end

	tokenSheet = tokens
	for _, token in MOTION_TOKENS do
		const value = tokens:GetAttribute(token)
		if typeof(value) == "TweenInfo" then
			motions[token] = value
		end
	end
	for _, token in BACKGROUND_TOKENS do
		const value = tokens:GetAttribute(token)
		if type(value) == "number" then
			backgrounds[token] = value
		end
	end
end

const function bindScaleAsync(name: Screens.Name): ()
	const screen = Screens.waitForAsync(name)
	if screen == nil then
		return
	end
	const scale = screen:FindFirstChild(SCALE_NAME)
	if scale == nil or not scale:IsA("UIScale") then
		warn(`{name} has no UIScale named {SCALE_NAME}, so the UI Scale setting leaves it alone.`)
		return
	end
	table.insert(playerScales, scale)
	applyPlayerScale(scale)
end

function Theme.scaleScreen(screen: ScreenGui): ()
	const scale = Instance.new("UIScale")
	scale.Name = SCALE_NAME
	scale.Scale = scaleSetting * screenFactor
	scale.Parent = screen
	table.insert(playerScales, scale)
end

function Theme.reducedMotion(): boolean
	return reduceMotionSetting or GuiService.ReducedMotionEnabled
end

function Theme.setReducedMotion(enabled: boolean): ()
	reduceMotionSetting = enabled
	applyMotion()
end

function Theme.setScale(scale: number): ()
	scaleSetting = scale
	applyScale()
end

function Theme.applySettings(settings: ConfigTypes.Settings): ()
	Theme.setReducedMotion(settings.reduceMotion == true)
	Theme.setScale(settings.uiScale or 1)
end

function Theme.startAsync(screens: { Screens.Name }): ()
	if started then
		return
	end
	started = true

	for _, name in screens do
		task.spawn(bindScaleAsync, name)
	end
	loadDesignAsync()

	local viewportWatch: RBXScriptConnection? = nil
	const function watchCamera(): ()
		if viewportWatch ~= nil then
			viewportWatch:Disconnect()
		end
		const camera = Workspace.CurrentCamera
		viewportWatch = if camera ~= nil
			then camera:GetPropertyChangedSignal("ViewportSize"):Connect(measureScreen)
			else nil
		measureScreen()
	end
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(measureScreen)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(measureScreen)
	watchCamera()

	if const playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui") then
		const function scaleMusic(child: Instance): ()
			if
				child.Name == MUSIC_SCREEN
				and child:IsA("ScreenGui")
				and child:FindFirstChild(SCALE_NAME) == nil
			then
				Theme.scaleScreen(child)
			end
		end
		playerGui.ChildAdded:Connect(scaleMusic)
		for _, child in playerGui:GetChildren() do
			scaleMusic(child)
		end
	end

	GuiService:GetPropertyChangedSignal("PreferredTransparency"):Connect(applyTransparency)
	GuiService:GetPropertyChangedSignal("ReducedMotionEnabled"):Connect(applyMotion)
	applyTransparency()
	applyMotion()
end

return Theme
