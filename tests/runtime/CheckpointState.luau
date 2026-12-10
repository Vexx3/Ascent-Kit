const Support = require("./Support")

const CFrame = Support.engine.CFrame
const Vector3 = Support.engine.Vector3

type Fake = {
	ClassName: string,
	Name: string,
	Parent: Fake?,
	AssemblyLinearVelocity: Vector3,
	AssemblyAngularVelocity: Vector3,
	pivot: CFrame,
	Health: number?,
	WalkSpeed: number?,
	JumpPower: number?,
	Value: number?,
	IsA: (self: Fake, class: string) -> boolean,
	GetChildren: (self: Fake) -> { Fake },
	GetDescendants: (self: Fake) -> { Fake },
	QueryDescendants: (self: Fake, selector: string) -> { Fake },
	FindFirstChildOfClass: (self: Fake, class: string) -> Fake?,
	GetPivot: (self: Fake) -> CFrame,
	PivotTo: (self: Fake, pivot: CFrame) -> (),
	Destroy: (self: Fake) -> (),
}

type Boost = {
	type: string,
	mode: string,
	power: number,
	duration: number,
	startTime: number,
	timeLeft: number,
	priority: number?,
}

type Job = { callback: (...unknown) -> (), arguments: { [number]: unknown, n: number } }

type KeyState = {
	id: string,
	active: boolean,
	cooldown: boolean,
	used: boolean,
	startTimer: number?,
	returnKey: (self: Key) -> (),
}

type Key = {
	instance: Fake?,
	originalCFrame: CFrame?,
	hitbox: { CanTouch: boolean }?,
	config: { Timer: number },
	timerBillboard: { Enabled: boolean },
	__private: KeyState,
}

type Door = {
	hitbox: { Position: Vector3 },
	config: { RequiredKeys: number },
	__private: { unlocked: boolean, usedKeys: { unknown }, unlockDoor: (self: Door) -> () },
}

const everything: { Fake } = {}

const CLASSES: { [string]: { [string]: boolean? }? } = {
	NumberValue = { NumberValue = true },
	Humanoid = { Humanoid = true },
	Model = { Model = true, PVInstance = true },
	Part = { Part = true, BasePart = true, PVInstance = true },
	Folder = { Folder = true },
}

const function new(className: string, name: string?, parent: Fake?): Fake
	const object: Fake = {
		ClassName = className,
		Name = name or className,
		Parent = parent,
		AssemblyLinearVelocity = Vector3.new(0, 0, 0),
		AssemblyAngularVelocity = Vector3.new(0, 0, 0),
		pivot = CFrame.new(0, 0, 0),
		IsA = function(_self: Fake, class: string): boolean
			const classes = CLASSES[className]
			return classes ~= nil and classes[class] == true
		end,
		GetChildren = function(self: Fake): { Fake }
			const children: { Fake } = {}
			for _, other in everything do
				if other.Parent == self then
					table.insert(children, other)
				end
			end
			return children
		end,
		GetDescendants = function(self: Fake): { Fake }
			const found: { Fake } = {}
			for _, child in self:GetChildren() do
				table.insert(found, child)
				for _, deeper in child:GetDescendants() do
					table.insert(found, deeper)
				end
			end
			return found
		end,
		QueryDescendants = function(self: Fake, selector: string): { Fake }
			const wanted = string.match(selector, "^#(.+)$")
			const found: { Fake } = {}
			for _, descendant in self:GetDescendants() do
				if descendant.Name == wanted then
					table.insert(found, descendant)
				end
			end
			return found
		end,
		FindFirstChildOfClass = function(self: Fake, class: string): Fake?
			for _, child in self:GetChildren() do
				if child.ClassName == class then
					return child
				end
			end
			return nil
		end,
		GetPivot = function(self: Fake): CFrame
			return self.pivot
		end,
		PivotTo = function(self: Fake, pivot: CFrame)
			self.pivot = pivot
		end,
		Destroy = function(self: Fake)
			self.Parent = nil
		end,
	}
	table.insert(everything, object)
	return object
end

const function near(a: number, b: number): boolean
	return math.abs(a - b) < 0.1
end

const function samePlace(a: CFrame, b: CFrame): boolean
	return (a.Position - b.Position).Magnitude < 1e-3
end

const function characterManager()
	const active: { Boost } = {}
	const manager = {}
	function manager:GetActiveBoosts()
		return active
	end
	function manager:IsBoostInfinite(boost: Boost): boolean
		return boost.duration <= 0 or boost.duration >= 10 ^ 10
	end
	function manager:StartBoost(data: Boost)
		for _, boost in active do
			if boost.type == data.type and boost.mode == data.mode then
				boost.duration = data.duration
				boost.startTime = os.clock()
				boost.timeLeft = data.duration
				return
			end
		end
		data.priority = #active + 1
		table.insert(active, data)
	end
	function manager:RemoveBoost(boost: Boost)
		const index = table.find(active, boost)
		if index ~= nil then
			table.remove(active, index)
		end
	end
	return manager, active
end

const function boost(kind: string, mode: string, duration: number, startedAgo: number): Boost
	return {
		type = kind,
		mode = mode,
		power = 32,
		duration = duration,
		startTime = os.clock() - startedAgo,
		timeLeft = duration - startedAgo,
	}
end

const pending: { Job } = {}
const task = {
	spawn = function(callback: (...unknown) -> (), ...: unknown)
		table.insert(pending, { callback = callback, arguments = table.pack(...) })
	end,
	wait = function() end,
}
const function runPending(): ()
	while #pending > 0 do
		const job = table.remove(pending, 1) :: Job
		job.callback(table.unpack(job.arguments, 1, job.arguments.n))
	end
end

const tweens = {
	Create = function(_self: unknown, instance: Support.Fakes, _info: unknown, goal: Support.Fakes)
		return {
			Play = function()
				for key, value in goal do
					instance[key] = value
				end
			end,
		}
	end,
}

const places = Support.load("src/Client/Towers/AllJumps/CheckpointPlaces.luau", {}, {})

const function load(
	path: string,
	framework: Support.Fakes,
	clientObjects: Support.Fakes,
	players: Support.Fakes
): Support.Loaded
	return Support.load(path, {
		["@Client/ClientObjects"] = clientObjects,
		["@Client/ClientObjects/Framework"] = framework,
		["@Client/Towers/AllJumps/CheckpointPlaces"] = places,
	}, { Players = players, TweenService = tweens }, {
		task = task,
		Instance = { new = new },
		TweenInfo = {
			new = function(...: unknown)
				return { ... }
			end,
		},
	})
end

do
	const manager, active = characterManager()
	const character = new("Model", "Character")
	const humanoid = new("Humanoid", "Humanoid", character)
	humanoid.Health = 100
	humanoid.WalkSpeed = 16
	humanoid.JumpPower = 50
	const Boosts = load(
		"src/Client/Towers/AllJumps/CheckpointBoosts.luau",
		{ CharacterManager = manager, waitForCharacterSetupAsync = function() end },
		{},
		{ LocalPlayer = { Character = character } }
	)

	table.insert(active, boost("Speed", "Default", 5, 2))
	table.insert(active, boost("Jump", "Pad", 0, 1))
	table.insert(active, boost("Gravity", "Default", 0, 1))
	table.insert(active, boost("Low", "Default", 1, 0.99))
	const snapshot = Boosts.capture(humanoid)
	assert(#snapshot.boosts == 2, "a pad's boost and one all but over are left out")
	const speed, gravity = snapshot.boosts[1], snapshot.boosts[2]
	assert(speed.data.type == "Speed" and near(speed.left, 3), "a timed boost keeps its time left")
	assert(gravity.data.type == "Gravity" and gravity.left == nil, "an infinite boost stays one")

	table.clear(active)
	const pad = boost("Jump", "Pad", 0, 1)
	table.insert(active, pad)
	table.insert(active, boost("Later", "Default", 5, 0))
	Boosts.restore(snapshot, character)
	runPending()
	const byType: { [string]: Boost? } = {}
	for _, running in active do
		byType[running.type] = running
	end
	assert(byType.Later == nil, "a boost picked up after the checkpoint ends")
	assert(byType.Jump == pad, "a pad's boost is the pad's to end")
	assert(
		byType.Speed ~= nil and near(byType.Speed.duration, 3),
		"it runs for the time it had left"
	)
	assert(
		byType.Gravity ~= nil and byType.Gravity.duration == 0,
		"an infinite one comes back infinite"
	)
	assert(speed.data.priority == nil, "the snapshot is copied, not handed over")

	Boosts.restore(snapshot, character)
	runPending()
	local speeds = 0
	for _, running in active do
		if running.type == "Speed" then
			speeds += 1
		end
	end
	assert(speeds == 1, "loading a checkpoint twice refreshes rather than adds")

	table.clear(active)
	const value = new("NumberValue", "SpeedBoost", humanoid)
	value.Value = 4
	humanoid.WalkSpeed = 30
	const legacy = Boosts.capture(humanoid)
	assert(#legacy.legacy == 1 and legacy.legacy[1].left == 4, "a v5 boost keeps its time left")

	value:Destroy()
	humanoid.WalkSpeed = 16
	const jump = new("NumberValue", "JumpBoost", humanoid)
	jump.Value = 3
	Boosts.restore(legacy, character)
	runPending()
	assert(jump.Parent == nil, "a v5 boost from after the checkpoint goes")
	assert(humanoid.WalkSpeed == 16, "a remade v5 boost runs out here, as its booster's would")

	const first = new("NumberValue", "SpeedBoost", humanoid)
	first.Value = 7
	const second = new("NumberValue", "SpeedBoost", humanoid)
	second.Value = 7
	const made = #everything
	Boosts.restore(legacy, character)
	runPending()
	assert(first.Value == 4 and second.Value == 4, "every running value is set back")
	assert(#everything == made, "no value is made while one is running")
	assert(humanoid.WalkSpeed == 30, "the speed it gave comes back with it")
end

do
	const activeKeys: { string } = {}
	const function key(id: string, timer: number): Key
		return {
			instance = new("Model", "Key"),
			config = { Timer = timer },
			timerBillboard = { Enabled = false },
			__private = {
				id = id,
				active = false,
				cooldown = false,
				used = false,
				returnKey = function(self: Key)
					self.__private.active = false
					self.__private.startTimer = nil
					self.__private.cooldown = true
					table.remove(activeKeys, table.find(activeKeys, id))
				end,
			},
		}
	end
	const held, later, used = key("held", 10), key("later", 0), key("used", 0)
	const cache = {
		keys = { held = held, later = later, used = used },
		doors = {},
		activeKeys = activeKeys,
	}
	held.__private.active = true
	held.__private.startTimer = os.clock() - 3
	table.insert(activeKeys, "held")
	used.__private.used = true
	const Keys = load("src/Client/Towers/AllJumps/CheckpointKeys.luau", {
		keyCache = function(scope)
			return scope.keys
		end,
	}, {
		getScopes = function()
			return { { keys = cache } }
		end,
	}, {})
	const snapshot = Keys.capture()
	assert(snapshot[1].keys.used.used, "a used key is remembered as used")

	held.__private.returnKey(held)
	later.__private.active = true
	table.insert(activeKeys, "later")
	Keys.restore(snapshot)
	assert(
		held.__private.active and table.find(activeKeys, "held") ~= nil,
		"a held key is held again"
	)
	assert(not held.__private.cooldown, "past the cooldown after it went back")
	const startedAt = assert(held.__private.startTimer, "a held key keeps its timer")
	assert(near(os.clock() - startedAt, 3), "with the time it had left")
	assert(held.timerBillboard.Enabled, "and its timer shows")
	assert(not later.__private.active, "a key picked up after the checkpoint goes back")
end

do
	const cache = { morpherButtons = {}, currentMorpherButtons = {} }
	const function button()
		const entry = {}
		entry.activate = function()
			cache.currentMorpherButtons.m = entry
			entry.timerData = { startTime = os.clock() }
		end
		return entry
	end
	const first, second = button(), button()
	cache.morpherButtons.m = { first, second }
	const Morphers = load("src/Client/Towers/AllJumps/CheckpointMorphers.luau", {
		morpherCache = function(scope)
			return scope.morphers
		end,
	}, {
		getScopes = function()
			return { { morphers = cache } }
		end,
	}, {})

	const atDefault = Morphers.capture()
	first.activate()
	first.timerData.startTime = os.clock() - 2
	const morphed = Morphers.capture()

	second.activate()
	Morphers.restore(morphed)
	assert(cache.currentMorpherButtons.m == first, "the morph comes back to the button it was")
	assert(near(os.clock() - first.timerData.startTime, 2), "with the time it had left")

	Morphers.restore(atDefault)
	assert(
		first.timerData.startTime == -math.huge,
		"a timed morph from after the checkpoint runs out"
	)

	table.clear(first)
	cache.currentMorpherButtons.m = second
	Morphers.restore(morphed)
	assert(cache.currentMorpherButtons.m == second, "a cleared button is skipped")
end

do
	const root = new("Folder", "ClientParts")
	const spawner = new("Model", "PushboxSpawnButton", root)
	local spawned = 0
	const function spawn()
		spawned += 1
		for _, child in spawner:GetChildren() do
			if child.Name == "Pushbox" then
				child:Destroy()
			end
		end
		new("Part", "Body", new("Model", "Pushbox", spawner))
	end
	const v5Spawner = new("Model", "Pushbox Spawner", root)
	const v5Box = new("Part", "Pushbox", v5Spawner)
	const Pushboxes = load("src/Client/Towers/AllJumps/CheckpointPushboxes.luau", {
		pushboxSpawners = function(scope)
			return scope.spawners
		end,
	}, {
		getScopes = function()
			return { { spawners = { [spawner] = spawn } } }
		end,
		getObjectRoots = function()
			return root, nil
		end,
	}, {})

	const none = Pushboxes.capture()
	spawn()
	const box = spawner:GetChildren()[1]
	const placed = CFrame.new(10, 5, 0)
	box:PivotTo(placed)
	v5Box:PivotTo(CFrame.new(-4, 5, 0))
	const snapshot = Pushboxes.capture()
	assert(
		#snapshot.spawners == 1 and #snapshot.boxes == 1,
		"a v6 box is its spawner's, not counted twice"
	)

	box:PivotTo(CFrame.new(30, 5, 0))
	const body = box:GetChildren()[1]
	body.AssemblyLinearVelocity = Vector3.new(0, 0, 20)
	Pushboxes.restore(snapshot)
	assert(samePlace(box:GetPivot(), placed), "a pushed box comes back")
	assert(body.AssemblyLinearVelocity.Magnitude == 0, "and stands still")

	box:Destroy()
	Pushboxes.restore(snapshot)
	const respawned = spawner:GetChildren()[1]
	assert(spawned == 2 and respawned ~= nil, "a box gone since is spawned again")
	assert(samePlace(respawned:GetPivot(), placed), "where the checkpoint had it")

	Pushboxes.restore(none)
	local left = 0
	for _, child in spawner:GetChildren() do
		if child.Name == "Pushbox" then
			left += 1
		end
	end
	assert(left == 0, "a box spawned after the checkpoint is taken away")

	v5Box:Destroy()
	const replacement = new("Part", "Pushbox", v5Spawner)
	Pushboxes.restore(snapshot)
	assert(
		samePlace(replacement:GetPivot(), CFrame.new(-4, 5, 0)),
		"the box that replaced it is moved"
	)

	const sibling = new("Part", "Pushbox", v5Spawner)
	const sharedParent = Pushboxes.capture()
	replacement:Destroy()
	sibling:Destroy()
	const other = new("Part", "Pushbox", v5Spawner)
	other:PivotTo(placed)
	Pushboxes.restore(sharedParent)
	assert(
		samePlace(other:GetPivot(), placed),
		"two boxes under one parent cannot be used as replacements for each other"
	)
end

do
	const function towerKeys()
		const activeKeys: { string } = {}
		local opened = false
		const function key(id: string, x: number): Key
			return {
				instance = new("Model", "Key"),
				originalCFrame = CFrame.new(x, 5, 0),
				hitbox = { CanTouch = true },
				config = { Timer = 10 },
				timerBillboard = { Enabled = false },
				__private = {
					id = id,
					active = false,
					cooldown = false,
					used = false,
					returnKey = function(self: Key)
						self.__private.active = false
						const index = table.find(activeKeys, id)
						if index ~= nil then
							table.remove(activeKeys, index)
						end
					end,
				},
			}
		end
		const door: Door = {
			hitbox = { Position = Vector3.new(50, 5, 0) },
			config = { RequiredKeys = 1 },
			__private = {
				unlocked = false,
				usedKeys = {},
				unlockDoor = function(self: Door)
					self.__private.unlocked = #self.__private.usedKeys >= self.config.RequiredKeys
					opened = self.__private.unlocked
				end,
			},
		}
		const cache = {
			keys = { a = key("a", 10), b = key("b", 20) },
			doors = { d = door },
			activeKeys = activeKeys,
		}
		return cache, function()
			return opened
		end
	end

	const scopes: { Support.Fakes } = {}
	const Keys = load("src/Client/Towers/AllJumps/CheckpointKeys.luau", {
		keyCache = function(scope)
			return scope.keys
		end,
	}, {
		getScopes = function()
			return scopes
		end,
	}, {})

	const before = towerKeys()
	scopes[1] = { keys = before }
	const held = before.keys.a.__private
	held.active = true
	held.startTimer = os.clock() - 4
	table.insert(before.activeKeys, "a")
	before.keys.b.__private.used = true
	before.doors.d.__private.unlocked = true
	const encoded = Keys.encode(Keys.capture(), CFrame.identity)

	const after, opened = towerKeys()
	scopes[1] = { keys = after }
	Keys.restore(Keys.decode(encoded, CFrame.identity))
	const carried = after.keys.a.__private
	const carriedAt = assert(carried.startTimer, "a carried key keeps its timer")
	assert(
		carried.active and near(os.clock() - carriedAt, 4),
		"a held key is held again in a new tower"
	)
	assert(
		after.keys.b.__private.used and after.keys.b.instance == nil,
		"a used key is spent again"
	)
	assert(opened(), "and the door it opened opens again")
	assert(Keys.decode("not a table", CFrame.identity) == nil, "anything else decodes to nothing")
end

do
	const function towerBoxes(anchor: CFrame)
		const root = new("Folder", "ClientParts")
		const spawner = new("Model", "PushboxSpawnButton", root)
		spawner.pivot = anchor * CFrame.new(0, 0, 30)
		const function spawn()
			new("Part", "Body", new("Model", "Pushbox", spawner))
		end
		return root, spawner, spawn
	end

	local root, spawner, spawn = towerBoxes(CFrame.identity)
	const scopes = { { spawners = { [spawner] = spawn } } }
	const Pushboxes = load("src/Client/Towers/AllJumps/CheckpointPushboxes.luau", {
		pushboxSpawners = function(scope)
			return scope.spawners
		end,
	}, {
		getScopes = function()
			return scopes
		end,
		getObjectRoots = function()
			return root, nil
		end,
	}, {})
	spawn()
	spawner:GetChildren()[1]:PivotTo(CFrame.new(4, 5, 30))
	const encoded = Pushboxes.encode(Pushboxes.capture(), CFrame.identity)

	root, spawner, spawn = towerBoxes(CFrame.identity)
	scopes[1] = { spawners = { [spawner] = spawn } }
	Pushboxes.restore(Pushboxes.decode(encoded, CFrame.identity))
	local box = spawner:GetChildren()[1]
	assert(
		box ~= nil and samePlace(box:GetPivot(), CFrame.new(4, 5, 30)),
		"a box is spawned where it was"
	)

	const moved = CFrame.new(100, 0, -40) * CFrame.Angles(0, math.rad(90), 0)
	root, spawner, spawn = towerBoxes(moved)
	scopes[1] = { spawners = { [spawner] = spawn } }
	Pushboxes.restore(Pushboxes.decode(encoded, moved))
	box = spawner:GetChildren()[1]
	assert(
		box ~= nil and samePlace(box:GetPivot(), moved * CFrame.new(4, 5, 30)),
		"a box in a moved tower is spawned where it was in the tower"
	)
end

print("PASS checkpoint state: boosts, keys, morphers and pushboxes, taken and put back")

return nil
