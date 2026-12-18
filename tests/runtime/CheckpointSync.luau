const Support = require("./Support")
const fs = require("@lune/fs")

const CFrame = Support.engine.CFrame
const Instance = Support.engine.Instance
const Vector3 = Support.engine.Vector3
const CheckpointLimits = Support.load("src/Shared/Towers/CheckpointLimits.luau", {}, {})

const function noop(): () end

const function event(signal: typeof(Support.signal()))
	return {
		On = function(callback: Support.Loaded)
			return signal:Connect(callback).Disconnect
		end,
	}
end

const function fixture()
	const world = Support.service("Workspace")
	world.CurrentCamera = Instance.new("Camera")
	const root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	const humanoid = {
		Health = 100,
		GetState = function()
			return Support.engine.Enum.HumanoidStateType.Running
		end,
	}
	const character = {
		FindFirstChild = function(_self: unknown, name: string): BasePart?
			return if name == "HumanoidRootPart" then root else nil
		end,
		FindFirstChildOfClass = function()
			return humanoid
		end,
	}
	const player = { Character = character, CharacterAdded = Support.signal() }
	const session = {
		currentTower = "Test",
		mode = "AllJumps",
		isLoadingTower = false,
		awaitingReady = false,
	}
	const handlers: { [string]: Support.Loaded } = {}
	const function on(name: string)
		return {
			On = function(callback: Support.Loaded)
				handlers[name] = callback
			end,
		}
	end
	const server = Support.load("src/Server/Towers/AllJumps.luau", {
		["@ServerNetwork/BlinkServer"] = {
			AllJumpsSetCheckpoint = on("set"),
			AllJumpsRemoveCheckpoint = on("remove"),
		},
		["@Shared/Accounts/PlayerCharacter"] = {},
		["@Shared/Towers/CheckpointLimits"] = CheckpointLimits,
		["@Server/Accounts/SessionStore"] = {
			get = function()
				return session
			end,
		},
		["@Shared/Towers/TowerTypes"] = {},
	}, {})
	server.start()

	const source = fs.readFile("src/Client/Towers/AllJumps/AllJumpsController.luau")
	const dependencies: Support.Fakes = {}
	for name in string.gmatch(source, 'require%("([^"]+)"%)') do
		dependencies[name] = {}
	end
	const load = Support.signal()
	const restore = Support.signal()
	const runStarted = Support.signal()
	const buttons = {
		AllJumpsPlace = { Pressed = Support.signal() },
		AllJumpsRemove = { Pressed = Support.signal() },
		AllJumpsTeleport = { Pressed = Support.signal() },
	}
	dependencies["@SharedNetwork/BlinkClient"] = {
		AllJumpsSetCheckpoint = {
			Fire = function(state: Support.Loaded, objects: string?)
				handlers.set(player, state, objects)
			end,
		},
		AllJumpsRemoveCheckpoint = {
			Fire = function()
				handlers.remove(player)
			end,
		},
		AllJumpsRestoreState = event(Support.signal()),
		SavedRunRestore = event(restore),
		UnloadTower = event(Support.signal()),
		LoadTower = event(load),
	}
	dependencies["@Client/Towers/AllJumps/CheckpointAnimations"] = { capture = noop, stop = noop }
	dependencies["@Shared/Accounts/PlayerCharacter"] = { detach = noop }
	dependencies["@Client/ClientObjects"] = {
		getScopes = function()
			return {}
		end,
	}
	dependencies["@Client/Towers/AllJumps/CheckpointButtons"] = { start = noop }
	dependencies["@Shared/SavedRuns/SavedRunSlots"] = { config = noop }
	dependencies["@Shared/Towers/CheckpointLimits"] = CheckpointLimits
	dependencies["@Client/Towers/AllJumps/CheckpointCodec"] = {
		capture = noop,
		encode = function()
			error("a place with saved runs off must not serialize checkpoints")
		end,
	}
	dependencies["@Client/Settings/InputActions"] = {
		get = function(name: string): unknown
			return ((buttons :: unknown) :: Support.Fakes)[name]
		end,
	}
	dependencies["@Shared/Instances"] = { findFrame = noop }
	dependencies["@Shared/PlayerAttributes"] = {
		runMode = function(): string
			return "AllJumps"
		end,
		changed = function()
			return Support.signal()
		end,
	}
	dependencies["@Config/Project"] = { allJumpsMarkerSize = Vector3.one }
	dependencies["@Client/Towers/RunController"] = { runStarted = runStarted }
	dependencies["@Client/UI/Screens"] = { find = noop }
	dependencies["@Config/Settings"] = { checkpointTransparency = 0.5 }
	dependencies["@Packages/signal"] = { new = Support.signal }
	dependencies["@Shared/Towers/TowerAnchor"] = { of = noop }
	dependencies["@Packages/trove"] = { new = Support.trove }
	dependencies["@Config/Visuals"] = {
		allJumpsMarker = {
			color = Support.engine.Color3.new(1, 0, 0),
			material = Support.engine.Enum.Material.Plastic,
		},
	}
	local pending: thread
	const function spawn(callback: () -> ()): thread
		pending = coroutine.create(callback)
		return pending
	end
	const client = Support.loadSource(source, "AllJumpsController", dependencies, {
		GuiService = {},
		Players = { LocalPlayer = player },
		RunService = {},
		UserInputService = { GetFocusedTextBox = noop },
		Workspace = world,
	}, { task = { spawn = spawn } })
	client.start()
	load:Fire({ acronym = "Test", clearsCheckpoints = true, loadId = 2 })
	runStarted:Fire()
	return {
		place = function(index: number)
			root.CFrame = CFrame.new(index, 10, 0)
			buttons.AllJumpsPlace.Pressed:Fire()
		end,
		remove = function()
			buttons.AllJumpsRemove.Pressed:Fire()
		end,
		serverCount = function(): number
			return #server.checkpoints(player, "Test")
		end,
		client = client,
		finishTeleport = function()
			const success, message = coroutine.resume(pending)
			assert(success, tostring(message))
		end,
		root = root,
		restore = restore,
		humanoid = humanoid,
		world = world,
	}
end

do
	const checkpoints = fixture()
	for index = 1, 501 do
		checkpoints.place(index)
	end
	assert(checkpoints.serverCount() == 500, "the server retains its bounded checkpoint history")
	assert(
		checkpoints.client.checkpointCount() == checkpoints.serverCount(),
		"the client and server keep the same checkpoint history after reaching its limit"
	)
	assert(
		#checkpoints.world.AllJumpsHandler:GetChildren() == 500,
		"discarded checkpoints release their marker instances"
	)
	assert(
		checkpoints.world.AllJumpsHandler["1"].CFrame.Position.X == 2
			and checkpoints.world.AllJumpsHandler["500"].CFrame.Position.X == 501,
		"the retained markers are renumbered from the oldest surviving checkpoint to the newest"
	)
	for _ = 1, 500 do
		checkpoints.remove()
	end
	assert(
		checkpoints.client.checkpointCount() == 0 and checkpoints.serverCount() == 0,
		"removing the retained history leaves neither side with a phantom checkpoint"
	)
end

do
	const checkpoints = fixture()
	checkpoints.place(1)
	checkpoints.humanoid.Health = 0
	checkpoints.place(2)
	assert(checkpoints.serverCount() == 1, "the server rejects a dead character's checkpoint")
	assert(
		checkpoints.client.checkpointCount() == 1,
		"a dead character cannot leave a client-only checkpoint behind"
	)
end

do
	const checkpoints = fixture()
	checkpoints.place(1)
	assert(checkpoints.client.teleportTo(1))
	checkpoints.remove()
	checkpoints.root.CFrame = CFrame.new(20, 0, 0)
	checkpoints.finishTeleport()
	assert(
		checkpoints.root.CFrame.Position.X == 20,
		"removing the selected marker cancels its pending teleport"
	)
	checkpoints.place(2)
	checkpoints.restore:Fire({ loadId = 1, checkpoints = {} })
	assert(
		checkpoints.client.checkpointCount() == 1,
		"an old restore cannot clear the current tower's markers"
	)
	checkpoints.restore:Fire({ loadId = 2, checkpoints = {} })
	assert(
		checkpoints.client.checkpointCount() == 0,
		"the current load accepts its saved checkpoints"
	)
end

print(
	"PASS checkpoint synchronization: bounded history, removal, dead characters and late restores"
)

return nil
