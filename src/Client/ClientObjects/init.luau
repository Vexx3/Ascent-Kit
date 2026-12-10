const LogService = game:GetService("LogService")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const Workspace = game:GetService("Workspace")

const Framework = require("@Client/ClientObjects/Framework")
const InstanceDelivery = require("@Shared/InstanceDelivery")
const Signal = require("@Packages/signal")
const Tags = require("@Shared/Tags")

const ClientObjectManager = Framework.ClientObjectManager
const Utility = Framework.Utility
type Scope = Framework.Scope

const CLIENT_OBJECT_THREAD_TEMPLATE = script.ClientObjectThread
const customRepository = ReplicatedStorage:FindFirstChild("ExternalRepositories")

local clientObjects: Instance?
local objectScope: Scope?
local everpresentScope: Scope?
local everpresentFolder: Folder?
local loadingEverpresent = false
local towerActive = false
const everpresentChangers: { [BasePart]: { activated: unknown }? } = {}
const loaded = Signal.new() :: Signal.Signal<Instance>

const function setTowerActive(active: boolean): ()
	towerActive = active
	for part, original in everpresentChangers do
		if part.Parent ~= nil then
			part:SetAttribute("Activated", if active then false else original.activated)
		end
	end
end

const function getOrCreateFolder(parent: Instance, name: string): Folder
	const existing = parent:FindFirstChild(name)
	if existing ~= nil and existing:IsA("Folder") then
		return existing
	end
	const folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

-- Made here rather than declared in the Rojo project: a folder declared there
-- next to this code lands as a *second* folder of the same name, so the lookup
-- finds nothing and not one client object ever runs.
const clientObjectThreads = getOrCreateFolder(script, "ClientObjectThreads")
const everpresentThreads = getOrCreateFolder(script, "EverpresentClientObjectThreads")

const clientRoot = script.Parent
const scriptRepository = if clientRoot ~= nil then clientRoot:FindFirstChild("ScriptRepo") else nil

const function loadScript(context: Instance, orphaned: boolean): ()
	const thread = CLIENT_OBJECT_THREAD_TEMPLATE:Clone()
	thread.Name = Utility.Functions.generateUID()
	thread:SetAttribute("Context", context)
	thread.Parent = if orphaned then everpresentThreads else clientObjectThreads
	thread.Enabled = true
end

const function processDescendant(descendant: Instance, orphaned: boolean): ()
	const parent = descendant.Parent
	if parent == nil then
		return
	end

	const name = descendant.Name

	if name == "ClientObject" then
		local found = false
		for _, child in parent:GetChildren() do
			if child.Name == "ClientObject" then
				if found then
					warn(`Double ClientObject in: {parent.Name}`)
					child:Destroy()
				else
					found = true
				end
			end
		end
	elseif name == "ClientObjectScript" or name == "RunRepoScript" then
		if
			descendant:IsA("ModuleScript")
			or descendant:IsA("StringValue")
			or Utility.Instance.isPointer(descendant)
		then
			loadScript(descendant, orphaned)
		end
	elseif
		name == "SetCollisionGroup"
		and descendant:IsA("StringValue")
		and parent:IsA("BasePart")
	then
		parent.CollisionGroup = descendant.Value
	elseif
		descendant:IsA("BasePart")
		and (name == "LightingChanger" or descendant:FindFirstChild("Invisible") ~= nil)
	then
		descendant.Transparency = 1
	end
end

const function unloadClientObjects(): ()
	if objectScope ~= nil then
		objectScope:cleanup(false, true)
		objectScope = nil
	end
	if clientObjects ~= nil then
		clientObjects:Destroy()
		clientObjects = nil
	end
	clientObjectThreads:ClearAllChildren()
end

const function loadClientObjects(
	clientObjectFolder: Instance,
	orphaned: boolean,
	acronym: string
): ()
	if orphaned and everpresentFolder ~= nil then
		clientObjectFolder:Destroy()
		return
	end
	if not orphaned then
		unloadClientObjects()
	end

	const scriptContexts: { Instance } = {}
	for _, descendant in clientObjectFolder:GetDescendants() do
		if orphaned then
			local changer: BasePart? = nil
			if descendant:IsA("BasePart") and descendant.Name == "LightingChanger" then
				changer = descendant
			elseif descendant:HasTag(Tags.everpresentLightingChanger) then
				const parent = descendant.Parent
				if parent ~= nil and parent:IsA("BasePart") then
					changer = parent
				end
			end
			if changer ~= nil and everpresentChangers[changer] == nil then
				everpresentChangers[changer] = { activated = changer:GetAttribute("Activated") }
				if towerActive then
					changer:SetAttribute("Activated", false)
				end
			end
		end
		if descendant.Name == "ClientObjectScript" or descendant.Name == "RunRepoScript" then
			table.insert(scriptContexts, descendant)
		else
			processDescendant(descendant, orphaned)
		end
	end

	const customTowerRepository = if customRepository ~= nil
		then customRepository:FindFirstChild(acronym)
		else nil

	if orphaned then
		const folder = getOrCreateFolder(Workspace, "EverpresentCOs")
		everpresentFolder = folder
		everpresentScope = ClientObjectManager:LoadClientObjects(
			clientObjectFolder,
			folder,
			acronym,
			customTowerRepository
		)
	else
		clientObjectFolder.Parent = Workspace
		clientObjects = clientObjectFolder

		if clientObjectFolder:GetAttribute("KitVersion") ~= nil then
			const folder = getOrCreateFolder(Workspace, "ClientParts")
			objectScope = ClientObjectManager:LoadClientObjects(
				clientObjectFolder,
				folder,
				acronym,
				customTowerRepository
			)
			clientObjects = folder
		end
	end
	for _, context in scriptContexts do
		processDescendant(context, orphaned)
	end

	const root = if orphaned then everpresentFolder else clientObjects
	if root ~= nil then
		loaded:Fire(root)
	end
end

const function installEverpresent(delivery: Instance): boolean
	if everpresentFolder ~= nil then
		return true
	end
	if loadingEverpresent then
		return false
	end
	if not delivery.Archivable then
		return false
	end
	loadingEverpresent = true
	const clone = delivery:Clone()
	InstanceDelivery.resume(clone)
	const success, message = pcall(function(): boolean
		loadClientObjects(clone, true, "EverpresentCOs")
		return true
	end)
	loadingEverpresent = false
	if success then
		return true
	end
	if everpresentScope ~= nil then
		everpresentScope:cleanup(true, false)
		everpresentScope = nil
	end
	if everpresentFolder ~= nil then
		everpresentFolder:Destroy()
		everpresentFolder = nil
	end
	clone:Destroy()
	table.clear(everpresentChangers)
	everpresentThreads:ClearAllChildren()
	LogService:Warn(
		"Everpresent client objects failed to initialize: {reason}",
		{ reason = tostring(message) }
	)
	return false
end

CLIENT_OBJECT_THREAD_TEMPLATE:SetAttribute("Repository", scriptRepository)

const ClientObjects = {
	loadClientObjects = loadClientObjects,
	unloadClientObjects = unloadClientObjects,
	installEverpresent = installEverpresent,
	setTowerActive = setTowerActive,
	loaded = loaded,
	getObjectRoots = function(): (Instance?, Instance?)
		return clientObjects, everpresentFolder
	end,
	getScopes = function(): { Scope }
		const scopes: { Scope } = {}
		if objectScope ~= nil then
			table.insert(scopes, objectScope)
		end
		if everpresentScope ~= nil then
			table.insert(scopes, everpresentScope)
		end
		return scopes
	end,
}

return ClientObjects
