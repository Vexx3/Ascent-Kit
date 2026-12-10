const fs = require("@lune/fs")
const luau = require("@lune/luau")
const roblox = require("@lune/roblox")
const task = require("@lune/task")

export type Fakes = { [string]: unknown }

-- What `load` hands back, where a suite gives it stand-ins too partial for the
-- module's own type to accept.
export type Loaded = any

export type Trove = {
	Add: (self: Trove, value: any, method: string?) -> any,
	Extend: (self: Trove) -> Trove,
	Remove: (self: Trove, value: any) -> boolean,
	Clean: (self: Trove) -> (),
	Destroy: (self: Trove) -> (),
}

type Callback = (...any) -> ()

type TroveEntry = { value: any, method: string? }

-- Lune's definitions declare `Instance` alone, and as its own type. The rest is
-- there when a suite runs, and behaves as the engine's does.
type Engine = {
	Instance: typeof(Instance),
	CFrame: typeof(CFrame),
	Vector3: typeof(Vector3),
	Color3: typeof(Color3),
	ColorSequence: typeof(ColorSequence),
	ColorSequenceKeypoint: typeof(ColorSequenceKeypoint),
	NumberSequence: typeof(NumberSequence),
	NumberSequenceKeypoint: typeof(NumberSequenceKeypoint),
	Enum: typeof(Enum),
	UDim2: typeof(UDim2),
}

const engine = (roblox :: unknown) :: Engine

const Support = { roblox = roblox, engine = engine }

const function fillTemplate(message: string, context: Fakes?): string
	return (
		string.gsub(message, "{([%w_]+)}", function(key: string): string
			const value = if context ~= nil then context[key] else nil
			return if value ~= nil then tostring(value) else "{" .. key .. "}"
		end)
	)
end

-- A loaded module has no static type: `any` here is the one place the suites
-- cross from checked code into code Lune compiles as they run.
function Support.loadSource(
	source: string,
	debugName: string,
	dependencies: Fakes,
	services: Fakes,
	extra: Fakes?
): any
	local environment: { [string]: any }
	const logService = {
		Warn = function(_self: unknown, message: string, context: Fakes?)
			environment.warn(fillTemplate(message, context))
		end,
		Info = function() end,
		Output = function() end,
	}
	environment = {
		game = {
			GetService = function(_self: unknown, name: string): unknown
				if name == "LogService" and services[name] == nil then
					return logService
				end
				return assert(services[name], name)
			end,
		},
		require = function(name: string): unknown
			return assert(dependencies[name], name)
		end,
		Instance = engine.Instance,
		CFrame = engine.CFrame,
		Vector3 = engine.Vector3,
		Color3 = engine.Color3,
		ColorSequence = engine.ColorSequence,
		ColorSequenceKeypoint = engine.ColorSequenceKeypoint,
		NumberSequence = engine.NumberSequence,
		NumberSequenceKeypoint = engine.NumberSequenceKeypoint,
		Enum = engine.Enum,
		warn = function() end,
	}
	if extra ~= nil then
		for key, value in extra do
			environment[key] = value
		end
	end
	return luau.load(
		source,
		{ debugName = debugName, environment = environment, injectGlobals = true }
	)()
end

-- The engine refuses to build a service; Lune builds one for a suite to fill, and
-- the caller says which it is.
function Support.service(className: string): any
	return roblox.Instance.new(className)
end

function Support.child(parent: Instance, name: string): Instance
	return assert(parent:FindFirstChild(name), name)
end

function Support.getProperty(instance: Instance, property: string): unknown
	return ((instance :: unknown) :: Fakes)[property]
end

function Support.setProperty(instance: Instance, property: string, value: unknown): ()
	((instance :: unknown) :: Fakes)[property] = value
end

function Support.load(path: string, dependencies: Fakes, services: Fakes, extra: Fakes?): any
	return Support.loadSource(fs.readFile(path), path, dependencies, services, extra)
end

Support.tags = Support.load("src/Shared/Tags.luau", {}, {}) :: typeof(require("@Shared/Tags"))

Support.instances = Support.load(
	"src/Shared/Instances.luau",
	{ ["@Shared/Tags"] = Support.tags },
	{}
) :: typeof(require("@Shared/Instances"))

Support.clientInput = Support.load("src/Shared/ClientInput.luau", {}, {}) :: typeof(require("@Shared/ClientInput"))

Support.messages = Support.load("src/Config/Messages.luau", { ["@Shared/ConfigTypes"] = {} }, {}) :: typeof(require("@Config/Messages"))

Support.formatting = Support.load("src/Shared/Formatting.luau", {
	["@Config/Messages"] = Support.messages,
	["@Shared/ConfigTypes"] = {},
	["@Config/Project"] = { currencyWord = "Ticket", currencyWordPlural = "Tickets" },
}, {}) :: typeof(require("@Shared/Formatting"))

function Support.groupRanks(groupService: unknown): typeof(require("@Shared/Accounts/GroupRanks"))
	return Support.load("src/Shared/Accounts/GroupRanks.luau", {}, { GroupService = groupService })
end

-- Elo is on for every suite that asks about it; Elo's own suite tests it off.
Support.eloProfile = {
	isEnabled = function(): boolean
		return true
	end,
}

-- The suites test what modifiers do, so they turn on the menu the kit ships off.
Support.modifiersConfig = Support.load(
	"src/Config/Modifiers.luau",
	{ ["@Shared/ConfigTypes"] = {} },
	{}
) :: typeof(require("@Config/Modifiers"))
Support.modifiersConfig.enabled = true

function Support.modifierRules(
	config: unknown?,
	portals: { string }?
): typeof(require("@Shared/Modifiers/ModifierRules"))
	return Support.load("src/Shared/Modifiers/ModifierRules.luau", {
		["@Shared/ConfigTypes"] = {},
		["@Config/Messages"] = Support.messages,
		["@Config/Modifiers"] = if config ~= nil then config else Support.modifiersConfig,
		["@Config/Project"] = { allJumpsEnabled = true },
		["@Shared/Towers/Portals"] = {
			leadsTo = function(name: string): boolean
				return portals == nil or table.find(portals, name) ~= nil
			end,
		},
	}, {})
end

Support.economyFeatures = Support.load("src/Shared/Shop/EconomyFeatures.luau", {
	["@Shared/ConfigTypes"] = {},
	["@Config/Economy"] = {},
	["@Config/GamePasses"] = {},
	["@Config/Worlds"] = {},
}, {}) :: typeof(require("@Shared/Shop/EconomyFeatures"))

const function allowAll()
	return {
		allow = function(): boolean
			return true
		end,
	}
end
Support.cooldown = { every = allowAll, burst = allowAll }

function Support.signal()
	const callbacks: { [Callback]: boolean } = {}
	return {
		Connect = function(_self: unknown, callback: Callback)
			callbacks[callback] = true
			return {
				Disconnect = function()
					callbacks[callback] = nil
				end,
			}
		end,
		Fire = function(_self: unknown, ...: any)
			for callback in callbacks do
				callback(...)
			end
		end,
	}
end

const function cleanupOne(entry: TroveEntry): ()
	const value, method = entry.value, entry.method
	-- Tested apart from `value`: narrowing `any` leaves the solver an error type.
	const kind = type(value)
	const members = value :: Fakes
	if kind == "function" then
		value()
	elseif kind == "thread" then
		task.cancel(value)
	elseif method ~= nil then
		value[method](value)
	elseif kind == "table" and members.Clean ~= nil then
		value:Clean()
	elseif members.Disconnect ~= nil then
		value:Disconnect()
	else
		value:Destroy()
	end
end

function Support.trove(): Trove
	const entries: { TroveEntry } = {}

	const function clean(): ()
		for index = #entries, 1, -1 do
			const entry = entries[index]
			entries[index] = nil
			cleanupOne(entry)
		end
	end

	local trove: Trove
	trove = {
		Add = function(_self: Trove, value: any, method: string?): any
			table.insert(entries, { value = value, method = method })
			return value
		end,
		Extend = function(self: Trove): Trove
			return self:Add(Support.trove())
		end,
		Remove = function(_self: Trove, value: any): boolean
			for index = #entries, 1, -1 do
				if entries[index].value == value then
					cleanupOne(table.remove(entries, index) :: TroveEntry)
					return true
				end
			end
			return false
		end,
		Clean = clean,
		Destroy = clean,
	}
	return trove
end

function Support.difficulty(towersConfig: unknown): typeof(require("@Shared/Towers/Difficulty"))
	return Support.load("src/Shared/Towers/Difficulty.luau", {
		["@Shared/ConfigTypes"] = {},
		["@Shared/Towers/TowerTypes"] = {},
		["@Config/Towers"] = towersConfig,
	}, {
		Workspace = {
			FindFirstChild = function()
				return nil
			end,
		},
	})
end

-- One table apiece: `table.create(count, {})` would hand every rating the same one.
function Support.blankDifficulties(count: number): { {} }
	const difficulties: { {} } = {}
	for index = 1, count do
		difficulties[index] = {}
	end
	return difficulties
end

function Support.ratings(first: number, count: number)
	return {
		ratingRange = function(): (number, number)
			return first, first + count - 1
		end,
	}
end

return Support
