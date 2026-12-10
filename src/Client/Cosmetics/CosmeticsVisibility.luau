const Players = game:GetService("Players")
const RunService = game:GetService("RunService")
const Workspace = game:GetService("Workspace")

const ConfigTypes = require("@Shared/ConfigTypes")
const Trove = require("@Packages/trove")

type Tracker = {
	refresh: () -> (),
	destroy: () -> (),
}

const CAMERA_BINDING = "AscentCharacterVisibility"
const ACCESSORY_FADE_THRESHOLD = 0.5
const FIRST_PERSON_FADE_THRESHOLD = 0.99

const localPlayer = Players.LocalPlayer
const rootTrove = Trove.new()
const playerTrackers: { [Player]: Tracker? } = {}
const hiddenPlayers: { [Player]: boolean? } = {}
local currentMode: ConfigTypes.HideCosmeticsMode = "Off"
local transparentAccessories = false
local accessoriesFaded = false
local inFirstPerson = false
local started = false

const function overrideProperty<T>(
	changed: RBXScriptSignal,
	read: () -> T,
	write: (T) -> (),
	hiddenValue: T
): () -> ()
	local original = read()
	const connection = changed:Connect(function()
		const value = read()
		if value ~= hiddenValue then
			original = value
			write(hiddenValue)
		end
	end)
	write(hiddenValue)

	return function()
		connection:Disconnect()
		write(original)
	end
end

const function getHider(instance: Instance): (() -> () -> ())?
	-- Luau cannot write a shared property through a union of Engine classes, so
	-- each property view below is guarded by the classes that expose it.
	if instance:IsA("BasePart") or instance:IsA("Decal") then
		const visual = (instance :: unknown) :: { Transparency: number }
		return function()
			return overrideProperty(instance:GetPropertyChangedSignal("Transparency"), function()
				return instance.Transparency
			end, function(value)
				visual.Transparency = value
			end, 1)
		end
	elseif instance:IsA("ParticleEmitter") or instance:IsA("Trail") or instance:IsA("Beam") then
		const visual = (instance :: unknown) :: { LocalTransparencyModifier: number }
		return function()
			return overrideProperty(
				instance:GetPropertyChangedSignal("LocalTransparencyModifier"),
				function()
					return instance.LocalTransparencyModifier
				end,
				function(value)
					visual.LocalTransparencyModifier = value
				end,
				1
			)
		end
	elseif
		instance:IsA("Fire")
		or instance:IsA("Smoke")
		or instance:IsA("Sparkles")
		or instance:IsA("Light")
		or instance:IsA("Highlight")
		or instance:IsA("BillboardGui")
		or instance:IsA("SurfaceGui")
	then
		const visual = (instance :: unknown) :: { Enabled: boolean }
		return function()
			return overrideProperty(instance:GetPropertyChangedSignal("Enabled"), function()
				return instance.Enabled
			end, function(value)
				visual.Enabled = value
			end, false)
		end
	end
	return nil
end

const function shouldHidePlayer(player: Player): boolean
	return currentMode == "All"
		or (currentMode == "Yours" and player == localPlayer)
		or (currentMode == "Everyone Else" and player ~= localPlayer)
end

const function trackVisual(player: Player, instance: Instance): Tracker?
	const hide = getHider(instance)
	if hide == nil then
		return nil
	end

	local restore: (() -> ())? = nil
	const function refresh(): ()
		const category = instance:GetAttribute("AscentCosmeticCategory")
		const isWornEffect = category == "Trails" or category == "Auras"
		-- Accessory hiding shares the override used by Hide Players, so releasing
		-- one reason cannot reveal a part another still hides.
		const cameraHidden = player == localPlayer
			and (instance:IsA("BasePart") or instance:IsA("Decal"))
			and instance:FindFirstAncestorOfClass("Tool") == nil
			and accessoriesFaded
			and instance:FindFirstAncestorOfClass("Accessory") ~= nil
		const firstPersonHidden = player == localPlayer and inFirstPerson and isWornEffect
		const hidden = hiddenPlayers[player] == true
			or cameraHidden
			or firstPersonHidden
			or (isWornEffect and shouldHidePlayer(player))
		if hidden and restore == nil then
			restore = hide()
		elseif not hidden and restore ~= nil then
			restore()
			restore = nil
		end
	end

	const connection = instance:GetAttributeChangedSignal("AscentCosmeticCategory"):Connect(refresh)
	refresh()
	return {
		refresh = refresh,
		destroy = function()
			connection:Disconnect()
			if restore ~= nil then
				restore()
				restore = nil
			end
		end,
	}
end

const function trackCharacter(player: Player, character: Model): Tracker
	const trove = Trove.new()
	const visuals: { [Instance]: Tracker? } = {}
	const function add(instance: Instance): ()
		if visuals[instance] == nil then
			visuals[instance] = trackVisual(player, instance)
		end
	end

	trove:Add(character.DescendantAdded:Connect(add))
	trove:Add(character.DescendantRemoving:Connect(function(instance)
		const tracker = visuals[instance]
		if tracker ~= nil then
			visuals[instance] = nil
			tracker.destroy()
		end
	end))
	for _, descendant in character:GetDescendants() do
		add(descendant)
	end

	return {
		refresh = function()
			for _, tracker in visuals do
				if tracker ~= nil then
					tracker.refresh()
				end
			end
		end,
		destroy = function()
			trove:Destroy()
			for _, tracker in visuals do
				if tracker ~= nil then
					tracker.destroy()
				end
			end
			table.clear(visuals)
		end,
	}
end

const function trackPlayer(player: Player): ()
	if playerTrackers[player] ~= nil then
		return
	end

	const trove = Trove.new()
	local characterTracker: Tracker? = nil
	const function clearCharacter(): ()
		if characterTracker ~= nil then
			characterTracker.destroy()
			characterTracker = nil
		end
	end
	const function addCharacter(character: Model): ()
		clearCharacter()
		characterTracker = trackCharacter(player, character)
	end

	trove:Add(player.CharacterAdded:Connect(addCharacter))
	trove:Add(player.CharacterRemoving:Connect(clearCharacter))
	if player.Character ~= nil then
		addCharacter(player.Character)
	end

	playerTrackers[player] = {
		refresh = function()
			if characterTracker ~= nil then
				characterTracker.refresh()
			end
		end,
		destroy = function()
			trove:Destroy()
			clearCharacter()
		end,
	}
end

const function updateCameraVisibility(): ()
	const camera = Workspace.CurrentCamera
	const character = localPlayer.Character
	local fade = 0
	if camera ~= nil and character ~= nil and camera.CameraType ~= Enum.CameraType.Scriptable then
		const subject = camera.CameraSubject
		if subject ~= nil and subject:IsA("Humanoid") and subject.Parent == character then
			const root = character.PrimaryPart
			if root ~= nil then
				fade = root.LocalTransparencyModifier
			end
		end
	end

	const nextAccessoriesFaded = transparentAccessories and fade > ACCESSORY_FADE_THRESHOLD
	const nextFirstPerson = fade >= FIRST_PERSON_FADE_THRESHOLD
	if accessoriesFaded == nextAccessoriesFaded and inFirstPerson == nextFirstPerson then
		return
	end
	accessoriesFaded = nextAccessoriesFaded
	inFirstPerson = nextFirstPerson
	const tracker = playerTrackers[localPlayer]
	if tracker ~= nil then
		tracker.refresh()
	end
end

const CosmeticsVisibility = {}

function CosmeticsVisibility.setTransparentAccessories(enabled: boolean): ()
	transparentAccessories = enabled
	updateCameraVisibility()
end

function CosmeticsVisibility.setPlayerHidden(player: Player, hidden: boolean): ()
	if (hiddenPlayers[player] == true) == hidden then
		return
	end
	hiddenPlayers[player] = if hidden then true else nil
	const tracker = playerTrackers[player]
	if tracker ~= nil then
		tracker.refresh()
	end
end

function CosmeticsVisibility.applyMode(value: unknown): ()
	local mode: ConfigTypes.HideCosmeticsMode = "Off"
	if value == "Everyone Else" or value == "Yours" or value == "All" then
		mode = value
	end
	if currentMode == mode then
		return
	end

	currentMode = mode
	for _, tracker in playerTrackers do
		if tracker ~= nil then
			tracker.refresh()
		end
	end
end

function CosmeticsVisibility.start(): ()
	if started then
		return
	end
	started = true

	rootTrove:Add(Players.PlayerAdded:Connect(trackPlayer))
	rootTrove:Add(Players.PlayerRemoving:Connect(function(player)
		hiddenPlayers[player] = nil
		const tracker = playerTrackers[player]
		if tracker ~= nil then
			playerTrackers[player] = nil
			tracker.destroy()
		end
	end))
	for _, player in Players:GetPlayers() do
		trackPlayer(player)
	end
	RunService:BindToRenderStep(
		CAMERA_BINDING,
		Enum.RenderPriority.Camera.Value + 2,
		updateCameraVisibility
	)
	rootTrove:Add(function()
		RunService:UnbindFromRenderStep(CAMERA_BINDING)
	end)
	updateCameraVisibility()
end

function CosmeticsVisibility.destroy(): ()
	started = false
	rootTrove:Clean()
	for _, tracker in playerTrackers do
		if tracker ~= nil then
			tracker.destroy()
		end
	end
	table.clear(playerTrackers)
	table.clear(hiddenPlayers)
	currentMode = "Off"
	transparentAccessories = false
	accessoriesFaded = false
	inFirstPerson = false
end

return CosmeticsVisibility
