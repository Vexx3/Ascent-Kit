const RunService = game:GetService("RunService")

const CheckpointPlaces = require("@Client/Towers/AllJumps/CheckpointPlaces")
const ClientObjects = require("@Client/ClientObjects")
const Screens = require("@Client/UI/Screens")

const BUTTON_SELECTOR = "#Button:has(> #Pressed)"
const STAMP_TIMEOUT = 1
const V5_PIXELS_PER_STUD = 25
const V5_TIMER_MARK = "`"

type SavedButton = {
	button: Instance,
	pressed: BoolValue,
	value: boolean,
	timer: number,
	elapsed: number?,
	timerStart: NumberValue?,
}

export type Snapshot = { SavedButton }

type Encoded = { [string]: number | boolean }

const pressedAt = setmetatable({} :: { [BoolValue]: number }, { __mode = "k" })
const restoredStart = setmetatable({} :: { [BoolValue]: number }, { __mode = "k" })
const restores = setmetatable({} :: { [BoolValue]: number }, { __mode = "k" })
const watched = setmetatable({} :: { [BoolValue]: boolean }, { __mode = "k" })
local started = false

const CheckpointButtons = {}

const function pressedValue(button: Instance): BoolValue?
	const pressed = button:FindFirstChild("Pressed")
	return if pressed ~= nil and pressed:IsA("BoolValue") then pressed else nil
end

const function timerStartOf(button: Instance): NumberValue?
	const timerStart = button:FindFirstChild("TimerStart")
	return if timerStart ~= nil and timerStart:IsA("NumberValue") then timerStart else nil
end

const function configured(folder: Instance?, name: string): ValueBase?
	const value = if folder ~= nil then folder:FindFirstChild(name) else nil
	if value == nil or not value:IsA("ValueBase") then
		return nil
	end
	if value:IsA("BoolValue") and not value.Value then
		return nil
	end
	return value
end

const function numberOf(value: Instance?): number
	if value ~= nil and value:IsA("NumberValue") then
		return value.Value
	elseif value ~= nil and value:IsA("IntValue") then
		return value.Value
	end
	return 0
end

const function timerOf(button: Instance): number
	if const configuration = button:FindFirstChild("ButtonConfiguration") then
		const timer = configuration:GetAttribute("Timer")
		return if type(timer) == "number" then timer else 0
	end
	const timer = numberOf(configured(button:FindFirstChild("Configurations"), "Timer"))
	return if timer > 0.01 then timer else 0
end

const function watch(pressed: BoolValue): ()
	if watched[pressed] then
		return
	end
	watched[pressed] = true
	if pressed.Value then
		pressedAt[pressed] = os.clock()
	end
	pressed.Changed:Connect(function(value)
		if value then
			pressedAt[pressed] = restoredStart[pressed] or os.clock()
			restoredStart[pressed] = nil
		else
			pressedAt[pressed] = nil
		end
	end)
end

const function watchRoot(root: Instance): ()
	for _, button in root:QueryDescendants(BUTTON_SELECTOR) do
		const pressed = pressedValue(button)
		if pressed ~= nil and timerStartOf(button) == nil then
			watch(pressed)
		end
	end
end

function CheckpointButtons.capture(): Snapshot
	const snapshot: Snapshot = {}
	const now = os.clock()
	for _, root in { ClientObjects.getObjectRoots() } do
		for _, button in root:QueryDescendants(BUTTON_SELECTOR) do
			const pressed = pressedValue(button)
			if pressed == nil then
				continue
			end
			const timer = timerOf(button)
			const timerStart = timerStartOf(button)
			local elapsed: number? = nil
			if pressed.Value and timer > 0 then
				const start = if timerStart ~= nil and timerStart.Value > 0
					then timerStart.Value
					else pressedAt[pressed]
				elapsed = if start ~= nil then math.clamp(now - start, 0, timer) else 0
			end
			table.insert(snapshot, {
				button = button,
				pressed = pressed,
				value = pressed.Value,
				timer = timer,
				elapsed = elapsed,
				timerStart = timerStart,
			})
		end
	end
	return snapshot
end

const function correctTimerStartAsync(
	timerStart: NumberValue,
	start: number,
	wasPressed: boolean
): ()
	if not wasPressed then
		const pressedAtLeast = os.clock()
		const deadline = pressedAtLeast + STAMP_TIMEOUT
		while timerStart.Value < pressedAtLeast and os.clock() < deadline do
			task.wait()
		end
	end
	if timerStart.Parent ~= nil then
		timerStart.Value = start
	end
end

const function drawV5Timer(button: Instance, config: Instance?): (SurfaceGui?, { TextLabel })
	const buttonPart = button:FindFirstChild("ButtonPart")
	const template = button:FindFirstChild("TimerLabel")
	if buttonPart == nil or not buttonPart:IsA("BasePart") then
		return nil, {}
	end
	if template == nil or not template:IsA("TextLabel") then
		return nil, {}
	end

	const color = buttonPart.Color
	const inverse = Color3.new(1 - color.R, 1 - color.G, 1 - color.B)
	const surfaceGui = Instance.new("SurfaceGui")
	surfaceGui.Face = Enum.NormalId.Top
	surfaceGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surfaceGui.PixelsPerStud = V5_PIXELS_PER_STUD
	const label = template:Clone()
	const defaultColor = label:FindFirstChild("DefaultColor")
	if defaultColor ~= nil and defaultColor:IsA("BoolValue") and defaultColor.Value then
		label.TextColor3 = inverse
	end
	label.Parent = surfaceGui
	surfaceGui.Parent = buttonPart

	const labels = { label }
	if configured(config, "HideGUI") ~= nil then
		surfaceGui.Enabled = false
		return surfaceGui, labels
	end

	const effectGui = Screens.find("EffectGUI")
	const list = if effectGui ~= nil then effectGui:FindFirstChild("List") else nil
	if list ~= nil then
		const screenLabel = label:Clone()
		if screenLabel:FindFirstChild("DefaultColor") ~= nil then
			screenLabel.TextColor3 = color
			screenLabel.TextStrokeColor3 = inverse
		end
		screenLabel.TextStrokeTransparency = 0
		screenLabel.Parent = list
		table.insert(labels, screenLabel)
	end
	return surfaceGui, labels
end

const function runV5TimerAsync(saved: SavedButton, remaining: number, restore: number): ()
	const pressed = saved.pressed
	const config = saved.button:FindFirstChild("Configurations")
	const timerValue = configured(config, "Timer")
	const places = if timerValue ~= nil
		then math.max(0, numberOf(timerValue:FindFirstChild("DecimalPlaces")))
		else 0
	const scale = 10 ^ places
	const textValue = configured(config, "TimerText")
	const template = if textValue ~= nil
			and textValue:IsA("StringValue")
			and textValue.Value ~= ""
		then textValue.Value
		else nil

	const surfaceGui, labels = drawV5Timer(saved.button, config)
	const endsAt = os.clock() + remaining
	while restores[pressed] == restore and pressed.Parent ~= nil and pressed.Value do
		const left = endsAt - os.clock()
		if left <= 0 then
			pressed.Value = false
			break
		end
		const shown = tostring(math.ceil(left * scale) / scale)
		const text = if template ~= nil
			then (string.gsub(template, V5_TIMER_MARK, shown))
			else shown
		for _, label in labels do
			label.Text = text
		end
		RunService.Heartbeat:Wait()
	end

	for _, label in labels do
		label:Destroy()
	end
	if surfaceGui ~= nil then
		surfaceGui:Destroy()
	end
end

function CheckpointButtons.restore(snapshot: Snapshot): ()
	const now = os.clock()
	for _, saved in snapshot do
		const pressed = saved.pressed
		if pressed.Parent == nil then
			continue
		end
		if not saved.value then
			if pressed.Value then
				pressed.Value = false
			end
			continue
		end

		const elapsed = saved.elapsed
		const start = now - (elapsed or 0)
		const wasPressed = pressed.Value
		const timerStart = saved.timerStart
		const timed = saved.timer > 0 and elapsed ~= nil

		if timerStart ~= nil then
			pressed.Value = true
			if timed then
				task.spawn(correctTimerStartAsync, timerStart, start, wasPressed)
			end
			continue
		end

		const restore = (restores[pressed] or 0) + 1
		restores[pressed] = restore
		if timed and wasPressed then
			pressed.Value = false
		end
		if timed or not wasPressed then
			restoredStart[pressed] = start
		end
		pressed.Value = true
		if timed then
			task.spawn(runV5TimerAsync, saved, saved.timer - (elapsed :: number), restore)
		end
	end
end

const function keysOf(snapshot: Snapshot, frame: CFrame): { string }
	const positions: { Vector3 } = {}
	for _, saved in snapshot do
		const button = saved.button
		table.insert(
			positions,
			if button:IsA("PVInstance") then button:GetPivot().Position else Vector3.zero
		)
	end
	return CheckpointPlaces.keys(positions, frame)
end

function CheckpointButtons.encode(snapshot: Snapshot, frame: CFrame): Encoded
	local keys: { string }? = nil
	const encoded: Encoded = {}
	for index, saved in snapshot do
		if saved.value then
			keys = keys or keysOf(snapshot, frame)
			encoded[keys[index]] = saved.elapsed or true
		end
	end
	return encoded
end

function CheckpointButtons.decode(encoded: unknown, frame: CFrame): Snapshot?
	if type(encoded) ~= "table" then
		return nil
	end
	const pressed = encoded :: { [string]: unknown }
	const snapshot = CheckpointButtons.capture()
	const keys = keysOf(snapshot, frame)
	for index, saved in snapshot do
		const value = pressed[keys[index]]
		saved.value = value ~= nil
		const elapsed = CheckpointPlaces.number(value)
		saved.elapsed = if saved.value and saved.timer > 0
			then math.clamp(elapsed or 0, 0, saved.timer)
			else nil
	end
	return snapshot
end

function CheckpointButtons.start(): ()
	if started then
		return
	end
	started = true
	ClientObjects.loaded:Connect(watchRoot)
	for _, root in { ClientObjects.getObjectRoots() } do
		watchRoot(root)
	end
end

return CheckpointButtons
