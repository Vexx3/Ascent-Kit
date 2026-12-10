const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const Workspace = game:GetService("Workspace")

const ClientObjects = require("@Client/ClientObjects")
const Framework = require("@Client/ClientObjects/Framework")
const Instances = require("@Shared/Instances")
const Screens = require("@Client/UI/Screens")
const Trove = require("@Packages/trove")

const LightingManager = Framework.LightingManager

const localPlayer = Players.LocalPlayer

type ButtonInstance = Model & {
	ClientObject: Instance,
	Pressed: BoolValue,
}

type LegacyLightingConfig = { [string]: unknown } | "Default"

type ButtonMetatable = {
	__newindex: (self: ButtonTable, key: unknown, value: unknown) -> (),
	__index: (self: ButtonTable, color: Color3 | string) -> { ButtonInstance },
	__call: (
		self: ButtonTable,
		mode: string,
		value: boolean?,
		color: Color3?
	) -> { ButtonInstance }?,
}

type ButtonTable = typeof(setmetatable({} :: {}, {} :: ButtonMetatable))

type ConnectionMap = { [Instance]: RBXScriptConnection? }

const buttonPlatformConnections: ConnectionMap = {}
const monitoredFolders: { [Instance]: boolean? } = setmetatable({}, { __mode = "k" })

const LegacyObjects = {}

const BUTTON_SELECTOR = "#Button:has(> #ClientObject):has(> #Pressed)"

const function collectButtons(root: Instance, color: Color3?, buttons: { ButtonInstance }): ()
	for _, candidate in root:QueryDescendants(BUTTON_SELECTOR) do
		local shouldInsert = true

		if color ~= nil then
			shouldInsert = false
			for _, descendant in candidate:GetDescendants() do
				if descendant:IsA("BasePart") and descendant.Color == color then
					shouldInsert = true
					break
				end
			end
		end

		if shouldInsert then
			table.insert(buttons, candidate :: ButtonInstance)
		end
	end
end

const function getAllButtons(color: Color3?): { ButtonInstance }
	debug.profilebegin("Ascent_GetAllButtons")

	const buttons: { ButtonInstance } = {}
	for _, root in { ClientObjects.getObjectRoots() } do
		collectButtons(root, color, buttons)
	end

	if #buttons == 0 then
		collectButtons(Workspace, color, buttons)
	end

	debug.profileend()
	return buttons
end

const buttonMetatable: ButtonMetatable = {} :: ButtonMetatable

function buttonMetatable:__newindex(_key: unknown, _value: unknown): () end

function buttonMetatable:__index(color: Color3 | string): { ButtonInstance }
	if color == "All" then
		return getAllButtons()
	end
	return getAllButtons(color :: Color3)
end

function buttonMetatable:__call(mode: string, value: boolean?, color: Color3?): { ButtonInstance }?
	if mode == "Get" then
		return getAllButtons()
	elseif mode == "SetAll" then
		for _, button in getAllButtons(color) do
			button.Pressed.Value = value or false
		end
	end
	return nil
end

const function initButtons(): ()
	-- ETV5 ClientObjects read this legacy global directly.
	-- selene: allow(global_usage)
	_G.Buttons = setmetatable({}, buttonMetatable)
end

const function setupButtonPlatformSync(platform: BasePart): ()
	if buttonPlatformConnections[platform] ~= nil then
		return
	end

	platform:SetAttribute("Activated", platform.CanCollide)
	buttonPlatformConnections[platform] = platform
		:GetPropertyChangedSignal("CanCollide")
		:Connect(function()
			platform:SetAttribute("Activated", platform.CanCollide)
		end)
end

const function isButtonPlatform(part: BasePart): boolean
	return part.Name == "ButtonActivatedPlatform" or part:FindFirstChild("ButtonActivated") ~= nil
end

const function monitorButtonPlatformFolder(folder: Instance): ()
	if monitoredFolders[folder] then
		return
	end
	monitoredFolders[folder] = true

	for _, part in
		folder:QueryDescendants(
			"BasePart#ButtonActivatedPlatform, BasePart:has(> #ButtonActivated)"
		)
	do
		setupButtonPlatformSync(part :: BasePart)
	end

	folder.DescendantAdded:Connect(function(descendant)
		if descendant:IsA("BasePart") and isButtonPlatform(descendant) then
			task.defer(function()
				if descendant:IsDescendantOf(folder) then
					setupButtonPlatformSync(descendant)
				end
			end)
		end
	end)

	folder.DescendantRemoving:Connect(function(descendant)
		const connection = buttonPlatformConnections[descendant]
		if connection ~= nil then
			connection:Disconnect()
			buttonPlatformConnections[descendant] = nil
		end
	end)
end

const function initButtonPlatforms(): ()
	Workspace.ChildAdded:Connect(function(child: Instance)
		if child:IsA("Folder") and child:GetAttribute("KitVersion") == nil then
			monitorButtonPlatformFolder(child)
		end
	end)

	for _, child in Workspace:GetChildren() do
		if child:IsA("Folder") and child:GetAttribute("KitVersion") == nil then
			monitorButtonPlatformFolder(child)
		end
	end
end

const function setLighting(config: LegacyLightingConfig): ()
	LightingManager:ChangeLighting({
		Type = "Lighting",
		Configuration = config,
	})
end

const function onHumanoidTouched(touchingPart: BasePart, limb: BasePart): ()
	if not touchingPart:IsA("BasePart") then
		return
	end

	const character = localPlayer.Character
	if
		touchingPart.Name ~= "LightingChanger"
		or touchingPart:GetAttribute("Activated") == false
		or character == nil
		or not limb:IsDescendantOf(character)
	then
		return
	end

	const configuration = touchingPart:FindFirstChild("Configuration")
	if configuration ~= nil and configuration:IsA("ModuleScript") then
		-- dynamic require: the tower author's own module. Wrapped, so their
		-- file failing to load does not take the lighting changer with it.
		const success, config = pcall(require, configuration)
		if
			success
			and config ~= nil
			and localPlayer.Character == character
			and touchingPart.Parent ~= nil
			and touchingPart:GetAttribute("Activated") ~= false
		then
			setLighting(config)
		end
	end
end

const function onCharacterAdded(character: Model): ()
	const humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid == nil or not humanoid:IsA("Humanoid") then
		return
	end

	humanoid.Touched:Connect(onHumanoidTouched)
end

const function initLighting(): ()
	if localPlayer.Character ~= nil then
		task.spawn(onCharacterAdded, localPlayer.Character)
	end
	localPlayer.CharacterAdded:Connect(onCharacterAdded)

	-- ETV5 ClientObjects call this legacy global directly.
	-- selene: allow(global_usage)
	_G.setLighting = setLighting

	const changeLighting = ReplicatedStorage:FindFirstChild("ChangeLighting")
	if changeLighting ~= nil and changeLighting:IsA("BindableEvent") then
		changeLighting.Event:Connect(function(config: unknown)
			if type(config) == "table" then
				LightingManager:ChangeLighting(config :: Framework.LightingConfiguration)
			end
		end)
	end
end

const BOOST_READOUTS = {
	{ value = "SpeedBoost", label = "SpeedBoostTimer" },
	{ value = "JumpBoost", label = "JumpBoostTimer" },
}

const INFINITE_BOOST = 1e10

const boostTrove = Trove.new()

const function effectLabel(name: string): TextLabel?
	return Instances.findLabel(Screens.find("EffectGUI"), name)
end

const function formatRemaining(seconds: number): string
	if seconds <= 0 or seconds >= INFINITE_BOOST then
		return ""
	end
	const whole, fraction = math.modf(seconds)
	return string.format("%i.%i", whole, math.floor(fraction * 10))
end

const function writeBoostReadout(name: string, text: string): ()
	const label = effectLabel(name)
	if label ~= nil then
		label.Text = text
	end
end

const function clearBoostReadouts(): ()
	for _, readout in BOOST_READOUTS do
		writeBoostReadout(readout.label, "")
	end
end

const function watchBoostReadout(humanoid: Humanoid, readout: { value: string, label: string }): ()
	const valueTrove = boostTrove:Extend()
	const function rebind(): ()
		valueTrove:Clean()
		const value = humanoid:FindFirstChild(readout.value)
		if value == nil or not value:IsA("NumberValue") then
			writeBoostReadout(readout.label, "")
			return
		end
		const function update(): ()
			writeBoostReadout(readout.label, formatRemaining(value.Value))
		end
		valueTrove:Add(value:GetPropertyChangedSignal("Value"):Connect(update))
		update()
	end

	const function onChild(child: Instance): ()
		if child.Name == readout.value then
			rebind()
		end
	end
	boostTrove:Add(humanoid.ChildAdded:Connect(onChild))
	boostTrove:Add(humanoid.ChildRemoved:Connect(onChild))
	rebind()
end

const function attachTimer(_self: unknown, button: unknown, source: unknown): ()
	if typeof(button) ~= "Instance" or not button:IsA("BasePart") then
		return
	end
	if typeof(source) ~= "Instance" or not source:IsA("TextLabel") then
		return
	end
	const screen = Screens.find("EffectGUI")
	const list = if screen ~= nil then screen:FindFirstChild("List") else nil
	if list == nil then
		return
	end

	const color = button.Color
	const mirror = Instance.new("TextLabel")
	mirror.BackgroundTransparency = 1
	mirror.TextScaled = true
	mirror.FontFace = Font.fromEnum(Enum.Font.SourceSansBold)
	mirror.TextColor3 = color
	mirror.TextStrokeColor3 = Color3.new(1 - color.R, 1 - color.G, 1 - color.B)
	mirror.TextStrokeTransparency = 0
	mirror.Text = source.Text
	mirror.Parent = list

	const trove = Trove.new()
	trove:Add(mirror)
	trove:Add(source:GetPropertyChangedSignal("Text"):Connect(function()
		mirror.Text = source.Text
	end))
	trove:Add(source.Destroying:Connect(function()
		trove:Clean()
	end))
end

const TRANSIENT_EFFECT_FRAMES = { "List", "TimerList", "Boosts" }

function LegacyObjects.clearEffectReadouts(): ()
	const screen = Screens.find("EffectGUI")
	if screen == nil then
		return
	end
	for _, name in TRANSIENT_EFFECT_FRAMES do
		if const frame = screen:FindFirstChild(name) then
			for _, child in frame:GetChildren() do
				if child:IsA("GuiObject") then
					child:Destroy()
				end
			end
		end
	end
	clearBoostReadouts()
end

const RESETTABLE_BUTTON_SELECTOR = "#Button:has(> #Pressed)"

function LegacyObjects.resetButtons(): ()
	const towerObjects = ClientObjects.getObjectRoots()
	if towerObjects == nil then
		return
	end

	for _, button in towerObjects:QueryDescendants(RESETTABLE_BUTTON_SELECTOR) do
		const pressed = button:FindFirstChild("Pressed")
		if pressed ~= nil and pressed:IsA("BoolValue") and pressed.Value then
			pressed.Value = false
		end
	end
end

const function onCharacterForBoosts(character: Model): ()
	boostTrove:Clean()
	clearBoostReadouts()
	-- Waited for, not looked up: CharacterAdded fires before the Humanoid is
	-- inside the model on a respawn, and a bind that finds nothing here finds
	-- nothing for the life of that character.
	const humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid == nil or not humanoid:IsA("Humanoid") then
		return
	end
	if localPlayer.Character ~= character then
		return
	end
	boostTrove:Add(humanoid.Died:Connect(clearBoostReadouts))
	for _, readout in BOOST_READOUTS do
		watchBoostReadout(humanoid, readout)
	end
end

const function initEffectLabels(): ()
	-- ETV5 ClientObjects call this legacy global directly.
	-- selene: allow(global_usage)
	_G.AttachTimer = attachTimer

	localPlayer.CharacterAdded:Connect(onCharacterForBoosts)
	localPlayer.CharacterRemoving:Connect(function()
		boostTrove:Clean()
		clearBoostReadouts()
	end)
	if localPlayer.Character ~= nil then
		task.spawn(onCharacterForBoosts, localPlayer.Character)
	end
end

function LegacyObjects.start(): ()
	initButtons()
	initButtonPlatforms()
	initLighting()
	initEffectLabels()
end

return LegacyObjects
