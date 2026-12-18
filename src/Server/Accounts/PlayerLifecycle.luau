const Players = game:GetService("Players")
const ServerStorage = game:GetService("ServerStorage")
const Workspace = game:GetService("Workspace")

const AccountData = require("@Shared/Accounts/AccountData")
const AllJumps = require("@Server/Towers/AllJumps")
const BlinkServer = require("@ServerNetwork/BlinkServer")
const ConfigTypes = require("@Shared/ConfigTypes")
const Cooldown = require("@Server/Cooldown")
const Events = require("@Server/Events")
const EverpresentCOs = require("@Server/ClientObjects/EverpresentCOs")
const Godmode = require("@Server/Towers/Godmode")
const InstanceDelivery = require("@Shared/InstanceDelivery")
const Instances = require("@Shared/Instances")
const PlayerCharacter = require("@Shared/Accounts/PlayerCharacter")
const PlayerState = require("@Server/Accounts/PlayerState")
const PlayerTeams = require("@Server/Accounts/PlayerTeams")
const PracticeTools = require("@Server/Towers/PracticeTools")
const Progress = require("@Server/Accounts/Progress")
const ProjectConfig = require("@Config/Project")
const SessionStore = require("@Server/Accounts/SessionStore")
const TowerRegistry = require("@Server/Towers/TowerRegistry")
const TowerRush = require("@Server/Towers/TowerRush")
const TowerTools = require("@Server/Towers/TowerTools")
const TowerTypes = require("@Shared/Towers/TowerTypes")
const Trove = require("@Packages/trove")

local EVERPRESENT_COS: Folder
const MARKERS = Instances.waitForChildAsync(Workspace, "Markers") :: Folder
const MODE_REQUEST_COOLDOWN = 2
const RESET_REQUEST_COOLDOWN = 0.5
const REBUILD_FLOOR = 0.5
const Data = AccountData.Server
const modeRequests = Cooldown.every(MODE_REQUEST_COOLDOWN)
const resetRequests = Cooldown.every(RESET_REQUEST_COOLDOWN)
const rebuildRequests = Cooldown.every(1)
const playerCleanups: { [Player]: (() -> ())? } = {}
const pendingCheckpointDeaths: { [Player]: string? } = {}
const pendingRestartDeaths: { [Player]: string? } = {}
const leaveWriters: { (Player, TowerTypes.PlayerInfo) -> () } = {}
const PlayerLifecycle = {}
local started = false

const function usesCheckpointMode(mode: TowerTypes.PlayerMode): boolean
	return mode == "AllJumps" or mode == "Practice"
end

const function canRestart(session: TowerTypes.PlayerInfo): boolean
	if session.currentTower == "" then
		return false
	end
	const cooldown = if usesCheckpointMode(session.mode)
		then ProjectConfig.restartCooldown
		else math.max(ProjectConfig.restartCooldown, REBUILD_FLOOR)
	return session.gameTimer - session.lastRestart >= cooldown
end

const function isBusy(session: TowerTypes.PlayerInfo): boolean
	return session.isLoadingTower or session.touchEventBusy
end

const function restartsOnDeath(player: Player): boolean
	return Data.GetState(player) == "Ready" and Data.Get(player).settings.restartOnDeath.Get()
end

--[=[
	Says a run ended without a win, before anything resets it. The run is
	copied now, because every listener runs later, in a thread of its own.
]=]
const function endRun(session: TowerTypes.PlayerInfo, reason: ConfigTypes.RunEndReason): ()
	if session.currentTower == "" then
		return
	end
	const tower = TowerRegistry.get(session.currentTower)
	Events.runEnded:Fire(session.player, {
		tower = session.currentTower,
		reason = reason,
		time = SessionStore.currentTowerTime(session),
		mode = session.mode,
		checkpoints = math.max(session.currentCheckpoint - 1, 0),
		checkpointCount = if tower ~= nil then tower.checkpointCount else 0,
		boosted = session.boostItemUsed,
		rush = if session.currentTowerRush ~= "" then session.currentTowerRush else nil,
		modifiers = table.clone(session.modifiers),
	})
end

const function saveTimeSpentAsync(session: TowerTypes.PlayerInfo): ()
	Progress.addTowerTimeSpentAsync(
		session.player,
		session.currentTower,
		SessionStore.currentTowerTime(session)
	)
end

const function onEverpresentCOsRequested(player: Player): InstanceDelivery.Descriptor?
	return EverpresentCOs.request(player, EVERPRESENT_COS)
end

function PlayerLifecycle.restartTowerAsync(
	player: Player,
	ignoreCooldown: boolean?,
	reason: ConfigTypes.RunEndReason?
): boolean
	const session = SessionStore.get(player)
	if session == nil or session.currentTower == "" or isBusy(session) then
		return false
	end
	if not ignoreCooldown and not canRestart(session) then
		return false
	end
	endRun(session, reason or "restarted")

	SessionStore.update(player, { lastRestart = session.gameTimer })

	saveTimeSpentAsync(session)
	AllJumps.clearCheckpoint(player)

	const keepClientObjects = usesCheckpointMode(session.mode)

	if session.currentTowerRush == "" then
		return TowerRegistry.loadForPlayerAsync(player, session.currentTower, {
			keepClientObjects = keepClientObjects,
		})
	elseif ProjectConfig.restartResetsTowerRush then
		return TowerRush.loadTowerRushAsync(
			session,
			session.currentTowerRush,
			false,
			keepClientObjects
		)
	end

	SessionStore.update(player, { currentTowerRushSplitTime = session.towerTimer })
	return TowerRegistry.loadForPlayerAsync(player, session.currentTower, {
		resetTimer = false,
		keepClientObjects = keepClientObjects,
	})
end

const function onPlayerRequestRestart(player: Player): ()
	PlayerLifecycle.restartTowerAsync(player, false)
end

const function onPlayerRequestReset(player: Player): ()
	if not resetRequests.allow(player) then
		return
	end
	const session = SessionStore.get(player)
	if session ~= nil and isBusy(session) then
		return
	end

	const character = player.Character
	const humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid ~= nil and humanoid.Health > 0 then
		-- A deliberate Roblox reset should not be intercepted as checkpoint damage.
		if
			session ~= nil
			and usesCheckpointMode(session.mode)
			and session.currentTower ~= ""
			and restartsOnDeath(player)
		then
			PlayerLifecycle.restartTowerAsync(player, true, "died")
			return
		end
		humanoid.Health = 0
	end
end

const function onPlayerRequestResetClientObjects(player: Player): ()
	const session = SessionStore.get(player)
	if
		session == nil
		or not usesCheckpointMode(session.mode)
		or isBusy(session)
		or not canRestart(session)
		or not rebuildRequests.allow(player)
	then
		return
	end
	SessionStore.update(player, { lastRestart = session.gameTimer })
	TowerRegistry.resetClientObjectsAsync(player)
end

function PlayerLifecycle.exitTowerAsync(player: Player): boolean
	const session = SessionStore.get(player)
	if session == nil or session.currentTower == "" or isBusy(session) then
		return false
	end

	saveTimeSpentAsync(session)
	AllJumps.clearCheckpoint(player)

	const spawnLocation = MARKERS:FindFirstChild("SpawnLocation", true) :: BasePart?

	endRun(session, "exited")
	const leftTower = session.currentTower
	player.Team = PlayerTeams.start
	Godmode.clear(player)
	BlinkServer.UnloadTower.Fire(player)
	SessionStore.resetRun(player)
	PracticeTools.remove(player)
	Events.towerLeft:Fire(player, leftTower)

	PlayerState.refresh(player)

	if spawnLocation ~= nil and spawnLocation:IsA("BasePart") then
		PlayerCharacter.respawnAndTeleportAsync(player, spawnLocation)
	else
		player:LoadCharacterAsync()
	end

	return true
end

function PlayerLifecycle.beginRunAsync(
	player: Player,
	mode: TowerTypes.PlayerMode,
	reason: ConfigTypes.RunEndReason
): boolean
	const session = SessionStore.get(player)
	if session == nil or isBusy(session) then
		return false
	end
	Godmode.clear(player)

	if session.currentTower ~= "" then
		endRun(session, reason)
		saveTimeSpentAsync(session)
	end
	AllJumps.clearCheckpoint(player)
	SessionStore.setMode(player, mode)
	PlayerState.refresh(player)
	PracticeTools.remove(player)
	return true
end

function PlayerLifecycle.setModeAsync(player: Player, mode: TowerTypes.PlayerMode): boolean
	const session = SessionStore.get(player)
	if session == nil or session.mode == mode or isBusy(session) then
		return false
	end
	if mode == "Practice" and session.currentTowerRush ~= "" then
		return false
	end
	Godmode.clear(player)

	if session.currentTower ~= "" then
		endRun(
			session,
			if mode == "Practice"
				then "practice"
				elseif mode == "AllJumps" then "allJumps"
				else "normal"
		)
		if mode ~= "Practice" then
			saveTimeSpentAsync(session)
		end
	end
	SessionStore.setMode(player, mode)
	if session.currentTower ~= "" then
		if mode == "Practice" then
			PracticeTools.give(player)
		elseif session.currentTowerRush == "" then
			TowerRegistry.loadForPlayerAsync(player, session.currentTower)
		else
			TowerRush.loadTowerRushAsync(session, session.currentTowerRush)
		end
	end

	PlayerState.refresh(player)

	if mode ~= "Practice" or session.currentTower == "" then
		PracticeTools.remove(player)
	end

	return true
end

const function requestModeAsync(player: Player, mode: TowerTypes.PlayerMode): ()
	const session = SessionStore.get(player)
	if session == nil or session.currentTower == "" or not modeRequests.allow(player) then
		return
	end
	PlayerLifecycle.setModeAsync(player, mode)
end

const function onPlayerSetAllJumpsMode(player: Player, enabled: boolean): ()
	requestModeAsync(player, if enabled then "AllJumps" else "Normal")
end

const function onPlayerSetPracticeMode(player: Player, enabled: boolean): ()
	requestModeAsync(player, if enabled then "Practice" else "Normal")
end

const function setupHealthMonitoring(
	player: Player,
	humanoid: Humanoid,
	characterTrove: Trove.Trove
): ()
	local handlingDeath = false
	local characterDied = false

	characterTrove:Add(humanoid:GetPropertyChangedSignal("Health"):Connect(function()
		if handlingDeath or humanoid.Parent == nil or humanoid.Parent ~= player.Character then
			return
		end

		const session = SessionStore.get(player)
		if session == nil or humanoid.Health > 0 then
			return
		end
		const checkpointMode = usesCheckpointMode(session.mode)
		const dead = characterDied or humanoid:GetState() == Enum.HumanoidStateType.Dead
		-- Zero health can still be recovered without losing the character.
		const restarts = (not checkpointMode or dead)
			and session.currentTower ~= ""
			and restartsOnDeath(player)
		if not restarts and not checkpointMode then
			return
		end

		handlingDeath = true
		if dead then
			if session.currentTower ~= "" then
				const pending = if restarts then pendingRestartDeaths else pendingCheckpointDeaths
				pending[player] = session.currentTower
			end
			return
		end

		humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
		humanoid.Health = humanoid.MaxHealth

		if restarts then
			task.spawn(function()
				PlayerLifecycle.restartTowerAsync(player, true, "died")
			end)
		else
			const tower = TowerRegistry.get(session.currentTower)
			if tower ~= nil then
				AllJumps.teleportToCheckpoint(session, tower, true)
			end
		end

		task.defer(function()
			if player.Character == nil or humanoid.Parent ~= player.Character then
				return
			end

			humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, true)
			if
				not characterDied
				and humanoid.Health > 0
				and humanoid:GetState() ~= Enum.HumanoidStateType.Dead
			then
				handlingDeath = false
			end
		end)
	end))

	characterTrove:Add(humanoid.Died:Connect(function()
		characterDied = true
		const session = SessionStore.get(player)
		if session == nil or session.currentTower == "" or humanoid.Parent ~= player.Character then
			return
		end
		if restartsOnDeath(player) then
			pendingRestartDeaths[player] = session.currentTower
		elseif usesCheckpointMode(session.mode) then
			pendingCheckpointDeaths[player] = session.currentTower
		end
	end))
end

const function onCharacterAdded(player: Player, character: Model, characterTrove: Trove.Trove): ()
	const humanoid = character:FindFirstChildOfClass("Humanoid")
	const session = SessionStore.get(player)
	if session == nil or humanoid == nil or player.Character ~= character then
		return
	end

	if humanoid.RigType == Enum.HumanoidRigType.R15 and ProjectConfig.r15Warning then
		warn(
			`{player.Name} spawned as R15, and the kit's towers are built for R6. Set Avatar Type to `
				.. "R6 under Game Settings > Avatar, or r15Warning = false in Config > Project."
		)
	end

	if player.Team ~= PlayerTeams.winners then
		player.Team = PlayerTeams.start
	end

	characterTrove:Add(character.ChildAdded:Connect(function(item)
		if item:IsA("Tool") then
			TowerTools.handleToolEquipped(player, item)
		end
	end))
	for _, item in character:GetChildren() do
		if item:IsA("Tool") then
			task.defer(TowerTools.handleToolEquipped, player, item)
		end
	end

	setupHealthMonitoring(player, humanoid, characterTrove)

	const isTowerLoadCharacter = session.isLoadingTower or session.towerCharacter == character
	const checkpointDeathTower = pendingCheckpointDeaths[player]
	pendingCheckpointDeaths[player] = nil
	const restartDeathTower = pendingRestartDeaths[player]
	pendingRestartDeaths[player] = nil

	if isTowerLoadCharacter then
		return
	end

	if restartDeathTower ~= nil and restartDeathTower == session.currentTower then
		task.spawn(function()
			PlayerLifecycle.restartTowerAsync(player, true, "died")
		end)
		return
	end

	if usesCheckpointMode(session.mode) and session.currentTower ~= "" then
		const tower = TowerRegistry.get(session.currentTower)
		if tower ~= nil then
			AllJumps.teleportToCheckpoint(
				session,
				tower,
				checkpointDeathTower == session.currentTower
			)
		end
		return
	end

	const leftTower = session.currentTower
	if leftTower ~= "" then
		endRun(session, "died")
		saveTimeSpentAsync(session)
	end

	BlinkServer.UnloadTower.Fire(player)
	SessionStore.resetRun(player)
	PracticeTools.remove(player)
	if leftTower ~= "" then
		Events.towerLeft:Fire(player, leftTower)
	end

	PlayerState.refresh(player)
end

const function createPlayerInfo(player: Player): TowerTypes.PlayerInfo
	return {
		player = player,
		gameTimer = 0,
		lastRestart = 0,
		currentTower = "",
		currentCheckpoint = 0,
		boostItemNames = {},
		boostItemUsed = false,
		towerTimer = 0,
		mode = "Normal",
		currentTowerRush = "",
		currentTowerRushIndex = 0,
		currentTowerRushSplitTime = 0,
		touchEventBusy = false,
		isLoadingTower = false,
		awaitingReady = false,
		modifiers = {},
		loadId = 0,
		towerCharacter = nil,
		debugItemUsed = false,
	}
end

const function initializePlayer(player: Player): ()
	const kitConfig = Instance.new("Configuration")
	kitConfig.Name = "KitConfiguration"
	kitConfig.Parent = player

	const info = createPlayerInfo(player)

	SessionStore.add(player, info)
	PlayerState.updatePlayerInfoStats(info)

	player.Team = PlayerTeams.start
end

const function removePlayer(player: Player): ()
	EverpresentCOs.clear(player)
	const cleanup = playerCleanups[player]
	if cleanup ~= nil then
		cleanup()
		playerCleanups[player] = nil
	end

	pendingCheckpointDeaths[player] = nil
	pendingRestartDeaths[player] = nil
	-- Deferred, so Scribe's own leave handler still finds the run whichever of
	-- the two Roblox calls first. See the leave hook in startAsync. The
	-- checkpoints too: the leave autosave writes them.
	task.defer(SessionStore.remove, player)
	task.defer(AllJumps.clearCheckpoint, player)
end

const function addPlayer(player: Player): ()
	if playerCleanups[player] ~= nil then
		return
	end

	initializePlayer(player)

	const playerTrove = Trove.new()
	playerCleanups[player] = playerTrove:WrapClean()

	const characterTrove = playerTrove:Extend()
	const function addCharacter(character: Model): ()
		characterTrove:Clean()
		task.defer(onCharacterAdded, player, character, characterTrove)
	end

	playerTrove:Add(player.CharacterAdded:Connect(addCharacter))
	if player.Character ~= nil then
		addCharacter(player.Character)
	end
end

function PlayerLifecycle.startAsync(): ()
	if started then
		return
	end
	started = true

	EVERPRESENT_COS = Instances.waitForChildAsync(ServerStorage, "EverpresentCOs") :: Folder

	AccountData.onLeave(function(player)
		const session = SessionStore.get(player)
		if session ~= nil and session.currentTower ~= "" then
			for _, write in leaveWriters do
				write(player, session)
			end
			endRun(session, "quit")
			saveTimeSpentAsync(session)
			Events.towerLeft:Fire(player, session.currentTower)
		end
	end)

	Players.PlayerAdded:Connect(addPlayer)
	Players.PlayerRemoving:Connect(removePlayer)
	for _, player in Players:GetPlayers() do
		task.defer(addPlayer, player)
	end
	-- A disabled mode keeps the listener NetworkDefaults gave it, which drops
	-- what arrives, so a crafted remote cannot reach it.
	if ProjectConfig.allJumpsEnabled then
		BlinkServer.SetAllJumpsMode.On(onPlayerSetAllJumpsMode)
	end
	if ProjectConfig.practiceEnabled then
		BlinkServer.SetPracticeMode.On(onPlayerSetPracticeMode)
	end
	BlinkServer.RequestEverpresentCOs.On(onEverpresentCOsRequested)
	BlinkServer.RequestRestart.On(onPlayerRequestRestart)
	BlinkServer.RequestReset.On(onPlayerRequestReset)
	BlinkServer.RequestResetClientObjects.On(onPlayerRequestResetClientObjects)
	BlinkServer.RequestExitTower.On(function(player)
		PlayerLifecycle.exitTowerAsync(player)
	end)
end

--[=[
	Gives a feature the last word on a leaving player's save, before the run
	ends and before Scribe's final save. `write` must not yield, and runs only
	for a player who was in a tower.
]=]
function PlayerLifecycle.onLeave(write: (Player, TowerTypes.PlayerInfo) -> ()): ()
	table.insert(leaveWriters, write)
end

--- Returns the live session, or nil if absent. Treat it as read-only in your scripts.
function PlayerLifecycle.getSession(player: Player): TowerTypes.PlayerInfo?
	return SessionStore.get(player)
end

return PlayerLifecycle
