const Support = require("./Support")
const fs = require("@lune/fs")

const path = "src/Server/Accounts/PlayerLifecycle.luau"
const source = fs.readFile(path)
const dependencies: Support.Fakes = {}
for name in string.gmatch(source, 'require%("([^"]+)"%)') do
	dependencies[name] = {}
end

const function check(mode: string, restart: boolean): ()
	const health = Support.signal()
	const died = Support.signal()
	local dead = false
	local restores = 0
	local restarts = 0
	const character = {}
	const humanoid = {
		Parent = character,
		Health = 100,
		MaxHealth = 100,
		Died = died,
		GetPropertyChangedSignal = function()
			return health
		end,
		SetStateEnabled = function() end,
		GetState = function()
			return if dead
				then Support.engine.Enum.HumanoidStateType.Dead
				else Support.engine.Enum.HumanoidStateType.Running
		end,
	}
	function character:FindFirstChildOfClass()
		return humanoid
	end
	const player = { Character = character }
	const session = { currentTower = "ETV6", mode = mode }
	dependencies["@Shared/Instances"] = {
		waitForChildAsync = function()
			return {}
		end,
	}
	dependencies["@Server/Cooldown"] = Support.cooldown
	dependencies["@Server/Accounts/SessionStore"] = {
		get = function()
			return session
		end,
	}
	dependencies["@Server/Towers/TowerRegistry"] = {
		get = function()
			return {}
		end,
	}
	dependencies["@Server/Towers/AllJumps"] = {
		teleportToCheckpoint = function()
			restores += 1
			return true
		end,
	}
	const restartOnDeath = {
		Get = function()
			return restart
		end,
	}
	dependencies["@Shared/Accounts/AccountData"] = {
		Server = {
			GetState = function()
				return "Ready"
			end,
			Get = function()
				return { settings = { restartOnDeath = restartOnDeath } }
			end,
		},
	}
	const code = string.gsub(
		source,
		"return PlayerLifecycle%s*$",
		[[
		return { lifecycle = PlayerLifecycle, monitor = setupHealthMonitoring,
			reset = onPlayerRequestReset, pending = pendingRestartDeaths }
	]]
	)
	const hooks = Support.loadSource(code, path, dependencies, {
		Players = {},
		ServerStorage = {},
		Workspace = {},
	}, { task = require("@lune/task") })
	hooks.lifecycle.restartTowerAsync = function()
		restarts += 1
		return true
	end
	hooks.monitor(player, humanoid, Support.trove())
	if mode == "Normal" then
		humanoid.Health = 0
		health:Fire()
		assert(
			restores == 0 and restarts == (if restart then 1 else 0),
			"Normal keeps its death rules"
		)
		return
	end
	hooks.reset(player)
	assert(restarts == (if restart then 1 else 0), "Roblox reset respects Restart on Death")
	restarts = 0
	humanoid.Health = 0
	health:Fire()
	assert(
		restores == 1 and humanoid.Health == 100 and restarts == 0,
		"a hazard restores the checkpoint"
	)
	assert(hooks.pending[player] == nil, "an intercepted hit cannot queue a later restart")
	dead = true
	died:Fire()
	assert(
		(hooks.pending[player] == session.currentTower) == restart,
		"real death respects the setting"
	)
end

for _, mode in { "Normal", "Practice", "AllJumps" } do
	check(mode, true)
	check(mode, false)
end
print("PASS recoverable hazards, Roblox reset and character death in all run modes")
return nil
