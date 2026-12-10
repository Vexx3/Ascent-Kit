const BlinkServer = require("@ServerNetwork/BlinkServer")
const Cooldown = require("@Server/Cooldown")
const ModifierRules = require("@Shared/Modifiers/ModifierRules")
const PlayerLifecycle = require("@Server/Accounts/PlayerLifecycle")
const SessionStore = require("@Server/Accounts/SessionStore")
const TowerRegistry = require("@Server/Towers/TowerRegistry")
const TowerRush = require("@Server/Towers/TowerRush")
const TowerTypes = require("@Shared/Towers/TowerTypes")
const TowersConfig = require("@Config/Towers")

type Result = BlinkServer.ModifierRunResult

const START_COOLDOWN = 2

const starts = Cooldown.every(START_COOLDOWN)
local started = false

const ModifiersService = {}

const function isHere(target: string): (boolean, boolean)
	if not ModifierRules.offers(target) then
		return false, false
	end
	if TowerRegistry.get(target) ~= nil then
		return true, false
	end
	const rush = TowersConfig.rushes[target]
	if rush == nil or #rush.towers == 0 then
		return false, false
	end
	for _, acronym in rush.towers do
		if TowerRegistry.get(acronym) == nil then
			return false, true
		end
	end
	return true, true
end

const function isBusy(session: TowerTypes.PlayerInfo): boolean
	return session.isLoadingTower or session.touchEventBusy or session.awaitingReady
end

const function startRun(player: Player, request: BlinkServer.ModifierRun): Result
	const session = SessionStore.get(player)
	if session == nil or not ModifierRules.enabled() then
		return "Unavailable"
	end
	const mode: ModifierRules.Mode = if request.allJumps then "AllJumps" else "Normal"
	if not ModifierRules.allowsMode(mode) then
		return "NotAllowedInMode"
	end
	for _, key in request.modifiers do
		if ModifierRules.get(key) == nil then
			return "UnknownModifier"
		end
	end
	const modifiers = ModifierRules.normalize(request.modifiers)
	if #modifiers == 0 then
		return "NoModifiers"
	end
	if ModifierRules.refusedIn(modifiers, mode) ~= nil then
		return "NotAllowedInMode"
	end
	const here, isRush = isHere(request.target)
	if not here then
		return "NotHere"
	end
	if isBusy(session) then
		return "Busy"
	end
	if not starts.allow(player) then
		return "Cooldown"
	end

	if not PlayerLifecycle.beginRunAsync(player, mode, "exited") then
		return "Busy"
	end
	-- Before the load, which publishes them for the client with the rest of
	-- the run.
	SessionStore.update(player, { modifiers = modifiers })
	const fresh = SessionStore.get(player)
	if fresh == nil then
		return "Unavailable"
	end
	if isRush then
		TowerRush.loadTowerRushAsync(fresh, request.target)
	else
		TowerRegistry.loadForPlayerAsync(player, request.target)
	end
	return "Started"
end

function ModifiersService.start(): ()
	if started or not ModifierRules.enabled() then
		return
	end
	started = true
	BlinkServer.StartModifierRun.On(startRun)
end

return ModifiersService
