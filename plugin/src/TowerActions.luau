const Selection = game:GetService("Selection")
const ServerStorage = game:GetService("ServerStorage")
const Workspace = game:GetService("Workspace")

const History = require("@Plugin/History")
const ItemAssets = require("@Plugin/ItemAssets")
const LuauSource = require("@Plugin/LuauSource")
const PluginSettings = require("@Plugin/PluginSettings")
const TowerConfig = require("@Plugin/TowerConfig")
const TowerModel = require("@Plugin/TowerModel")

type NewTower = {
	acronym: string,
	name: string?,
	difficulty: number?,
	area: string?,
	catalogue: boolean,
}

const CAMERA_REACH = 24
const WINPAD_ABOVE_SPAWN = 40

const TowerActions = {}

function TowerActions.cameraFocus(): Vector3
	const camera = Workspace.CurrentCamera
	if camera == nil then
		return Vector3.zero
	end
	return camera.CFrame.Position + camera.CFrame.LookVector * CAMERA_REACH
end

function TowerActions.selectedTower(): Instance?
	const selected = Selection:Get()[1]
	return if selected ~= nil then TowerModel.owning(selected) else nil
end

function TowerActions.trimmed(text: string): string
	return string.match(text, "^%s*(.-)%s*$") or ""
end

function TowerActions.acronymProblem(acronym: string, renaming: Instance?): string?
	if acronym == "" then
		return "Type an acronym, such as ToH."
	end
	if string.find(acronym, "[%c/\\]") ~= nil then
		return "An acronym can't have slashes or line breaks in it."
	end
	const root = TowerModel.folder()
	const existing = if root ~= nil then root:FindFirstChild(acronym) else nil
	if existing ~= nil and existing ~= renaming then
		return `There's already a tower called {acronym}.`
	end
	const checkpoints = TowerModel.checkpointRoot(false)
	if
		checkpoints ~= nil
		and checkpoints:FindFirstChild(acronym) ~= nil
		and (renaming == nil or renaming.Name ~= acronym)
	then
		return `ServerStorage > TowerCheckpoints already has a folder called {acronym}.`
	end
	return nil
end

function TowerActions.addCheckpoint(info: TowerModel.TowerInfo): ()
	History.record("Add checkpoint", function()
		local folder = info.editableCheckpoints
		if folder == nil then
			const root = TowerModel.checkpointRoot(true)
			if root == nil then
				return
			end
			const made = Instance.new("Folder")
			made.Name = info.acronym
			made.Parent = root
			folder = made
		end

		local highest = 0
		for _, number in info.checkpointNumbers do
			highest = math.max(highest, number)
		end

		const part = Instance.new("Part")
		part.Name = tostring(highest + 1)
		part.Anchored = true
		part.CanCollide = false
		part.Transparency = 0.6
		part.Size = PluginSettings.checkpointSize()
		part.Position = TowerActions.cameraFocus()
		TowerModel.smoothSurfaces(part)
		part.Parent = folder
		Selection:Set({ part })
	end)
end

function TowerActions.toggleCheckpoints(info: TowerModel.TowerInfo): string
	const shown = info.workspaceCheckpoints
	if info.checkpointsShown and shown ~= nil then
		local ok = false
		History.record("Put checkpoints back", function()
			ok = TowerModel.putBackCheckpoints(shown)
		end)
		return if ok
			then `{info.acronym}'s checkpoints are back in ServerStorage.`
			else `{info.acronym} already has checkpoints in ServerStorage, so these stayed in the `
				.. "tower. Keep one set and delete the other."
	end
	if info.checkpointFolder == nil then
		return `{info.acronym} has no checkpoints to show yet.`
	end
	History.record("Show checkpoints", function()
		const folder = TowerModel.showCheckpoints(info.instance)
		if folder ~= nil then
			Selection:Set(folder:GetChildren())
		end
	end)
	return `{info.acronym}'s checkpoints are in the tower so you can edit them. Put them back `
		.. "before you publish."
end

function TowerActions.portalsTo(acronym: string): { BasePart }
	const portals = Workspace:FindFirstChild("Portals")
	const found: { BasePart } = {}
	if portals == nil then
		return found
	end
	for _, descendant in portals:GetDescendants() do
		if descendant.Name ~= TowerModel.PORTAL_VALUE_NAME or not descendant:IsA("StringValue") then
			continue
		end
		const part = descendant.Parent
		if descendant.Value == acronym and part ~= nil and part:IsA("BasePart") then
			table.insert(found, part)
		end
	end
	return found
end

function TowerActions.addPortal(info: TowerModel.TowerInfo): ()
	History.record("Add portal", function()
		local portals = Workspace:FindFirstChild("Portals")
		if portals == nil then
			const made = Instance.new("Folder")
			made.Name = "Portals"
			made.Parent = Workspace
			portals = made
		end

		const portal = Instance.new("Part")
		portal.Name = `{info.acronym} Portal`
		portal.Size = Vector3.new(6, 8, 1)
		portal.Position = TowerActions.cameraFocus()
		portal.Anchored = true
		portal.CanCollide = false
		portal.Material = Enum.Material.Neon
		portal.Transparency = 0.5
		TowerModel.smoothSurfaces(portal)

		const value = Instance.new("StringValue")
		value.Name = TowerModel.PORTAL_VALUE_NAME
		value.Value = info.acronym
		value.Parent = portal

		portal.Parent = portals
		Selection:Set({ portal })
	end)
end

const function describe(tower: Instance, spec: NewTower): ()
	History.record("Describe tower", function()
		if spec.name ~= nil then
			tower:SetAttribute("TowerName", spec.name)
		end
		if spec.difficulty ~= nil then
			tower:SetAttribute("Difficulty", spec.difficulty)
		end
		if spec.area ~= nil then
			tower:SetAttribute("Area", spec.area)
		end
	end)
end

function TowerActions.newTowerAsync(spec: NewTower): (Instance?, string)
	const acronym = spec.acronym
	const problem = TowerActions.acronymProblem(acronym)
	if problem ~= nil then
		return nil, problem
	end

	local made: Instance? = nil
	History.record("New tower", function()
		local root = TowerModel.folder()
		if root == nil then
			const folder = Instance.new("Folder")
			folder.Name = "Towers"
			folder.Parent = Workspace
			root = folder
		end

		const tower = Instance.new("Folder")
		tower.Name = acronym
		tower.Parent = root

		const focus = TowerActions.cameraFocus()
		TowerModel.makeSpawn(focus, tower)
		TowerModel.makeWinpad(focus + Vector3.new(0, WINPAD_ABOVE_SPAWN, 0), tower)

		const clientObjects = Instance.new("Folder")
		clientObjects.Name = TowerModel.CLIENT_OBJECTS_NAME
		clientObjects.Parent = tower

		const checkpoints = TowerModel.checkpointRoot(true)
		if checkpoints ~= nil and checkpoints:FindFirstChild(acronym) == nil then
			const folder = Instance.new("Folder")
			folder.Name = acronym
			folder.Parent = checkpoints
		end
		made = tower
	end)

	const tower = made
	if tower == nil then
		return nil, "Studio didn't make the tower. Try again."
	end
	if TowerConfig.hasTower(acronym) then
		return tower, `Made {acronym}. Config > Towers already lists it, so it uses that line.`
	end

	const difficulty = spec.difficulty
	const area = spec.area
	if spec.catalogue and difficulty ~= nil and area ~= nil then
		const line = TowerConfig.entryLine(acronym, {
			name = spec.name or acronym,
			difficulty = difficulty,
			area = area,
		})
		const ok, said = TowerConfig.addTowerAsync(acronym, line)
		if ok then
			return tower, `Made {acronym}. {said}`
		end
		describe(tower, spec)
		return tower, `Made {acronym}, but it isn't in Config > Towers yet. {said}`
	end

	describe(tower, spec)
	return tower, `Made {acronym}.`
end

const function renameChild(parent: Instance?, old: string, new: string): ()
	if parent == nil or parent:FindFirstChild(new) ~= nil then
		return
	end
	if const child = parent:FindFirstChild(old) then
		child.Name = new
	end
end

const function renameEndings(tower: Instance, old: string, new: string): ()
	const numbered = `^{LuauSource.escape(old)}(%d+)$`
	for _, descendant in tower:GetDescendants() do
		if descendant.Name ~= TowerModel.WINPAD_NAME or not descendant:IsA("BasePart") then
			continue
		end
		const ending = descendant:GetAttribute("EndingID")
		if ending == old then
			descendant:SetAttribute("EndingID", new)
		elseif type(ending) == "string" then
			if const suffix = string.match(ending, numbered) then
				descendant:SetAttribute("EndingID", new .. suffix)
			end
		end
	end
end

function TowerActions.renameAsync(tower: Instance, typed: string): (boolean, string)
	const old = tower.Name
	const new = TowerActions.trimmed(typed)
	if new == old then
		return false, `It's already called {old}.`
	end
	const problem = TowerActions.acronymProblem(new, tower)
	if problem ~= nil then
		return false, problem
	end

	const portals = TowerActions.portalsTo(old)
	History.record("Rename tower", function()
		for _, folder in TowerModel.shownCheckpoints() do
			if folder:GetAttribute(TowerModel.SHOWN_ATTRIBUTE) == old then
				folder:SetAttribute(TowerModel.SHOWN_ATTRIBUTE, new)
			end
		end
		renameChild(TowerModel.checkpointRoot(false), old, new)
		renameChild(ItemAssets.completionRoot(), old, new)
		renameChild(ServerStorage:FindFirstChild("TowerClientObjects"), old, new)
		for _, portal in portals do
			const value = portal:FindFirstChild(TowerModel.PORTAL_VALUE_NAME)
			if value ~= nil and value:IsA("StringValue") then
				value.Value = new
			end
		end
		renameEndings(tower, old, new)
		tower.Name = new
	end)

	const notes: { string } = { `Renamed {old} to {new}.` }
	if TowerConfig.entry(old) ~= nil then
		const ok, failure = TowerConfig.renameAsync(old, new)
		table.insert(
			notes,
			if ok
				then "Config > Towers is updated too."
				else failure or "Config > Towers wasn't updated."
		)
	end

	const mentions = TowerConfig.mentions(old)
	if #mentions > 0 then
		const places: { string } = {}
		for _, mention in mentions do
			table.insert(places, `{mention.module} line {mention.line}`)
		end
		table.insert(
			notes,
			`Config still says {old} in {table.concat(places, ", ")}. Change those by hand.`
		)
	end
	return true, table.concat(notes, " ")
end

return TowerActions
