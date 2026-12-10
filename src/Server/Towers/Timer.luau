const RunService = game:GetService("RunService")

const BlinkServer = require("@ServerNetwork/BlinkServer")
const PlayerState = require("@Server/Accounts/PlayerState")
const ProjectConfig = require("@Config/Project")
const SessionStore = require("@Server/Accounts/SessionStore")
const TowerRegistry = require("@Server/Towers/TowerRegistry")
const TowerTypes = require("@Shared/Towers/TowerTypes")

type Sample = { position: Vector3, character: Model, loadId: number }

const MAX_SWEEP_DISTANCE = 200

const lastSamples = setmetatable({} :: { [Player]: Sample? }, { __mode = "k" })
local elapsedTime = 0
local connection: RBXScriptConnection? = nil

const Timer = {}

const function crossedInterval(time: number, deltaTime: number, interval: number): boolean
	const previousBoundary = math.floor((time - deltaTime) / interval)
	const currentBoundary = math.floor(time / interval)
	return currentBoundary > previousBoundary
end

const function clipToSlab(
	enter: number,
	exit: number,
	origin: number,
	delta: number,
	half: number
): (number, number, boolean)
	if math.abs(delta) < 1e-6 then
		return enter, exit, math.abs(origin) <= half
	end

	local first = (-half - origin) / delta
	local second = (half - origin) / delta
	if first > second then
		first, second = second, first
	end

	const narrowedEnter = math.max(enter, first)
	const narrowedExit = math.min(exit, second)
	return narrowedEnter, narrowedExit, narrowedEnter <= narrowedExit
end

const function segmentTouchesPart(from: Vector3, to: Vector3, part: BasePart): boolean
	const start = part.CFrame:PointToObjectSpace(from)
	const finish = part.CFrame:PointToObjectSpace(to)
	const delta = finish - start
	const half = part.Size / 2

	local enter, exit = 0, 1
	local overlaps
	enter, exit, overlaps = clipToSlab(enter, exit, start.X, delta.X, half.X)
	if not overlaps then
		return false
	end
	enter, exit, overlaps = clipToSlab(enter, exit, start.Y, delta.Y, half.Y)
	if not overlaps then
		return false
	end
	enter, exit, overlaps = clipToSlab(enter, exit, start.Z, delta.Z, half.Z)
	return overlaps
end

const function syncTimerIfNeeded(session: TowerTypes.PlayerInfo, deltaTime: number): ()
	if session.currentTower == "" then
		return
	end

	if crossedInterval(session.towerTimer, deltaTime, ProjectConfig.timerSyncInterval) then
		BlinkServer.UpdateTowerTimer.Fire(session.player, session.towerTimer)
	end
end

const function checkCheckpointProgress(player: Player, session: TowerTypes.PlayerInfo): ()
	const character = player.Character
	if session.currentTower == "" or character == nil then
		return
	end

	const tower = TowerRegistry.get(session.currentTower)
	if tower == nil then
		return
	end

	const checkpoint: BasePart? = tower.checkpoints[session.currentCheckpoint]
	if checkpoint == nil then
		return
	end

	const position = character:GetPivot().Position

	const previous = lastSamples[player]
	local from = position
	if
		previous ~= nil
		and previous.character == character
		and previous.loadId == session.loadId
		and (position - previous.position).Magnitude <= MAX_SWEEP_DISTANCE
	then
		from = previous.position
	end

	lastSamples[player] = { position = position, character = character, loadId = session.loadId }

	local target: BasePart? = checkpoint
	while target ~= nil and segmentTouchesPart(from, position, target) do
		SessionStore.advanceCheckpoint(player)
		target = tower.checkpoints[session.currentCheckpoint]
	end
end

const function onStep(deltaTime: number): ()
	elapsedTime += deltaTime
	debug.profilebegin("Ascent_ServerStep")

	SessionStore.incrementTimers(deltaTime)

	const updatesStats = crossedInterval(elapsedTime, deltaTime, ProjectConfig.timerSyncInterval)
	const checksCheckpoints =
		crossedInterval(elapsedTime, deltaTime, ProjectConfig.checkpointInterval)
	SessionStore.forEach(function(player, session)
		syncTimerIfNeeded(session, deltaTime)

		if updatesStats then
			debug.profilebegin("Ascent_UpdatePlayerStats")
			PlayerState.updatePlayerInfoStats(session)
			debug.profileend()
		end

		if checksCheckpoints then
			debug.profilebegin("Ascent_CheckCheckpoints")
			checkCheckpointProgress(player, session)
			debug.profileend()
		end
	end)

	debug.profileend()
end

function Timer.start(): ()
	if connection ~= nil then
		return
	end
	connection = RunService.PreSimulation:Connect(onStep)
end

return Timer
