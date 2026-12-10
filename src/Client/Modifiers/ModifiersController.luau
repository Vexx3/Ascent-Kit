const LogService = game:GetService("LogService")
const Players = game:GetService("Players")

const BlinkClient = require("@SharedNetwork/BlinkClient")
const CameraEffects = require("@Client/Modifiers/Effects/CameraEffects")
const ConfigTypes = require("@Shared/ConfigTypes")
const CosmicClone = require("@Client/Modifiers/Effects/CosmicClone")
const Events = require("@Client/Events")
const ModifierRules = require("@Shared/Modifiers/ModifierRules")
const MovementEffects = require("@Client/Modifiers/Effects/MovementEffects")
const NoStopping = require("@Client/Modifiers/Effects/NoStopping")
const PlayerAttributes = require("@Shared/PlayerAttributes")
const RunController = require("@Client/Towers/RunController")
const ScreenEffects = require("@Client/Modifiers/Effects/ScreenEffects")
const Spectate = require("@Client/Towers/Spectate")
const Trove = require("@Packages/trove")

type Modifier = ConfigTypes.Modifier
type Start = (settings: ConfigTypes.ModifierSettings) -> () -> ()

const EFFECTS: { [string]: Start } = {
	Spin = CameraEffects.spin,
	LowFieldOfView = CameraEffects.lowFieldOfView,
	Earthquake = CameraEffects.earthquake,
	FirstPerson = CameraEffects.firstPerson,
	Blur = ScreenEffects.blur,
	NoColors = ScreenEffects.noColors,
	Darkness = ScreenEffects.darkness,
	TunnelVision = ScreenEffects.tunnelVision,
	InvertedMovement = MovementEffects.invertedMovement,
	LowGravity = MovementEffects.lowGravity,
	NoStopping = NoStopping.start,
	CosmicClone = CosmicClone.start,
}

const localPlayer = Players.LocalPlayer
const trove = Trove.new()
local started = false
local attempting = false
const running: { [string]: (() -> ())? } = {}

const ModifiersController = {}

const function startEffect(modifier: Modifier): () -> ()
	const effect = modifier.effect
	const start = if effect ~= nil then EFFECTS[effect] else nil
	if start == nil then
		return function() end
	end
	const ok, stop = pcall(function()
		return start(modifier.settings or {})
	end)
	if not ok then
		LogService:Warn(
			"The {modifier} modifier could not start: {reason}",
			{ modifier = modifier.key, reason = tostring(stop) }
		)
		return function() end
	end
	return stop
end

const function stopEffect(key: string, stop: () -> ()): ()
	xpcall(stop, function(problem)
		LogService:Warn(
			"The {modifier} modifier could not stop: {reason}",
			{ modifier = key, reason = tostring(problem) }
		)
	end)
end

const function wanted(): { string }
	if not attempting or Spectate.isWatchingOther() then
		return {}
	end
	return ModifierRules.decode(PlayerAttributes.modifiers(localPlayer))
end

const function refresh(): ()
	const keys = wanted()
	for key, stop in running do
		if table.find(keys, key) == nil then
			running[key] = nil
			stopEffect(key, stop)
			Events.modifierEnded:Fire(key)
		end
	end
	for _, key in keys do
		const modifier = ModifierRules.get(key)
		if running[key] == nil and modifier ~= nil then
			running[key] = startEffect(modifier)
			Events.modifierStarted:Fire(key, modifier)
		end
	end
end

const function endAttempt(): ()
	attempting = false
	refresh()
end

function ModifiersController.start(): ()
	if started or not ModifierRules.enabled() then
		return
	end
	started = true

	trove:Add(RunController.runStarted:Connect(function()
		attempting = true
		refresh()
	end))
	trove:Add(BlinkClient.LoadTower.On(endAttempt) :: Trove.Trackable)
	trove:Add(BlinkClient.UnloadTower.On(endAttempt) :: Trove.Trackable)
	trove:Add(PlayerAttributes.changed(localPlayer, "Modifiers"):Connect(refresh))
	trove:Add(Spectate.targetChanged:Connect(refresh))
end

function ModifiersController.destroy(): ()
	if not started then
		return
	end
	started = false
	trove:Clean()
	endAttempt()
end

return ModifiersController
