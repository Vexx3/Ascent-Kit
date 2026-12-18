const HttpService = game:GetService("HttpService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")
const ServerStorage = game:GetService("ServerStorage")
const Workspace = game:GetService("Workspace")

const AllJumps = require("@Server/Towers/AllJumps")
const BlinkServer = require("@ServerNetwork/BlinkServer")
const Difficulty = require("@Shared/Towers/Difficulty")
const Events = require("@Server/Events")
const Godmode = require("@Server/Towers/Godmode")
const InstanceDelivery = require("@Shared/InstanceDelivery")
const Instances = require("@Shared/Instances")
const PlayerCharacter = require("@Shared/Accounts/PlayerCharacter")
const PlayerState = require("@Server/Accounts/PlayerState")
const PracticeTools = require("@Server/Towers/PracticeTools")
const Progress = require("@Server/Accounts/Progress")
const ProjectConfig = require("@Config/Project")
const SessionStore = require("@Server/Accounts/SessionStore")
const Tags = require("@Shared/Tags")
const TowerAnchor = require("@Shared/Towers/TowerAnchor")
const TowerTypes = require("@Shared/Towers/TowerTypes")

type PlayerInfo = TowerTypes.PlayerInfo
type TowerInfo = TowerTypes.TowerInfo

type LoadRequest = {
	resetTimer: boolean?,
	reuseCharacter: boolean?,
	keepClientObjects: boolean?,
	newAttempt: boolean?,
	keepCheckpoint: boolean?,
	onStart: (() -> ())?,
}

type PendingStart = {
	loadId: number,
	callback: () -> (),
}

const TOWERS = Instances.waitForChildAsync(Workspace, "Towers")
const CLIENT_OBJECTS_FOLDER = Instances.expectChild(ServerStorage, "TowerClientObjects")
const TOWER_CHECKPOINTS = Instances.expectChild(ServerStorage, "TowerCheckpoints")
const POINTER_TAG = Tags.objectPointer
const CLIENT_OBJECTS_NAME = "ClientSidedObjects"
const FRAMEWORK_VERSION = "6.1.3"
const CHECKPOINT_REACH = 50
-- How long a load waits for its client to say the tower is built before it
-- starts the run anyway: past the client's own two ten-second waits, so only a
-- lost message gets here.
const READY_TIMEOUT = 30

const towers: { [string]: TowerInfo? } = {}
const towerBoxes: { [string]: { low: Vector3, high: Vector3 }? } = {}
const cachedTower: { [Player]: string? } = {}
const pendingStarts: { [Player]: PendingStart? } = {}
local clientObjectParts = 0
local clientObjectInstances = 0
local started = false

const TowerRegistry = {}

const pointerTemplate = Instance.new("ObjectValue")
pointerTemplate:AddTag(POINTER_TAG)

local pointerContainer = ReplicatedStorage:FindFirstChild("__POINTER_STORAGE")
if pointerContainer == nil then
	pointerContainer = Instance.new("Folder")
	pointerContainer.Name = "__POINTER_STORAGE"
	pointerContainer.Parent = ReplicatedStorage
end

const function builderWarning(message: string): ()
	if RunService:IsStudio() then
		warn(message)
	end
end

const function startRun(player: Player, loadId: number): ()
	const session = SessionStore.get(player)
	if session == nil or not SessionStore.markReady(player, loadId) then
		return
	end

	const character = player.Character
	if character ~= nil and character == session.towerCharacter then
		const root = character:FindFirstChild("HumanoidRootPart")
		if root ~= nil and root:IsA("BasePart") then
			root.Anchored = false
		end
	end
	PlayerState.syncTimer(session)

	const pending = pendingStarts[player]
	if pending ~= nil and pending.loadId == loadId then
		pendingStarts[player] = nil
		task.spawn(pending.callback)
	end
end

const function holdCharacter(player: Player): ()
	const character = player.Character
	const root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
	if root ~= nil and root:IsA("BasePart") then
		root.Anchored = true
	end
end

const function sendClientObjects(player: Player, tower: TowerInfo): InstanceDelivery.Descriptor?
	const inbox = InstanceDelivery.inbox(player)
	const oldFolder = if inbox ~= nil then inbox:FindFirstChild(CLIENT_OBJECTS_NAME) else nil
	if oldFolder ~= nil then
		oldFolder.Name = `{CLIENT_OBJECTS_NAME}Discarded`
		task.defer(function()
			oldFolder:Destroy()
		end)
	end

	if tower.clientObjects == nil then
		return nil
	end
	const folder = tower.clientObjects:Clone()
	folder.Name = CLIENT_OBJECTS_NAME
	const delivery = InstanceDelivery.send(player, folder)
	-- A cancelled load may never acknowledge its copy.
	task.delay(READY_TIMEOUT, function()
		if folder.Parent ~= nil then
			folder:Destroy()
		end
	end)
	return delivery
end

const function loadSessionTowerAsync(
	session: PlayerInfo,
	towerName: string,
	request: LoadRequest
): boolean
	const player = session.player
	const resetTimer = request.resetTimer ~= false
	const reuseCharacter = request.reuseCharacter == true
	const keepClientObjects = request.keepClientObjects == true
	const newAttempt = request.newAttempt ~= false

	const tower: TowerInfo? = towers[towerName]
	if tower == nil then
		warn(
			`There is no tower "{towerName}" in Workspace > Towers. Check the acronym in the portal `
				.. "or command that asked for it."
		)
		return false
	end

	if session.isLoadingTower then
		return false
	end

	if newAttempt then
		Godmode.clear(player)
	end

	const sameTower = session.currentTower == towerName
	const reloadClientObjects = not keepClientObjects or not sameTower
	if not sameTower then
		cachedTower[player] = nil
	end

	const clearsCheckpoints = resetTimer or not sameTower or newAttempt
	if clearsCheckpoints then
		AllJumps.clearCheckpoint(player)
	end

	const loadId =
		SessionStore.setTower(player, towerName, resetTimer, request.keepCheckpoint, tower.noBoosts)
	if loadId == nil then
		return false
	end
	const onStart = request.onStart
	if onStart ~= nil then
		pendingStarts[player] = { loadId = loadId, callback = onStart }
	else
		pendingStarts[player] = nil
	end

	if newAttempt then
		Progress.incrementTowerAttemptAsync(player, towerName)
	end
	if reuseCharacter then
		PlayerCharacter.resetAndTeleportAsync(player, tower.spawnLocation)
	else
		PlayerCharacter.respawnAndTeleportAsync(player, tower.spawnLocation)
	end

	if
		SessionStore.get(player) ~= session
		or session.loadId ~= loadId
		or session.currentTower ~= towerName
	then
		return false
	end

	const newCharacter = player.Character
	holdCharacter(player)
	const useCache = reloadClientObjects and cachedTower[player] == towerName
	const delivery = if reloadClientObjects and not useCache
		then sendClientObjects(player, tower)
		else nil

	BlinkServer.LoadTower.Fire(player, {
		acronym = towerName,
		purist = tower.clientObjects == nil,
		resetTimer = resetTimer,
		clearsCheckpoints = clearsCheckpoints,
		loadId = loadId,
		reuseCharacter = reuseCharacter,
		reloadClientObjects = reloadClientObjects,
		useCachedObjects = useCache,
		spawnCFrame = PlayerCharacter.spawnCFrame(tower.spawnLocation),
		clientObjects = delivery,
	})

	if newAttempt then
		if session.mode == "Practice" then
			PracticeTools.give(player)
		else
			PracticeTools.remove(player)
		end
	end
	PlayerState.updatePlayerInfoStats(session)

	const loaded = SessionStore.finishLoading(player, loadId, newCharacter)
	if loaded then
		task.delay(READY_TIMEOUT, startRun, player, loadId)
	end
	if loaded and newAttempt then
		Events.towerLoaded:Fire(player, towerName, session.mode)
	end
	return loaded
end

const function towerCorners(towerFolder: Instance): (Vector3?, Vector3?)
	local low: Vector3? = nil
	local high: Vector3? = nil
	for _, descendant in towerFolder:QueryDescendants("BasePart") do
		const part = descendant :: BasePart
		const half = part.Size / 2
		const partLow = part.Position - half
		const partHigh = part.Position + half
		low = if low ~= nil then low:Min(partLow) else partLow
		high = if high ~= nil then high:Max(partHigh) else partHigh
	end
	return low, high
end

const function warnStrayCheckpoints(acronym: string, checkpoints: { BasePart }): ()
	if #checkpoints == 0 then
		return
	end
	const low, high = TowerRegistry.box(acronym)
	if low == nil or high == nil then
		return
	end
	for index, checkpoint in checkpoints do
		const position = checkpoint.Position
		const outside = (position - position:Max(low):Min(high)).Magnitude
		if outside > CHECKPOINT_REACH then
			warn(
				`{acronym}'s checkpoint {index} is {math.floor(outside)} studs outside the tower, where `
					.. "nobody climbing it can reach it, so every win is refused as out of order. "
					.. "Ascent Setup's Checkpoints button shows them in place to drag it onto the route."
			)
		end
	end
end

const function findSpawn(acronym: string, towerFolder: Instance): BasePart?
	const spawnLocation: Instance? = towerFolder:FindFirstChild("SpawnLocation")
		or towerFolder:FindFirstChild("Spawn")
	if spawnLocation == nil or not spawnLocation:IsA("BasePart") then
		warn(
			`Skipping {acronym}: it needs a part named SpawnLocation (or Spawn) directly inside `
				.. `Workspace > Towers > {acronym}, where players appear when they enter.`
		)
		return nil
	end
	return spawnLocation
end

const function readCheckpoints(acronym: string): { BasePart }?
	const folder = TOWER_CHECKPOINTS:FindFirstChild(acronym)
	const children = if folder ~= nil then folder:GetChildren() else {}
	const checkpoints: { BasePart } = {}
	for _, checkpoint in children do
		const index = tonumber(checkpoint.Name)
		if
			index == nil
			or index < 1
			or index > #children
			or index % 1 ~= 0
			or tostring(index) ~= checkpoint.Name
			or checkpoints[index] ~= nil
		then
			warn(
				`Skipping {acronym}: invalid or duplicate checkpoint "{checkpoint.Name}". `
					.. "Number the parts 1, 2, 3 with no gaps."
			)
			return nil
		end
		if not checkpoint:IsA("BasePart") then
			warn(`Skipping {acronym}: checkpoint {index} is not a part.`)
			return nil
		end
		checkpoints[index] = checkpoint
	end
	if #checkpoints == 0 and ProjectConfig.checkpointsMissingWarning then
		warn(
			`{acronym} has no checkpoints, so nothing stops a player skipping straight to the `
				.. `winpad. Add them in ServerStorage > TowerCheckpoints > {acronym} (Ascent Setup's `
				.. "Add Checkpoint does it for you), or set checkpointsMissingWarning = false in "
				.. "Config > Project."
		)
	end
	return checkpoints
end

const function readTower(
	towerFolder: Instance,
	spawnLocation: BasePart,
	checkpoints: { BasePart },
	clientObjects: Instance?
): TowerInfo
	const acronym = towerFolder.Name
	const entry = Difficulty.getTower(acronym)
	local noBoosts = towerFolder:HasTag(Tags.noBoosts)
	if entry ~= nil and entry.noBoosts ~= nil then
		noBoosts = entry.noBoosts
	else
		const towerType = Difficulty.getTowerType(entry)
		if towerType ~= nil and towerType.noBoosts == true then
			noBoosts = true
		end
	end

	return {
		name = if entry ~= nil then entry.name else acronym,
		difficulty = if entry ~= nil then Difficulty.getName(entry.difficulty) else "default",
		badgeId = if entry ~= nil then entry.badgeId or 0 else 0,
		ajBadgeId = if entry ~= nil then entry.ajBadgeId or 0 else 0,
		towerPoints = if entry ~= nil then entry.towerPoints or 1 else 1,
		allJumpsPoints = if entry ~= nil then entry.allJumpsPoints else nil,
		noBoosts = noBoosts,

		folder = towerFolder,
		spawnLocation = spawnLocation,
		clientObjects = clientObjects,

		endings = {},

		minimumTime = if entry ~= nil then entry.minimumTime or 0 else 0,
		checkpoints = checkpoints,
		checkpointCount = #checkpoints,
	}
end

const function prepareClientObjects(acronym: string, clientObjects: Instance): ()
	clientObjects.Name = acronym

	const version = clientObjects:GetAttribute("KitVersion")
	if version ~= nil and version ~= FRAMEWORK_VERSION then
		builderWarning(
			`{acronym}'s client objects were built with kit {version}, and this kit runs `
				.. `framework {FRAMEWORK_VERSION}. Check its objects behave as they did.`
		)
	end

	for _, instance in clientObjects:GetDescendants() do
		clientObjectInstances += 1
		if instance:IsA("BasePart") then
			clientObjectParts += 1
			if instance.CollisionGroup == "Default" then
				instance.CollisionGroup = "ClientObjects"
			end
		elseif instance:IsA("NoCollisionConstraint") and version ~= nil then
			builderWarning(
				`{instance:GetFullName()} is a NoCollisionConstraint, which breaks when a `
					.. "tower is loaded in game. Use collision groups instead."
			)
		elseif instance:IsA("ModuleScript") and version ~= nil then
			if instance.Name == "ClientObjectScript" then
				builderWarning(
					`{instance:GetFullName()} is a ClientObjectScript, which v6 client objects `
						.. "no longer run."
				)
				continue
			end

			const thisPointer = pointerTemplate:Clone()
			thisPointer.Value = instance
			thisPointer.Name = instance.Name
			thisPointer.Parent = instance.Parent

			instance.Name =
				`{acronym}_{instance.Name}_{string.sub(HttpService:GenerateGUID(false), 1, 8)}`
			instance.Parent = pointerContainer

			for _, tag: string in instance:GetTags() do
				thisPointer:AddTag(tag)
				instance:RemoveTag(tag)
			end
		end
	end

	clientObjects.Parent = CLIENT_OBJECTS_FOLDER
end

const function warnIncomplete(acronym: string, tower: TowerInfo): ()
	if not Difficulty.isCatalogued(acronym) and ProjectConfig.uncataloguedTowerWarning then
		warn(
			`{acronym} is not in Config > Towers, so no other place in your game can see it. `
				.. "Ascent Setup's Towers window will add it for you."
		)
	end

	if tower.minimumTime == 0 and ProjectConfig.noMinimumTimeWarning then
		warn(
			`{acronym} has no minimum time, so a win faster than anyone could climb it is still `
				.. `accepted. Set minimumTime on towers.{acronym} in Config > Towers or a MinimumTime `
				.. "attribute on the tower, or noMinimumTimeWarning = false in Config > Project."
		)
	end
end

const function initTower(towerFolder: Instance): ()
	if not towerFolder:IsA("Folder") and not towerFolder:IsA("Model") then
		return
	end

	const acronym = towerFolder.Name
	const spawnLocation = findSpawn(acronym, towerFolder)
	if spawnLocation == nil then
		return
	end
	const checkpoints = readCheckpoints(acronym)
	if checkpoints == nil then
		return
	end

	const clientObjects: Instance? = towerFolder:FindFirstChild("ClientSidedObjects")
		or CLIENT_OBJECTS_FOLDER:FindFirstChild(acronym)
	const tower = readTower(towerFolder, spawnLocation, checkpoints, clientObjects)
	TowerAnchor.publish(towerFolder, spawnLocation)
	if clientObjects ~= nil then
		prepareClientObjects(acronym, clientObjects)
	end
	warnIncomplete(acronym, tower)

	towers[acronym] = tower
	warnStrayCheckpoints(acronym, checkpoints)
end

function TowerRegistry.start(): ()
	if started then
		return
	end
	started = true

	Players.PlayerRemoving:Connect(function(player)
		cachedTower[player] = nil
		pendingStarts[player] = nil
	end)
	BlinkServer.ReadyTower.On(function(player, loadId)
		const session = SessionStore.get(player)
		if
			session == nil
			or session.currentTower == ""
			or session.isLoadingTower
			or session.loadId ~= loadId
		then
			return
		end
		startRun(player, loadId)
	end)

	BlinkServer.CleanupClientObjects.On(function(player, loadId, cached)
		const session = SessionStore.get(player)
		if session == nil or session.currentTower == "" or session.loadId ~= loadId then
			return
		end

		cachedTower[player] = if cached and ProjectConfig.cacheClientObjects
			then session.currentTower
			else nil
		const inbox = InstanceDelivery.inbox(player)
		const folder = if inbox ~= nil then inbox:FindFirstChild(CLIENT_OBJECTS_NAME) else nil
		if folder ~= nil then
			folder:Destroy()
		end
	end)

	for _, towerFolder in TOWERS:GetChildren() do
		initTower(towerFolder)
	end

	if const kitSettings = ReplicatedStorage:FindFirstChild("KitSettings") then
		kitSettings:SetAttribute("COPartCount", clientObjectParts)
		kitSettings:SetAttribute("COInstanceCount", clientObjectInstances)
		kitSettings:SetAttribute("KitVersion", FRAMEWORK_VERSION)
	end
end

--- Returns nil for an acronym that isn't loaded in this Area.
function TowerRegistry.get(acronym: string): TowerInfo?
	return towers[acronym]
end

--- Returns the low and high corners of the tower's bounds, or two nil values if unavailable.
function TowerRegistry.box(acronym: string): (Vector3?, Vector3?)
	const tower = towers[acronym]
	if tower == nil then
		return nil, nil
	end
	const found = towerBoxes[acronym]
	if found ~= nil then
		return found.low, found.high
	end
	const low, high = towerCorners(tower.folder)
	if low == nil or high == nil then
		return nil, nil
	end
	towerBoxes[acronym] = { low = low, high = high }
	return low, high
end

--- Tests checkpoint placement against the tower bounds. A known tower without bounds passes this check.
function TowerRegistry.isWithinReach(acronym: string, position: Vector3): boolean
	if towers[acronym] == nil then
		return false
	end
	const low, high = TowerRegistry.box(acronym)
	if low == nil or high == nil then
		return true
	end
	return (position - position:Max(low):Min(high)).Magnitude <= CHECKPOINT_REACH
end

--- Visits every loaded tower in this place, in no guaranteed order.
function TowerRegistry.forEach(callback: (string, TowerInfo) -> ()): ()
	for acronym, tower in towers do
		callback(acronym, tower)
	end
end

--- Load a tower by acronym after checking that the player has unlocked its Area.
function TowerRegistry.loadForPlayerAsync(
	player: Player,
	towerName: string,
	request: LoadRequest?
): boolean
	const session = SessionStore.get(player)
	if session == nil or towers[towerName] == nil then
		return false
	end

	return loadSessionTowerAsync(session, towerName, request or {})
end

--- Rebuilds the current tower's client objects without starting another attempt or resetting the timer.
function TowerRegistry.resetClientObjectsAsync(player: Player): boolean
	const session = SessionStore.get(player)
	if session == nil or session.currentTower == "" then
		return false
	end

	return TowerRegistry.loadForPlayerAsync(player, session.currentTower, {
		resetTimer = false,
		reuseCharacter = true,
		keepClientObjects = false,
		newAttempt = false,
		keepCheckpoint = true,
	})
end

return TowerRegistry
