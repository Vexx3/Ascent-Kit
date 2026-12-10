const Support = require("./Support")

const Instance = Support.engine.Instance

type Store = { values: Support.Fakes, failing: boolean, reads: number, service: Support.Fakes }

const CATALOGUE: { [string]: { area: string } } = {
	ETV5 = { area = "Ring1" },
	ETV6 = { area = "Ring1" },
	ToAST = { area = "Ring1" },
	ToEM = { area = "Ring2" },
}
const RUSHES = { ETR = { towers = { "ETV5", "ETV6" } } }
const RING_1 = { id = "Ring1", name = "Ring 1: Limbo" }

const difficulty = {
	allTowers = function()
		return CATALOGUE
	end,
	towersInArea = function(areaId: string)
		const found: { [string]: { area: string } } = {}
		for acronym, tower in CATALOGUE do
			if tower.area == areaId then
				found[acronym] = tower
			end
		end
		return found
	end,
}

const function loadShared(workspace: Instance, enabled: boolean?): Support.Loaded
	return Support.load("src/Shared/Teleport/LagFree.luau", {
		["@Shared/ConfigTypes"] = {},
		["@Shared/Towers/Difficulty"] = difficulty,
		["@Shared/Formatting"] = Support.formatting,
		["@Config/Messages"] = Support.messages,
		["@Config/Worlds"] = { personalServers = { lagFree = enabled ~= false } },
	}, { Workspace = workspace })
end

const messages = Support.messages.lagFree

do
	const LagFree = loadShared(Instance.new("Folder"))

	const entries = LagFree.split(" toast,, ETV5 ,etv5,  ")
	assert(#entries == 3, "blanks are dropped and each entry trimmed")
	local towers, problem = LagFree.choose(entries, RING_1)
	assert(problem == nil, "a list of this Area's towers is fine")
	assert(
		towers ~= nil and #towers == 2 and towers[1] == "ToAST" and towers[2] == "ETV5",
		"read in any case, spelled as the catalogue spells them, each once"
	)

	towers, problem = LagFree.choose(LagFree.split(""), RING_1)
	assert(towers ~= nil and #towers == 0 and problem == nil, "nothing typed keeps every tower")

	towers, problem = LagFree.choose({ "ToAST", "Nope", "<b>" }, RING_1)
	assert(towers == nil, "a name matching no tower stops it")
	assert(
		problem == Support.formatting.fill(messages.unknown, { Towers = "Nope, &lt;b&gt;" }),
		"naming what matched nothing, escaped"
	)

	towers, problem = LagFree.choose({ "ToAST", "toem" }, RING_1)
	assert(towers == nil, "a tower of another Area stops it")
	assert(
		problem
			== Support.formatting.fill(messages.elsewhere, { Towers = "ToEM", Area = RING_1.name }),
		"naming it and the Area"
	)

	const many = {}
	for index = 1, LagFree.MAX_TOWERS + 1 do
		many[index] = "ETV5"
	end
	towers, problem = LagFree.choose(many, RING_1)
	assert(towers == nil and problem ~= nil, "more names than a message carries stop it")

	assert(
		LagFree.match(string.rep("a", LagFree.MAX_LENGTH + 1)) == nil,
		"a name longer than any acronym matches nothing"
	)

	const Off = loadShared(Instance.new("Folder"), false)
	towers, problem = Off.choose({ "ToAST" }, RING_1)
	assert(
		towers ~= nil and #towers == 0 and problem == nil,
		"a game with it switched off ignores the list"
	)
end

const function memoryStore(): Store
	const store: Store = { values = {}, failing = false, reads = 0, service = {} }
	const map = {
		GetAsync = function(_self: unknown, key: string): unknown
			store.reads += 1
			if store.failing then
				error("MemoryStore is down")
			end
			return store.values[key]
		end,
		SetAsync = function(_self: unknown, key: string, value: unknown)
			if store.failing then
				error("MemoryStore is down")
			end
			store.values[key] = value
		end,
	}
	store.service = {
		GetHashMap = function()
			return map
		end,
	}
	return store
end

const function loadCodes(store: Store, LagFree: Support.Loaded): Support.Loaded
	return Support.load("src/Server/Teleport/PersonalServers/ServerCodes.luau", {
		["@Shared/Teleport/LagFree"] = LagFree,
		["@Shared/Teleport/PersonalServerCode"] = { length = 16 },
	}, { MemoryStoreService = store.service, HttpService = {} })
end

do
	const store = memoryStore()
	const LagFree = loadShared(Instance.new("Folder"))
	const ServerCodes = loadCodes(store, LagFree)

	assert(ServerCodes.saveTowersAsync("ps-1", { "ToAST", "ETV5" }, 60), "a list saves")
	local answered, towers = ServerCodes.readTowersAsync("ps-1")
	assert(answered and towers ~= nil and #towers == 2, "and reads back")

	answered, towers = ServerCodes.readTowersAsync("ps-2")
	assert(answered and towers == nil, "a server never given one keeps every tower")

	const misshapen: { unknown } = {
		"ToAST",
		{},
		{ ToAST = true },
		{ "ToAST", 5 },
		{ string.rep("a", LagFree.MAX_LENGTH + 1) },
	}
	for _, bad in misshapen do
		store.values["towers:ps-3"] = bad
		answered, towers = ServerCodes.readTowersAsync("ps-3")
		assert(answered and towers == nil, "a misshapen list is not believed")
	end

	store.failing = true
	answered, towers = ServerCodes.readTowersAsync("ps-1")
	assert(not answered and towers == nil, "and a read that failed says so")
	assert(not ServerCodes.saveTowersAsync("ps-1", { "ToAST" }, 60), "as does a save")
end

const function place()
	const workspace = Instance.new("Folder")
	workspace.Name = "Workspace"
	const towers = Instance.new("Folder")
	towers.Name = "Towers"
	towers.Parent = workspace
	for _, name in { "ETV5", "ETV6", "ToAST", "Shared" } do
		const tower = Instance.new("Folder")
		tower.Name = name
		tower.Parent = towers
	end
	const portals = Instance.new("Folder")
	portals.Name = "Portals"
	portals.Parent = workspace
	const function portal(kind: string, target: string)
		const part = Instance.new("Part")
		part.Name = `{target}Portal`
		const value = Instance.new("StringValue")
		value.Name = kind
		value.Value = target
		value.Parent = part
		part.Parent = portals
	end
	portal("TowerPortal", "ETV5")
	portal("TowerPortal", "ETV6")
	portal("TowerPortal", "ToAST")
	portal("TowerRush", "ETR")
	const lobby = Instance.new("Part")
	lobby.Name = "LobbyPortal"
	lobby.Parent = portals
	return workspace
end

const function server(options: { reserved: boolean, list: { string }?, failing: boolean? })
	const workspace = place()
	const store = memoryStore()
	const LagFree = loadShared(workspace)
	const ServerCodes = loadCodes(store, LagFree)
	if options.list ~= nil then
		store.values["towers:ps-1"] = options.list
	end
	store.failing = options.failing == true

	const warnings: { string } = {}
	const services: Support.Fakes = {
		Workspace = workspace,
		LogService = {
			Warn = function(_self: unknown, message: string)
				table.insert(warnings, message)
			end,
		},
	}
	const service = Support.load(
		"src/Server/Teleport/PersonalServers/LagFreeService.luau",
		{
			["@Shared/Teleport/LagFree"] = LagFree,
			["@Server/Teleport/PersonalServers/ServerCodes"] = ServerCodes,
			["@Server/Teleport/TeleportService"] = {
				isReservedServer = function()
					return options.reserved
				end,
			},
			["@Config/Towers"] = { towers = CATALOGUE, rushes = RUSHES },
		},
		services,
		{
			game = {
				PrivateServerId = "ps-1",
				GetService = function(_self: unknown, name: string): unknown
					return assert(services[name], name)
				end,
			},
			task = {
				wait = function() end,
			},
		}
	)
	service.startAsync()
	return {
		service = service,
		LagFree = LagFree,
		store = store,
		warnings = warnings,
		towers = Support.child(workspace, "Towers"),
		portals = Support.child(workspace, "Portals"),
	}
end

do
	const public = server({ reserved = false, list = { "ToAST" } })
	assert(#public.towers:GetChildren() == 4, "a public server keeps every tower")
	assert(public.store.reads == 0, "without asking")
	assert(public.service.towers() == nil and public.LagFree.here() == nil, "and is not lag free")
end

do
	const lagFree = server({ reserved = true, list = { "ToAST" } })
	const towers, portals = lagFree.towers, lagFree.portals
	assert(towers:FindFirstChild("ToAST") ~= nil, "the named tower stays")
	assert(
		towers:FindFirstChild("ETV5") == nil and towers:FindFirstChild("ETV6") == nil,
		"every other catalogued tower goes"
	)
	assert(towers:FindFirstChild("Shared") ~= nil, "but not a folder the catalogue does not list")
	assert(portals:FindFirstChild("ToASTPortal") ~= nil, "its portal stays")
	assert(
		portals:FindFirstChild("ETV5Portal") == nil and portals:FindFirstChild("ETV6Portal") == nil,
		"the others' portals go"
	)
	assert(portals:FindFirstChild("ETRPortal") == nil, "and a rush missing its towers goes too")
	assert(portals:FindFirstChild("LobbyPortal") ~= nil, "a portal to no tower stays")

	const service = lagFree.service
	assert(service.removed("ETV5") and service.removed("ETR"), "what went is said to have gone")
	assert(not service.removed("ToAST"), "what stayed is not")
	assert(not service.removed("ToEM"), "nor a tower of another place, which can still be sent to")
	const here = lagFree.LagFree.here()
	assert(here ~= nil and #here == 1 and here[1] == "ToAST", "players are told what it kept")
	const kept = service.towers()
	assert(kept ~= nil and kept[1] == "ToAST", "the server knows its own list")

	lagFree.store.values["towers:ps-1"] = nil
	service.refreshAsync(900)
	const saved = lagFree.store.values["towers:ps-1"] :: { string }?
	assert(saved ~= nil and saved[1] == "ToAST", "and keeps it alive for a restart")
end

do
	const lagFree = server({ reserved = true, list = { "ETV5", "ETV6" } })
	assert(lagFree.portals:FindFirstChild("ETRPortal") ~= nil, "a whole rush keeps its portal")
	assert(not lagFree.service.removed("ETR"), "and can be carried on")
end

do
	const elsewhere = server({ reserved = true, list = { "ToEM" } })
	assert(
		#elsewhere.towers:GetChildren() == 4,
		"a list naming none of this place's towers keeps all"
	)
	assert(#elsewhere.warnings == 1, "and says so")
	assert(elsewhere.service.towers() == nil, "so the server is not lag free")

	const down = server({ reserved = true, list = { "ToAST" }, failing = true })
	assert(down.store.reads == 3, "a failed read is tried three times")
	assert(#down.towers:GetChildren() == 4, "then the server keeps every tower")
	assert(down.service.towers() == nil, "and is not lag free")

	const plain = server({ reserved = true })
	assert(#plain.towers:GetChildren() == 4, "a personal server never made lag free keeps all")
	assert(plain.store.reads == 1 and #plain.warnings == 0, "after one quiet read")
end

print("PASS lag free servers: the typed list, the stored list, and what a server keeps")

return nil
