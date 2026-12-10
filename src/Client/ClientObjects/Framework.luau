const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const StarterPlayer = game:GetService("StarterPlayer")

const framework = ReplicatedStorage:WaitForChild("Framework")
const kit = framework:WaitForChild("Kit")
const managers = kit:WaitForChild("Managers")

-- dynamic require: the framework is EToH's, kept whole in static/Framework and
-- reached down its own instance tree, which is how it requires itself too.
const CharacterTypes = require(managers:WaitForChild("CharacterManager"):WaitForChild("TypeDefs"))
const KeyGroupTypes = require(
	kit:WaitForChild("Repository")
		:WaitForChild("Interactables")
		:WaitForChild("KeyGroup")
		:WaitForChild("TypeDefs")
)
const LightingTypes = require(managers:WaitForChild("LightingManager"):WaitForChild("TypeDefs"))
const ScopeTypes = require(managers:WaitForChild("ScopeConstructor"):WaitForChild("TypeDefs"))
const characterManager = require(managers:WaitForChild("CharacterManager"))
const clientObjectManager = require(managers:WaitForChild("ClientObjectManager"))
const flipManager = require(managers:WaitForChild("FlipManager"))
const guiManager = require(managers:WaitForChild("GuiManager"))
const lightingManager = require(managers:WaitForChild("LightingManager"))
const utility = require(kit:WaitForChild("Utility"))

export type Scope = ScopeTypes.Scope
export type LightingConfiguration = LightingTypes.LightingConfiguration
export type BoostData = CharacterTypes.BoostData
export type KeyCache = KeyGroupTypes.Cache
export type Key = KeyGroupTypes.Key

export type MorpherButton = {
	activate: (() -> ())?,
	button: Model?,
	timerData: { startTime: number }?,
}
export type MorpherCache = {
	morpherButtons: { [string]: { MorpherButton } },
	currentMorpherButtons: { [string]: MorpherButton? },
}
type PushboxSpawners = { [Instance]: () -> () }
type Platform = "Keyboard" | "Controller"
type FlipBinds = { [Platform]: Enum.KeyCode | Enum.UserInputType }

const KEY_GROUP_CACHE = "keyGroup_cache"
const MORPHER_CACHE = "Interactables/Morpher"
const PUSHBOX_SPAWN_CACHE = "Interactables/PushboxSpawn"
const MOUNTED_OBJECTS = "mountedCOs"
const CHARACTER_SETUP_TIMEOUT = 5

const Framework = {
	Utility = utility,
	CharacterManager = characterManager,
	ClientObjectManager = clientObjectManager,
	FlipManager = flipManager,
	flipBinds = (flipManager.Binds :: unknown) :: FlipBinds,
	GuiManager = guiManager,
	LightingManager = lightingManager,
}

function Framework.flipTarget(part: BasePart): BasePart?
	if
		not part:HasTag("CanFlip")
		and part:FindFirstChild("CanFlip") == nil
		and flipManager.__callbacks[part] == nil
	then
		return nil
	end
	if part:GetAttribute("Activated") == false or part:HasTag("DoNotFlipPlayer") then
		return nil
	end

	const teleportTo = part:FindFirstChild("TeleToObject")
	if teleportTo == nil then
		return part
	end
	const target = if teleportTo:IsA("ObjectValue") then teleportTo.Value else nil
	return if target ~= nil and target:IsA("BasePart") then target else nil
end

const LEGACY_BOOST_VALUES = { "SpeedBoost", "JumpBoost" }

const LEGACY_BOOST_SETTLE = 0.75

const function applyDefaultHumanoidProperties(): ()
	characterManager:ChangeHumanoidProperty("WalkSpeed", StarterPlayer.CharacterWalkSpeed)
	characterManager:ChangeHumanoidProperty("JumpPower", StarterPlayer.CharacterJumpPower)
	characterManager:ChangeHumanoidProperty("JumpHeight", StarterPlayer.CharacterJumpHeight)
end

function Framework.resetCharacterEffects(): ()
	for _, boost in table.clone(characterManager:GetActiveBoosts()) do
		characterManager:RemoveBoost(boost)
	end

	const character = Players.LocalPlayer.Character
	const humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
	local endedLegacyBoost = false
	if humanoid ~= nil then
		for _, child in humanoid:GetChildren() do
			if table.find(LEGACY_BOOST_VALUES, child.Name) ~= nil then
				child:Destroy()
				endedLegacyBoost = true
			end
		end
	end

	applyDefaultHumanoidProperties()

	if not endedLegacyBoost then
		return
	end
	task.delay(LEGACY_BOOST_SETTLE, applyDefaultHumanoidProperties)
end

const function sharedOf(scope: Scope): { [any]: unknown }?
	return (scope.shared :: unknown) :: { [any]: unknown }?
end

function Framework.keyCache(scope: Scope): KeyCache?
	const shared = sharedOf(scope)
	return if shared ~= nil then shared[KEY_GROUP_CACHE] :: KeyCache? else nil
end

function Framework.morpherCache(scope: Scope): MorpherCache?
	const shared = sharedOf(scope)
	return if shared ~= nil then shared[MORPHER_CACHE] :: MorpherCache? else nil
end

function Framework.pushboxSpawners(scope: Scope): PushboxSpawners?
	const shared = sharedOf(scope)
	return if shared ~= nil then shared[PUSHBOX_SPAWN_CACHE] :: PushboxSpawners? else nil
end

function Framework.releaseMounts(scope: Scope, character: Model): boolean
	const shared = sharedOf(scope)
	const mounted = if shared ~= nil
		then shared[MOUNTED_OBJECTS] :: { [BasePart]: { [Instance]: string } }?
		else nil
	if mounted == nil then
		return false
	end
	local released = false
	for part in mounted do
		if part:IsDescendantOf(character) then
			mounted[part] = nil
			released = true
		end
	end
	return released
end

--[=[
	Waits until CharacterManager has set `character` up, a frame or more after a
	respawn: a boost started before then is dropped with the old character's.
]=]
function Framework.waitForCharacterSetupAsync(character: Model): ()
	character:WaitForChild("PhysicsFixer", CHARACTER_SETUP_TIMEOUT)
end

return Framework
