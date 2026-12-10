const Support = require("./Support")
const Vector3 = Support.engine.Vector3
const CFrame = Support.engine.CFrame

const function plate(z: number)
	return { CFrame = CFrame.new(0, 0, z), Size = Vector3.new(20, 2, 4) }
end

const function fixture(plates: { Support.Loaded }?)
	const step = Support.signal()
	const state = { advanced = 0 }
	const checkpoints = plates or { plate(0) }
	const checkpoint = checkpoints[1]
	state.checkpoint = checkpoint

	const character = { at = Vector3.new(0, 0, -50) }
	function character:GetPivot()
		return CFrame.new(self.at)
	end
	state.character = character

	const session = {
		player = { Name = "Tester", Character = character },
		currentTower = "ToX",
		currentCheckpoint = 1,
		towerTimer = 0,
		loadId = 1,
	}
	state.session = session

	Support.load("src/Server/Towers/Timer.luau", {
		["@ServerNetwork/BlinkServer"] = { UpdateTowerTimer = { Fire = function() end } },
		["@Server/Accounts/PlayerState"] = { updatePlayerInfoStats = function() end },
		["@Config/Project"] = { checkpointInterval = 0.25, timerSyncInterval = 1000 },
		["@Server/Accounts/SessionStore"] = {
			forEach = function(callback)
				callback(session.player, session)
			end,
			incrementTimers = function() end,
			advanceCheckpoint = function()
				state.advanced += 1
				session.currentCheckpoint += 1
			end,
		},
		["@Server/Towers/TowerRegistry"] = {
			get = function()
				return { checkpoints = checkpoints }
			end,
		},
		["@Shared/Towers/TowerTypes"] = {},
	}, { RunService = { PreSimulation = step } }, {
		debug = { profilebegin = function() end, profileend = function() end },
	}).start()

	function state.moveTo(position: Vector3)
		character.at = position
		step:Fire(0.25)
	end

	return state
end

const walked = fixture()
walked.moveTo(Vector3.new(0, 0, -10))
walked.moveTo(Vector3.new(0, 0, 0))
assert(walked.advanced == 1, "standing on a checkpoint must count")

const launched = fixture()
launched.moveTo(Vector3.new(0, 0, -60))
launched.moveTo(Vector3.new(0, 0, 60))
assert(launched.advanced == 1, "crossing a checkpoint between samples must count")

const beside = fixture()
beside.moveTo(Vector3.new(200, 0, -60))
beside.moveTo(Vector3.new(200, 0, 60))
assert(beside.advanced == 0, "passing wide of a checkpoint must not count")

const teleported = fixture()
teleported.moveTo(Vector3.new(0, 0, -5000))
teleported.moveTo(Vector3.new(0, 0, 5000))
assert(teleported.advanced == 0, "a teleport across a tower must not sweep through checkpoints")

const respawned = fixture()
respawned.moveTo(Vector3.new(0, 0, -60))
const fresh = { at = Vector3.new(0, 0, 60) }
function fresh:GetPivot()
	return CFrame.new(self.at)
end
respawned.session.player.Character = fresh
respawned.moveTo(Vector3.new(0, 0, 60))
assert(respawned.advanced == 0, "a respawn must not sweep from the previous character's position")

const angled = fixture()
angled.checkpoint.CFrame = CFrame.new(0, 0, 0) * CFrame.Angles(0, math.rad(45), 0)
angled.moveTo(Vector3.new(-40, 0, -40))
angled.moveTo(Vector3.new(40, 0, 40))
assert(angled.advanced == 1, "a checkpoint laid at an angle must be crossed along its own axes")

const once = fixture()
once.moveTo(Vector3.new(0, 0, -60))
once.moveTo(Vector3.new(0, 0, 60))
once.moveTo(Vector3.new(0, 0, 120))
assert(once.advanced == 1, "crossing once must advance once")

const dropped = fixture({ plate(0), plate(10) })
dropped.moveTo(Vector3.new(0, 0, -60))
dropped.moveTo(Vector3.new(0, 0, 60))
assert(dropped.advanced == 2, "two checkpoints crossed in one sample must both count")

const quick = fixture({ plate(0), plate(100) })
quick.moveTo(Vector3.new(0, 0, -60))
quick.moveTo(Vector3.new(0, 0, 60))
quick.moveTo(Vector3.new(0, 0, 160))
assert(quick.advanced == 2, "a checkpoint crossed right after another must count")

const restarted = fixture({ plate(0), plate(40) })
restarted.moveTo(Vector3.new(0, 0, -60))
restarted.moveTo(Vector3.new(0, 0, 20))
restarted.session.loadId += 1
restarted.session.currentCheckpoint = 1
restarted.moveTo(Vector3.new(0, 0, -60))
assert(restarted.advanced == 1, "a restart's teleport back must not sweep through checkpoints")

print("PASS checkpoint sweeping, teleports, respawns, restarts, angled plates, and near misses")

return nil
