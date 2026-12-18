const ServerStorage = game:GetService("ServerStorage")
const Workspace = game:GetService("Workspace")

export type WinpadInfo = {
	part: BasePart,
	endingId: string,
	endingName: string?,
	difficulty: string?,
	badgeId: number?,
	preventTowerBadge: boolean?,
	winroomMarker: string?,
}

export type TowerInfo = {
	instance: Instance,
	acronym: string,
	spawn: BasePart?,
	winpads: { WinpadInfo },
	misnamedWinpads: { BasePart },
	checkpointFolder: Folder?,
	workspaceCheckpoints: Folder?,
	checkpointsShown: boolean,
	editableCheckpoints: Folder?,
	checkpointNumbers: { number },
	duplicateCheckpoints: { number },
	strayCheckpoints: { Instance },
	clientObjects: Instance?,
	towerName: string?,
	difficulty: number?,
	difficultyName: string?,
	area: string?,
	badgeId: number?,
	towerType: string?,
	minimumTime: number?,
	ajBadgeId: number?,
	ticketMultiplier: number?,
	allowRebeats: boolean?,
	noBoostsTag: boolean,
}

const SPAWN_NAMES = { "SpawnLocation", "Spawn" }
const WINPAD_NAME = "WinPad"
const LOWERCASE_WINPAD = string.lower(WINPAD_NAME)
const NO_BOOSTS_TAG = "NoBoosts"

const NOT_TOWERS: { [string]: boolean } = {
	EverpresentCOs = true,
}

const CHECKPOINT_FOLDER_NAMES = {
	Checkpoints = true,
	TowerCheckpoints = true,
	CheckPoints = true,
}

const TowerModel = {}

-- The exact names the runtime looks for. A winpad named "Winpad" is not found
-- by the game, so it must not be found here either.
TowerModel.WINPAD_NAME = WINPAD_NAME
TowerModel.CLIENT_OBJECTS_NAME = "ClientSidedObjects"
TowerModel.PORTAL_VALUE_NAME = "TowerPortal"

TowerModel.SHOWN_ATTRIBUTE = "AscentCheckpointsShown"

function TowerModel.folder(): Folder?
	const folder = Workspace:FindFirstChild("Towers")
	return if folder ~= nil and folder:IsA("Folder") then folder else nil
end

const function looksLikeCheckpoints(folder: Instance, acronym: string): boolean
	if not folder:IsA("Folder") then
		return false
	end
	if folder.Name == TowerModel.CLIENT_OBJECTS_NAME then
		return false
	end
	if CHECKPOINT_FOLDER_NAMES[folder.Name] == true or folder.Name == acronym then
		return true
	end

	for _, child in folder:GetChildren() do
		const index = tonumber(child.Name)
		if index ~= nil and index % 1 == 0 and index > 0 and child:IsA("BasePart") then
			return true
		end
	end
	return false
end

function TowerModel.workspaceCheckpoints(towerInstance: Instance): Folder?
	for _, child in towerInstance:GetChildren() do
		if looksLikeCheckpoints(child, towerInstance.Name) then
			return child :: Folder
		end
	end
	return nil
end

function TowerModel.checkpointRoot(create: boolean?): Folder?
	local root = ServerStorage:FindFirstChild("TowerCheckpoints")
	if root == nil and create == true then
		const made = Instance.new("Folder")
		made.Name = "TowerCheckpoints"
		made.Parent = ServerStorage
		root = made
	end
	return if root ~= nil and root:IsA("Folder") then root else nil
end

function TowerModel.showCheckpoints(towerInstance: Instance): Folder?
	const root = TowerModel.checkpointRoot(false)
	const folder = if root ~= nil then root:FindFirstChild(towerInstance.Name) else nil
	if folder == nil or not folder:IsA("Folder") then
		return nil
	end

	folder:SetAttribute(TowerModel.SHOWN_ATTRIBUTE, towerInstance.Name)
	folder.Parent = towerInstance
	return folder
end

function TowerModel.putBackCheckpoints(folder: Folder): boolean
	const acronym = folder:GetAttribute(TowerModel.SHOWN_ATTRIBUTE)
	if type(acronym) ~= "string" or acronym == "" then
		return false
	end

	const root = TowerModel.checkpointRoot(true)
	if root == nil then
		return false
	end
	const existing = root:FindFirstChild(acronym)
	if existing ~= nil and existing ~= folder then
		return false
	end

	folder.Name = acronym
	folder:SetAttribute(TowerModel.SHOWN_ATTRIBUTE, nil)
	folder.Parent = root
	return true
end

function TowerModel.shownCheckpoints(): { Folder }
	const shown: { Folder } = {}
	const towers = TowerModel.folder()
	if towers == nil then
		return shown
	end

	for _, tower in towers:GetChildren() do
		for _, child in tower:GetChildren() do
			const acronym = child:GetAttribute(TowerModel.SHOWN_ATTRIBUTE)
			if type(acronym) == "string" and child:IsA("Folder") then
				table.insert(shown, child)
			end
		end
	end
	return shown
end

function TowerModel.list(): { Instance }
	const root = TowerModel.folder()
	if root == nil then
		return {}
	end
	const towers: { Instance } = {}
	for _, child in root:GetChildren() do
		if (child:IsA("Folder") or child:IsA("Model")) and not NOT_TOWERS[child.Name] then
			table.insert(towers, child)
		end
	end
	return towers
end

function TowerModel.portalOf(instance: Instance): BasePart?
	const portals = Workspace:FindFirstChild("Portals")
	if portals == nil or not instance:IsDescendantOf(portals) then
		return nil
	end
	local node: Instance? = instance
	while node ~= nil and node ~= portals do
		const value = node:FindFirstChild(TowerModel.PORTAL_VALUE_NAME)
		if value ~= nil and value:IsA("StringValue") and node:IsA("BasePart") then
			return node
		end
		node = node.Parent
	end
	return nil
end

function TowerModel.owning(instance: Instance): Instance?
	const root = TowerModel.folder()
	if root == nil then
		return nil
	end

	const portal = TowerModel.portalOf(instance)
	if portal ~= nil then
		const value = portal:FindFirstChild(TowerModel.PORTAL_VALUE_NAME)
		const acronym = if value ~= nil and value:IsA("StringValue") then value.Value else ""
		const tower = root:FindFirstChild(acronym)
		return if tower ~= nil and not NOT_TOWERS[tower.Name] then tower else nil
	end
	const checkpoints = TowerModel.checkpointRoot(false)
	local node: Instance? = instance
	while node ~= nil and node.Parent ~= nil do
		if node.Parent == root then
			return if NOT_TOWERS[node.Name] then nil else node
		end
		if checkpoints ~= nil and node.Parent == checkpoints then
			const tower = root:FindFirstChild(node.Name)
			return if tower ~= nil and not NOT_TOWERS[tower.Name] then tower else nil
		end
		node = node.Parent
	end
	return nil
end

const function readNumber(instance: Instance, name: string): number?
	const child = instance:FindFirstChild(name)
	if child ~= nil then
		if child:IsA("NumberValue") then
			return child.Value
		elseif child:IsA("IntValue") then
			return child.Value
		end
	end
	const value = instance:GetAttribute(name)
	return if type(value) == "number" then value else nil
end

const function readString(instance: Instance, name: string): string?
	const child = instance:FindFirstChild(name)
	if child ~= nil and child:IsA("StringValue") and child.Value ~= "" then
		return child.Value
	end
	const value = instance:GetAttribute(name)
	return if type(value) == "string" and value ~= "" then value else nil
end

const function stringAttribute(instance: Instance, name: string): string?
	const value = instance:GetAttribute(name)
	return if type(value) == "string" and value ~= "" then value else nil
end

const function numberAttribute(instance: Instance, name: string): number?
	const value = instance:GetAttribute(name)
	return if type(value) == "number" then value else nil
end

const function findSpawn(towerInstance: Instance): BasePart?
	for _, name in SPAWN_NAMES do
		const found = towerInstance:FindFirstChild(name)
		if found ~= nil and found:IsA("BasePart") then
			return found
		end
	end
	return nil
end

const function readWinpad(part: BasePart, acronym: string): WinpadInfo
	return {
		part = part,
		endingId = stringAttribute(part, "EndingID") or acronym,
		endingName = stringAttribute(part, "EndingName"),
		difficulty = stringAttribute(part, "Difficulty"),
		badgeId = numberAttribute(part, "BadgeID"),
		preventTowerBadge = if part:GetAttribute("PreventTowerBadge") == true then true else nil,
		winroomMarker = stringAttribute(part, "WinroomMarker") or stringAttribute(part, "Winroom"),
	}
end

function TowerModel.read(towerInstance: Instance): TowerInfo
	const acronym = towerInstance.Name

	const winpads: { WinpadInfo } = {}
	const misnamedWinpads: { BasePart } = {}
	for _, descendant in towerInstance:QueryDescendants("BasePart") do
		const part = descendant :: BasePart
		if part.Name == WINPAD_NAME then
			table.insert(winpads, readWinpad(part, acronym))
		elseif string.lower(part.Name) == LOWERCASE_WINPAD then
			table.insert(misnamedWinpads, part)
		end
	end

	const root = TowerModel.checkpointRoot(false)
	const found = if root ~= nil then root:FindFirstChild(acronym) else nil
	const checkpointFolder = if found ~= nil and found:IsA("Folder") then found else nil
	const strandedFolder = TowerModel.workspaceCheckpoints(towerInstance)
	const shown = strandedFolder ~= nil
		and strandedFolder:GetAttribute(TowerModel.SHOWN_ATTRIBUTE) ~= nil
	const editable = checkpointFolder or (if shown then strandedFolder else nil)
	const numbers: { number } = {}
	const strays: { Instance } = {}
	const duplicates: { number } = {}
	if editable ~= nil then
		const seen: { [number]: boolean } = {}
		const repeated: { [number]: boolean } = {}
		for _, child in editable:GetChildren() do
			const index = tonumber(child.Name)
			if
				index ~= nil
				and index > 0
				and index % 1 == 0
				and tostring(index) == child.Name
				and child:IsA("BasePart")
			then
				if seen[index] == true then
					repeated[index] = true
				end
				seen[index] = true
				table.insert(numbers, index)
			else
				table.insert(strays, child)
			end
		end
		for index in repeated do
			table.insert(duplicates, index)
		end
		table.sort(numbers)
		table.sort(duplicates)
	end

	return {
		instance = towerInstance,
		acronym = acronym,
		spawn = findSpawn(towerInstance),
		winpads = winpads,
		misnamedWinpads = misnamedWinpads,
		checkpointFolder = checkpointFolder,
		workspaceCheckpoints = strandedFolder,
		checkpointsShown = shown,
		editableCheckpoints = editable,
		checkpointNumbers = numbers,
		duplicateCheckpoints = duplicates,
		strayCheckpoints = strays,
		clientObjects = towerInstance:FindFirstChild(TowerModel.CLIENT_OBJECTS_NAME),
		towerName = readString(towerInstance, "TowerName")
			or readString(towerInstance, "ProperName"),
		difficulty = readNumber(towerInstance, "Difficulty"),
		difficultyName = readString(towerInstance, "Difficulty"),
		area = readString(towerInstance, "Area"),
		badgeId = readNumber(towerInstance, "BadgeID"),
		towerType = readString(towerInstance, "TowerType"),
		minimumTime = readNumber(towerInstance, "MinimumTime"),
		ajBadgeId = readNumber(towerInstance, "AJBadgeID"),
		ticketMultiplier = numberAttribute(towerInstance, "TicketMultiplier"),
		allowRebeats = if towerInstance:GetAttribute("AllowRebeats") == true then true else nil,
		noBoostsTag = towerInstance:HasTag(NO_BOOSTS_TAG),
	}
end

function TowerModel.smoothSurfaces(part: BasePart): ()
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.LeftSurface = Enum.SurfaceType.Smooth
	part.RightSurface = Enum.SurfaceType.Smooth
	part.FrontSurface = Enum.SurfaceType.Smooth
	part.BackSurface = Enum.SurfaceType.Smooth
end

function TowerModel.makeSpawn(position: Vector3, parent: Instance): BasePart
	const spawn = Instance.new("Part")
	spawn.Name = "Spawn"
	spawn.Size = Vector3.new(2, 2, 2)
	spawn.Position = position
	spawn.Anchored = true
	spawn.CanCollide = false
	spawn.Material = Enum.Material.Plastic
	spawn.Color = Color3.fromRGB(163, 162, 165)
	TowerModel.smoothSurfaces(spawn)
	spawn.Parent = parent
	return spawn
end

function TowerModel.makeWinpad(position: Vector3, parent: Instance): BasePart
	const winpad = Instance.new("Part")
	winpad.Name = TowerModel.WINPAD_NAME
	winpad.Size = Vector3.new(10, 1, 10)
	winpad.Position = position
	winpad.Anchored = true
	winpad.CanCollide = true
	winpad.Material = Enum.Material.Neon
	winpad.Color = Color3.fromRGB(255, 0, 0)
	winpad.Transparency = 0.5
	TowerModel.smoothSurfaces(winpad)
	winpad.Parent = parent
	return winpad
end

-- Older kits kept these as StringValue or NumberValue children, which win over an
-- attribute when read, so one is removed rather than left to outvote the new value.
function TowerModel.setValue(
	instance: Instance,
	name: string,
	value: string | number | boolean | nil
): ()
	const child = instance:FindFirstChild(name)
	if child ~= nil and child:IsA("ValueBase") then
		child:Destroy()
	end
	instance:SetAttribute(name, value)
end

function TowerModel.setNoBoosts(towerInstance: Instance, enabled: boolean): ()
	if enabled then
		towerInstance:AddTag(NO_BOOSTS_TAG)
	else
		towerInstance:RemoveTag(NO_BOOSTS_TAG)
	end
end

function TowerModel.bounds(towerInstance: Instance, except: Instance?): (Vector3, Vector3)
	if towerInstance:IsA("Model") and except == nil then
		const boxCFrame, size = towerInstance:GetBoundingBox()
		return boxCFrame.Position, size
	end

	local min = Vector3.new(math.huge, math.huge, math.huge)
	local max = Vector3.new(-math.huge, -math.huge, -math.huge)
	local found = false
	for _, descendant in towerInstance:QueryDescendants("BasePart") do
		if except ~= nil and descendant:IsDescendantOf(except) then
			continue
		end
		const part = descendant :: BasePart
		found = true
		const half = part.Size / 2
		min = min:Min(part.Position - half)
		max = max:Max(part.Position + half)
	end
	if not found then
		return Vector3.new(0, 5, 0), Vector3.new(8, 1, 8)
	end
	return (min + max) / 2, max - min
end

return TowerModel
