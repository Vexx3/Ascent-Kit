const Support = require("./Support")

const AREA = { id = "Ring1", name = "Ring 1", placeId = 500 }
const WORLD = { id = "World1", name = "World 1", areas = { AREA } }
const HUB_PLACE = 1

type Store = { values: Support.Fakes, service: Support.Fakes, map: Support.Loaded }

type FakePlayer = {
	Name: string,
	UserId: number,
	Parent: unknown,
	GetJoinData: () -> Support.Fakes,
	Kick: () -> (),
}

type Options = {
	ReservedServerId: string?,
	ReservedServerAccessCode: string?,
	data: Support.Fakes?,
	SetTeleportData: (self: Options, data: Support.Fakes) -> (),
}

type Sent = { player: unknown, error: string?, placeId: number?, options: Options? }

type Server = {
	handlers: { [string]: Support.Loaded },
	sent: { Sent },
	warnings: { string },
	players: { PlayerAdded: typeof(Support.signal()), PlayerRemoving: typeof(Support.signal()) },
	reservedId: () -> string?,
	setLagFree: (towers: { string }) -> (),
	threads: { thread },
	codes: Support.Loaded,
	close: () -> (),
}

const function memoryStore(): Store
	const values: Support.Fakes = {}
	const function copy(value: unknown): unknown
		return if type(value) == "table" then table.clone(value) else value
	end
	const map = {}
	function map.GetAsync(_self: unknown, key: string): unknown
		return copy(values[key])
	end
	function map.SetAsync(_self: unknown, key: string, value: unknown)
		values[key] = copy(value)
	end
	function map.RemoveAsync(_self: unknown, key: string)
		values[key] = nil
	end
	function map.UpdateAsync(_self: unknown, key: string, transform: (unknown) -> unknown): unknown
		const value = transform(copy(values[key]))
		if value ~= nil then
			values[key] = copy(value)
		end
		return copy(values[key])
	end
	return {
		values = values,
		map = map,
		service = {
			GetHashMap = function()
				return map
			end,
		},
	}
end

local guids = 0
const httpService = {
	GenerateGUID = function()
		guids += 1
		return string.format("%08x-0000-4000-8000-%012x", guids, guids)
	end,
}

const function player(userId: number, joinData: Support.Fakes?): FakePlayer
	return {
		Name = `Player{userId}`,
		UserId = userId,
		Parent = nil,
		GetJoinData = function(): Support.Fakes
			return joinData or {}
		end,
		Kick = function() end,
	}
end

const function messages()
	const personalServers: { [string]: string } = {}
	for _, key in
		{
			"notEnabled",
			"passRequired",
			"alreadyInside",
			"creating",
			"createFailed",
			"codeCreateFailed",
			"codeInvalid",
			"codeJoinsClosed",
			"codeExpired",
			"alreadyInThatServer",
			"destinationGone",
			"lastServerGone",
			"ownerLeftKick",
			"ownerLeft",
			"ownerReturned",
			"notTheOwner",
			"sharingAlreadyOn",
			"sharingAlreadyOff",
			"sharingEnabled",
			"sharingEnableFailed",
			"sharingDisabled",
			"sharingDisableFailed",
		}
	do
		personalServers[key] = key
	end
	return {
		personalServers = personalServers,
		teleports = { dataStillLoading = "loading" },
		teleportMenu = { invalidCode = "invalid" },
	}
end

-- One game server: its own PrivateServerId and players, sharing one MemoryStore
-- with every other, as places in one experience do.
const function server(
	store: Store,
	privateServerId: string,
	placeId: number,
	present: { FakePlayer }
): Server
	const playersService = {
		PlayerAdded = Support.signal(),
		PlayerRemoving = Support.signal(),
	}
	function playersService.GetPlayers()
		return present
	end
	function playersService.GetPlayerByUserId(_self: unknown, userId: number): FakePlayer?
		for _, each in present do
			if each.UserId == userId then
				return each
			end
		end
		return nil
	end
	for _, each in present do
		each.Parent = playersService
	end

	const warnings: { string } = {}
	const services: Support.Fakes = {
		LogService = {
			Warn = function(_self: unknown, text: string)
				table.insert(warnings, text)
			end,
		},
		HttpService = httpService,
		MemoryStoreService = store.service,
		Players = playersService,
	}
	local close: () -> () = function() end
	const dataModel = {
		PrivateServerId = privateServerId,
		PrivateServerOwnerId = 0,
		PlaceId = placeId,
		GetService = function(_self: unknown, name: string): unknown
			return assert(services[name], name)
		end,
		BindToClose = function(_self: unknown, callback: () -> ())
			close = callback
		end,
	}
	const threads: { thread } = {}
	const function spawn(callback: (...unknown) -> (), ...: unknown): thread
		const thread = coroutine.create(callback)
		table.insert(threads, thread)
		const ok, problem = coroutine.resume(thread, ...)
		assert(ok, tostring(problem))
		return thread
	end
	const scheduler = {
		spawn = spawn,
		wait = coroutine.yield,
		delay = function() end,
	}
	const instanceLibrary = {
		new = function(className: string)
			assert(className == "TeleportOptions", className)
			const options = {}
			function options.SetTeleportData(self, data)
				self.data = data
			end
			return options
		end,
	}

	const ServerCodes = Support.load("src/Server/Teleport/PersonalServers/ServerCodes.luau", {
		["@Shared/Teleport/LagFree"] = { MAX_LENGTH = 32, MAX_TOWERS = 64 },
		["@Shared/Teleport/PersonalServerCode"] = { length = 16 },
	}, services, { game = dataModel, task = scheduler })

	const sent: { Sent } = {}
	local reservedId: string? = nil
	const teleports = {
		isReservedServer = function()
			return dataModel.PrivateServerId ~= "" and dataModel.PrivateServerOwnerId == 0
		end,
		notify = function() end,
		notifyError = function(who: unknown, text: string)
			table.insert(sent, { player = who, error = text })
		end,
		canEnter = function()
			return true
		end,
		findDestination = function(
			_self: unknown,
			worldId: string,
			areaId: string
		): (typeof(WORLD)?, typeof(AREA)?)
			if worldId == WORLD.id and areaId == AREA.id then
				return WORLD, AREA
			end
			return nil, nil
		end,
		teleportAsync = function(who: unknown, destination: number, options: Options)
			table.insert(sent, { player = who, placeId = destination, options = options })
		end,
		runRequest = function(_who: unknown, callback: () -> ())
			callback()
		end,
		setReservedServerId = function(id: string?)
			reservedId = id
		end,
	}

	local lagFreeTowers: { string } = {}
	const handlers: { [string]: Support.Loaded } = {}
	const function event(name: string)
		return {
			On = function(callback: Support.Loaded)
				handlers[name] = callback
			end,
			Fire = function() end,
		}
	end
	const blink: Support.Fakes = {}
	for _, name in
		{
			"RequestPersonalServer",
			"JoinPersonalServer",
			"GetPersonalServerSettingsState",
			"GetLastPersonalServer",
			"RejoinLastPersonalServer",
			"SetPersonalServerSharing",
			"RegeneratePersonalServerCode",
			"PersonalServerSettingsStateUpdate",
		}
	do
		blink[name] = event(name)
	end

	const service = Support.load(
		"src/Server/Teleport/PersonalServers/PersonalServersService.luau",
		{
			["@Shared/Accounts/AccountData"] = {
				Server = {
					GetState = function()
						return "Ready"
					end,
					Owns = function()
						return true
					end,
				},
			},
			["@ServerNetwork/BlinkServer"] = blink,
			["@Shared/ConfigTypes"] = {},
			["@Server/Cooldown"] = {
				every = function()
					return {
						allow = function()
							return true
						end,
					}
				end,
			},
			["@Shared/Shop/EconomyFeatures"] = {
				personalServersEnabled = function()
					return true
				end,
				personalServersPass = function()
					return nil
				end,
				personalServersFree = function()
					return true
				end,
			},
			["@Shared/Formatting"] = {
				formatCooldown = function()
					return "10 minutes"
				end,
				fill = function(template: string): string
					return template
				end,
			},
			["@Shared/Teleport/LagFree"] = {
				choose = function()
					return lagFreeTowers, nil
				end,
			},
			["@Server/Teleport/PersonalServers/LagFreeService"] = {
				towers = function()
					return nil
				end,
				refreshAsync = function() end,
			},
			["@Config/Messages"] = messages(),
			["@Shared/Teleport/PersonalServerCode"] = {
				length = 16,
				normalize = function(code: string): string
					return code
				end,
			},
			["@Server/Teleport/PersonalServers/ServerCodes"] = ServerCodes,
			["@Server/Shutdown/ShutdownService"] = {
				announce = function() end,
				cancel = function() end,
			},
			["@Server/Teleport/TeleportService"] = teleports,
			["@Config/Worlds"] = {
				hubPlaceId = HUB_PLACE,
				personalServers = { ownerLeaveGracePeriod = 600 },
			},
		},
		services,
		{ game = dataModel, task = scheduler, Instance = instanceLibrary }
	)
	service.start()

	return {
		threads = threads,
		codes = ServerCodes,
		close = close,
		handlers = handlers,
		sent = sent,
		warnings = warnings,
		players = playersService,
		reservedId = function()
			return reservedId
		end,
		setLagFree = function(towers: { string })
			lagFreeTowers = towers
		end,
	}
end

const function lastTeleport(
	gameServer: Server
): { placeId: number?, options: Options, data: Support.Fakes }
	const entry = gameServer.sent[#gameServer.sent]
	const options = if entry ~= nil then entry.options else nil
	assert(entry ~= nil and options ~= nil, "a teleport was sent")
	return { placeId = entry.placeId, options = options, data = options.data or {} }
end

const store = memoryStore()
const OWNER, FRIEND = 101, 202

-- Making one: the kit picks the ID, and nothing else names the server.
const owner = player(OWNER)
const lobby = server(store, "", AREA.placeId, { owner })
lobby.setLagFree({ "ToAST" })
lobby.handlers.RequestPersonalServer(owner, WORLD.id, AREA.id, { "ToAST" })
const made = lastTeleport(lobby)
const id = made.options.ReservedServerId
assert(made.placeId == AREA.placeId, "the owner is sent to the Area's place")
assert(type(id) == "string" and id ~= "", "by a reserved server ID")
assert(made.options.ReservedServerAccessCode == nil, "and never by the old access code")
const towers = store.values[`towers:{id}`] :: { string }?
assert(towers ~= nil and towers[1] == "ToAST", "a lag free list is saved under that same ID")
const code = made.data.personalServerCode :: string
const record = store.values[code] :: { privateServerId: string, accessCode: string? }?
assert(record ~= nil and record.privateServerId == id, "and the code finds the server by it")
assert(record.accessCode == nil, "with no access code stored")

-- Arriving: the server recognises itself by game.PrivateServerId, which is the ID.
const stranger = server(store, "some-other-server", AREA.placeId, {
	player(OWNER, {
		TeleportData = { personalServerCode = code, personalServerOwnerUserId = OWNER },
	}),
})
assert(stranger.reservedId() == nil, "a server with another ID ignores the record")

const arriving = player(OWNER, {
	TeleportData = { personalServerCode = code, personalServerOwnerUserId = OWNER },
})
const personal = server(store, id, AREA.placeId, { arriving })
const periodicRenewal = personal.threads[#personal.threads]
assert(personal.reservedId() == id, "the personal server adopts its record and can be rejoined")
assert(
	personal.handlers.GetPersonalServerSettingsState(arriving).inPersonalServer,
	"and tells the owner they are in it"
)

-- Sharing and joining by code from somewhere else.
const shared = personal.handlers.SetPersonalServerSharing(arriving, true)
assert(shared.success and shared.state.code ~= nil, "the owner turns on a share code")
const friend = player(FRIEND)
const elsewhere = server(store, "", HUB_PLACE, { friend })
elsewhere.handlers.JoinPersonalServer(friend, shared.state.code)
const joined = lastTeleport(elsewhere)
assert(joined.options.ReservedServerId == id, "a friend with the code goes to the same server")
assert(joined.placeId == AREA.placeId, "in the same place")

-- Returning: the owner leaves, then rejoins from the hub.
personal.players.PlayerRemoving:Fire(arriving)
const hub = server(store, "", HUB_PLACE, { owner })
assert(hub.handlers.GetLastPersonalServer(owner) ~= nil, "the hub knows where the owner was")
hub.handlers.RejoinLastPersonalServer(owner)
const returned = lastTeleport(hub)
assert(returned.options.ReservedServerId == id, "and sends them back to that server")
assert(returned.data.personalServerRejoin == true, "as a rejoin")

for _, gameServer in { lobby, personal, stranger, elsewhere, hub } do
	assert(#gameServer.warnings == 0, gameServer.warnings[1])
end

do
	const visitor = player(303)
	const lookup = server(store, "", HUB_PLACE, { visitor })
	local reads = 0
	const get = store.map.GetAsync
	store.map.GetAsync = function(self: unknown, key: string)
		reads += 1
		coroutine.yield()
		return get(self, key)
	end
	const request = coroutine.create(function()
		lookup.handlers.GetLastPersonalServer(visitor)
	end)
	assert(coroutine.resume(request))
	for _ = 1, 100 do
		assert(
			lookup.handlers.GetLastPersonalServer(visitor) == nil,
			"overlapping calls return the cached negative answer"
		)
	end
	assert(reads == 1, "overlapping cache misses share a single MemoryStore read")
	assert(coroutine.resume(request))
	assert(
		lookup.handlers.GetLastPersonalServer(visitor) == nil and reads == 1,
		"negative results are cached too"
	)
	store.map.GetAsync = get
end

do
	-- The service's last spawned thread is its periodic renewal loop.
	const renewal = periodicRenewal
	const update = store.map.UpdateAsync
	local pause = true
	store.map.UpdateAsync = function(self: unknown, key: string, transform: (unknown) -> unknown)
		if pause then
			pause = false
			coroutine.yield()
		end
		return update(self, key, transform)
	end
	assert(coroutine.resume(renewal))
	local rotated: Support.Loaded = nil
	const rotation = coroutine.create(function()
		rotated = personal.handlers.RegeneratePersonalServerCode(arriving)
	end)
	assert(coroutine.resume(rotation))
	assert(rotated == nil, "rotation waits for the outstanding renewal")
	assert(coroutine.resume(renewal))
	assert(coroutine.resume(rotation))
	assert(
		rotated.success and rotated.state.code ~= shared.state.code,
		"rotation creates a fresh code"
	)
	assert(personal.codes.readAsync(shared.state.code) == nil, "the old code stays deleted")
	assert(
		personal.codes.updateExistingAsync(shared.state.code, record, 900, true) == "Missing",
		"a delayed renewal cannot recreate a deleted code"
	)
	const newCode = rotated.state.code
	pause = true
	assert(coroutine.resume(renewal))
	local disabledResult: Support.Loaded = nil
	const disabling = coroutine.create(function()
		disabledResult = personal.handlers.SetPersonalServerSharing(arriving, false)
	end)
	assert(coroutine.resume(disabling))
	assert(disabledResult == nil, "disabling sharing also waits for renewal")
	assert(coroutine.resume(renewal))
	assert(coroutine.resume(disabling))
	assert(disabledResult.success, "sharing is disabled after the pending renewal finishes")
	assert(
		personal.codes.updateExistingAsync(newCode, record, 900, true) == "Missing",
		"disabled sharing cannot be reopened by renewal"
	)
	assert(
		personal.handlers.SetPersonalServerSharing(arriving, true).success,
		"sharing can be re-enabled with a fresh code"
	)
	const enabled = personal.handlers.GetPersonalServerSettingsState(arriving).code
	const disabled = table.clone(store.values[enabled] :: Support.Fakes)
	store.values[enabled] = disabled
	store.map.UpdateAsync = update
	-- An external revocation or expiry also cannot be undone by this server.
	disabled.sharingEnabled = false
	assert(
		personal.codes.updateExistingAsync(enabled, record, 900, true) == "Missing",
		"renewal refuses a disabled record"
	)
	assert(disabled.sharingEnabled == false, "revocation remains in storage")
	disabled.sharingEnabled = true
	const claim = personal.codes.claimAsync
	personal.codes.claimAsync = function()
		return nil
	end
	const restored = personal.handlers.RegeneratePersonalServerCode(arriving)
	assert(
		not restored.success and restored.state.code == enabled,
		"a failed rotation restores a code it just disabled"
	)
	personal.codes.claimAsync = function()
		store.values[enabled] = nil
		return nil
	end
	const expired = personal.handlers.RegeneratePersonalServerCode(arriving)
	assert(
		not expired.success and expired.state.code == nil and store.values[enabled] == nil,
		"a failed rotation cannot recreate an expired code"
	)
	personal.codes.claimAsync = claim
	const sharing = personal.handlers.SetPersonalServerSharing(arriving, true)
	const shutdownCode = assert(sharing.state.code, "sharing has an active code before shutdown")
	store.values[shutdownCode] = nil
	personal.close()
	assert(store.values[shutdownCode] == nil, "shutdown renewal cannot recreate an expired code")
end

do
	const key = `owner:{OWNER}`
	const previous = table.clone(record :: Support.Fakes)
	const nextServer = table.clone(previous)
	nextServer.privateServerId = "next-server"
	store.values[key] = previous
	const get, update = store.map.GetAsync, store.map.UpdateAsync
	store.map.GetAsync = function(self: unknown, name: string)
		const read = get(self, name)
		store.values[key] = nextServer
		return read
	end
	store.map.UpdateAsync = function(self: unknown, name: string, transform: (unknown) -> unknown)
		store.values[key] = nextServer
		return update(self, name, transform)
	end
	personal.codes.removeOwnerAsync(previous)
	assert(
		store.values[key] == nextServer,
		"late cleanup from a previous server preserves the owner's newer destination"
	)
	store.map.GetAsync, store.map.UpdateAsync = get, update
end

do
	const isolated = memoryStore()
	isolated.values[code] = record
	const get = isolated.map.GetAsync
	local reading: thread? = nil
	isolated.map.GetAsync = function(self: unknown, key: string)
		if key == code then
			reading = coroutine.running()
			coroutine.yield()
		end
		return get(self, key)
	end
	const ownerOnArrival = player(OWNER, { TeleportData = made.data })
	const present = { ownerOnArrival }
	const destination = server(isolated, id, AREA.placeId, present)
	table.clear(present)
	ownerOnArrival.Parent = nil
	destination.players.PlayerRemoving:Fire(ownerOnArrival)
	assert(coroutine.resume(assert(reading, "arrival is waiting on MemoryStore")))
	const last = destination.codes.readOwnerAsync(OWNER)
	assert(
		last ~= nil and last.closesAt ~= nil,
		"an owner who left during arrival can rejoin in the grace period"
	)
end

print("PASS personal servers: joining, renewal races, revoked codes and bounded owner lookups")

return nil
