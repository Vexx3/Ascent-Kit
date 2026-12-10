const ReplicatedStorage = game:GetService("ReplicatedStorage")
const ServerScriptService = game:GetService("ServerScriptService")
const StarterPlayer = game:GetService("StarterPlayer")

const History = require("@Plugin/History")
const PlaceConfig = require("@Plugin/PlaceConfig")

export type Part = {
	name: string,
	parent: Instance,
	where: string,
	packageId: number,
}

-- The distributed places need these code packages inserted from an account
-- with Use & View access.
const SHARED = 125549211408065
const PACKAGES = 90598215549949
const TOWER_SERVER = 122941984473297
const SERVER_PACKAGES = 80605747387586
const TOWER_CLIENT = 121709357723726
const HUB_SERVER = 92862632001936
const HUB_CLIENT = 130474814680886

const KitCode = {}

const function starterPlayerScripts(): Instance
	return StarterPlayer:FindFirstChild("StarterPlayerScripts") or StarterPlayer
end

function KitCode.parts(): { Part }
	const isHub = PlaceConfig.isHub()
	const parts: { Part } = {
		{
			name = "Shared",
			parent = ReplicatedStorage,
			where = "ReplicatedStorage",
			packageId = SHARED,
		},
		{
			name = "Packages",
			parent = ReplicatedStorage,
			where = "ReplicatedStorage",
			packageId = PACKAGES,
		},
		{
			name = "Server",
			parent = ServerScriptService,
			where = "ServerScriptService",
			packageId = if isHub then HUB_SERVER else TOWER_SERVER,
		},
	}
	if not isHub then
		table.insert(parts, {
			name = "ServerPackages",
			parent = ServerScriptService,
			where = "ServerScriptService",
			packageId = SERVER_PACKAGES,
		})
	end
	table.insert(parts, {
		name = "Client",
		parent = starterPlayerScripts(),
		where = "StarterPlayer > StarterPlayerScripts",
		packageId = if isHub then HUB_CLIENT else TOWER_CLIENT,
	})
	return parts
end

function KitCode.missing(): { Part }
	const missing: { Part } = {}
	for _, part in KitCode.parts() do
		if part.parent:FindFirstChild(part.name) == nil then
			table.insert(missing, part)
		end
	end
	return missing
end

const function packageIdOf(root: Instance): number?
	const link = root:FindFirstChildOfClass("PackageLink")
	if link == nil then
		return nil
	end
	const ok, id = pcall(function()
		return link.PackageId
	end)
	if not ok or type(id) ~= "string" then
		return nil
	end
	return tonumber(string.match(id, "%d+"))
end

-- A package dragged in from the Toolbox lands wherever Studio put it, usually
-- the Workspace. Found by its package ID, never its name, which a user may
-- have changed.
function KitCode.strays(missing: { Part }): { [Part]: Instance }
	const wanted: { [number]: Part } = {}
	for _, part in missing do
		if part.packageId > 0 then
			wanted[part.packageId] = part
		end
	end
	const found: { [Part]: Instance } = {}
	if next(wanted) == nil then
		return found
	end
	for _, service in game:GetChildren() do
		const ok, descendants = pcall(function()
			return service:GetDescendants()
		end)
		if not ok then
			continue
		end
		for _, instance in descendants do
			if not instance:IsA("PackageLink") or instance.Parent == nil then
				continue
			end
			const root = instance.Parent :: Instance
			const id = packageIdOf(root)
			const part = if id ~= nil then wanted[id] else nil
			if part ~= nil and found[part] == nil then
				found[part] = root
			end
		end
	end
	return found
end

function KitCode.moveIntoPlace(strays: { [Part]: Instance }): number
	local moved = 0
	History.record("Move Ascent's code into place", function()
		for part, root in strays do
			if part.parent:FindFirstChild(part.name) ~= nil then
				continue
			end
			root.Name = part.name
			root.Parent = part.parent
			moved += 1
		end
	end)
	return moved
end

return KitCode
