const RunService = game:GetService("RunService")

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

const function checkCheckpointProgress(player: Player, session: TowerTypes.PlayerInfo): ()
	const character = player.Character
	if session.currentTower == "" or session.awaitingReady or character == nil then
		lastSamples[player] = nil
		return
	end

	const tower = TowerRegistry.get(session.currentTower)
	if tower == nil then
		return
	end

	const checkpoint: BasePart? = tower.checkpoints[session.currentCheckpoint]
	if checkpoint == nil then
		lastSamples[player] = nil
		return
	end

	const position = character:GetPivot().Position

	const previous = lastSamples[player]
	local from = position
	if
		previous ~= nil
		and previous.character == character
		and previous.loadId == session.loadId
	then
		if (position - previous.position).Magnitude <= MAX_SWEEP_DISTANCE then
			from = previous.position
		end
		previous.position = position
	else
		lastSamples[player] =
			{ position = position, character = character, loadId = session.loadId }
	end

	local target: BasePart? = checkpoint
	while target ~= nil and segmentTouchesPart(from, position, target) do
		SessionStore.advanceCheckpoint(player)
		target = tower.checkpoints[session.currentCheckpoint]
	end
end

const function onStep(deltaTime: number): ()
	elapsedTime += deltaTime
	debug.profilebegin("Ascent_ServerStep")

	const checksTimers = crossedInterval(elapsedTime, deltaTime, ProjectConfig.timerSyncInterval)
	const checksCheckpoints =
		crossedInterval(elapsedTime, deltaTime, ProjectConfig.checkpointInterval)
	SessionStore.incrementTimers(deltaTime, function(player, session)
		if checksTimers and session.currentTower ~= "" and not session.awaitingReady then
			PlayerState.syncTimer(session)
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
