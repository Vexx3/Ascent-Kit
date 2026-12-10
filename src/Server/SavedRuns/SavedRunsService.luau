const HttpService = game:GetService("HttpService")
const LogService = game:GetService("LogService")
const Players = game:GetService("Players")
const TextService = game:GetService("TextService")

const AccountData = require("@Shared/Accounts/AccountData")
const AccountTypes = require("@Shared/Accounts/AccountTypes")
const AllJumps = require("@Server/Towers/AllJumps")
const Areas = require("@Shared/Teleport/Areas")
const BlinkServer = require("@ServerNetwork/BlinkServer")
const ClientInput = require("@Shared/ClientInput")
const Cooldown = require("@Server/Cooldown")
const Events = require("@Server/Events")
const Formatting = require("@Shared/Formatting")
const LagFreeService = require("@Server/Teleport/PersonalServers/LagFreeService")
const MessagesConfig = require("@Config/Messages")
const ModifierRules = require("@Shared/Modifiers/ModifierRules")
const PlayerLifecycle = require("@Server/Accounts/PlayerLifecycle")
const PlayerState = require("@Server/Accounts/PlayerState")
const SavedRunPlacement = require("@Server/SavedRuns/SavedRunPlacement")
const SavedRunSlots = require("@Shared/SavedRuns/SavedRunSlots")
const SessionStore = require("@Server/Accounts/SessionStore")
const TeleportRequirements = require("@Shared/Teleport/TeleportRequirements")
const TeleportService = require("@Server/Teleport/TeleportService")
const TowerRegistry = require("@Server/Towers/TowerRegistry")
const TowerTypes = require("@Shared/Towers/TowerTypes")
const TowersConfig = require("@Config/Towers")

type Result = BlinkServer.SavedRunResult
type SavedRun = AccountTypes.SavedRun
type SavedRunState = AccountTypes.SavedRunState
type SavedCheckpoint = AccountTypes.SavedCheckpoint
type PlayerInfo = TowerTypes.PlayerInfo
type Accessor = AccountData.PlayerAccessor

type Run = {
	id: string,
	slot: number?,
}

-- SetTeleportData takes exactly this, and tables are invariant: a literal typed
-- by its own contents is refused.
type TeleportData =
	boolean
	| buffer
	| number
	| string
	| { [number]: TeleportData }
	| { [string]: TeleportData }

const AUTOSAVE_TICK = 1
const RESUME_KEY = "resumeSavedRun"
const ARRIVAL_GRACE = 2
const ARRIVAL_TIMEOUT = 30
const MAX_BOOST_ITEMS = 32
const MAX_BOOST_NAME = 64

const Data = AccountData.Server
const config = SavedRunSlots.config()
const requests = Cooldown.every(if config ~= nil then config.cooldown else 1)
const edits = Cooldown.burst(4, 8)
const runs: { [Player]: Run? } = {}
const lastAutoSave: { [Player]: number? } = {}
const fullRuns: { [Player]: string? } = {}
const overwrites: { [Player]: { runId: string, slot: number, replacedRunId: string }? } = {}
const declined: { [Player]: string? } = {}
local started = false

const SavedRunsService = {}

const function dataOf(player: Player): Accessor?
	return if Data.GetState(player) == "Ready" then Data.Get(player) else nil
end

const function savedAt(data: Accessor, slot: number): SavedRun?
	return (data.savedRuns.Child(slot).Get() :: unknown) :: SavedRun?
end

const function stateAt(data: Accessor, slot: number): SavedRunState?
	return (data.savedRunStates.Child(slot).Get() :: unknown) :: SavedRunState?
end

const function lockOf(player: Player, data: Accessor, slot: number): SavedRunSlots.Lock?
	return SavedRunSlots.lock(slot, data.allJumps.Get(), function(name)
		return Data.Owns(player, name)
	end)
end

const function isBusy(session: PlayerInfo): boolean
	return session.isLoadingTower or session.touchEventBusy or session.awaitingReady
end

const function canSave(session: PlayerInfo): boolean
	return session.mode == "AllJumps" and session.currentTower ~= "" and not isBusy(session)
end

const function runOf(player: Player): Run
	const existing = runs[player]
	if existing ~= nil then
		return existing
	end
	const run: Run = { id = HttpService:GenerateGUID(false) }
	runs[player] = run
	return run
end

const function areaOf(towerName: string): Areas.Area?
	const tower = TowersConfig.towers[towerName]
	if tower == nil then
		return nil
	end
	for _, area in Areas.list() do
		if area.id == tower.area then
			return area
		end
	end
	return nil
end

const function defaultName(data: Accessor, tower: string, slot: number): string
	const taken: { [string]: boolean } = {}
	for index = 1, SavedRunSlots.count() do
		const other = savedAt(data, index)
		if index ~= slot and other ~= nil then
			taken[other.name] = true
		end
	end
	const base = SavedRunSlots.cleanName(SavedRunSlots.towerName(tower)) or tower
	local name = base
	local copy = 1
	while taken[name] do
		copy += 1
		name = `{base} ({copy})`
	end
	return name
end

const function boostItems(names: { [string]: string }): { [string]: string }
	const kept: { [string]: string } = {}
	local count = 0
	for key, value in names do
		if count >= MAX_BOOST_ITEMS then
			break
		end
		if #key <= MAX_BOOST_NAME then
			kept[key] = string.sub(value, 1, MAX_BOOST_NAME)
			count += 1
		end
	end
	return kept
end

const function snapshot(
	player: Player,
	session: PlayerInfo,
	run: Run,
	name: string,
	locked: boolean
): (SavedRun?, SavedRunState?)
	const stack = AllJumps.checkpoints(player, session.currentTower)
	if #stack == 0 then
		return nil, nil
	end
	const checkpoints: { SavedCheckpoint } = {}
	for index = math.max(1, #stack - SavedRunSlots.maxCheckpoints() + 1), #stack do
		const checkpoint = stack[index]
		table.insert(checkpoints, {
			character = checkpoint.CharacterCFrame,
			camera = checkpoint.CameraCFrame,
			velocity = checkpoint.LinearVelocity,
			spin = checkpoint.AngularVelocity,
			state = string.sub(checkpoint.HumanoidState, 1, 32),
		})
	end

	const rushKey = session.currentTowerRush
	const rush = if rushKey ~= "" then TowersConfig.rushes[rushKey] else nil
	const placement = SavedRunPlacement.record(session.currentTower)
	const summary: SavedRun = {
		name = name,
		tower = if rush ~= nil then rushKey else session.currentTower,
		rushIndex = if rush ~= nil then session.currentTowerRushIndex else 0,
		rushCount = if rush ~= nil then #rush.towers else 0,
		time = session.towerTimer,
		checkpoints = #checkpoints,
		boosted = session.boostItemUsed,
		locked = locked,
		savedAt = os.time(),
		runId = run.id,
		modifiers = ModifierRules.encode(session.modifiers),
	}
	const state: SavedRunState = {
		towerName = session.currentTower,
		anchor = placement.anchor,
		base = placement.base,
		size = placement.size,
		layout = placement.layout,
		towerCheckpoint = session.currentCheckpoint,
		rushSplit = if rush ~= nil then session.currentTowerRushSplitTime else 0,
		boostItemNames = boostItems(session.boostItemNames),
		debug = session.debugItemUsed,
		checkpoints = checkpoints,
		objects = stack[#stack].objects or "",
	}
	return summary, state
end

const function writeSlot(
	player: Player,
	data: Accessor,
	slot: number,
	summary: SavedRun,
	state: SavedRunState
): boolean
	const success, message = Data.Transaction(player, function()
		data.savedRuns.Child(slot).Set(summary)
		data.savedRunStates.Child(slot).Set(state)
	end)
	if not success then
		LogService:Warn("Could not save a run for {player} to slot {slot}: {reason}", {
			player = player.Name,
			userId = player.UserId,
			slot = slot,
			reason = tostring(message),
		})
	end
	return success
end

const function saveTo(player: Player, data: Accessor, session: PlayerInfo, slot: number): boolean
	const run = runOf(player)
	const existing = savedAt(data, slot)
	const tower = if session.currentTowerRush ~= ""
		then session.currentTowerRush
		else session.currentTower
	const name = if existing ~= nil and existing.runId == run.id
		then existing.name
		else defaultName(data, tower, slot)
	const summary, state = snapshot(player, session, run, name, false)
	if summary == nil or state == nil or not writeSlot(player, data, slot, summary, state) then
		return false
	end
	run.slot = slot
	if data.settings.autoSaveSlot.Get() ~= slot then
		data.settings.autoSaveSlot.Set(slot)
	end
	lastAutoSave[player] = os.clock()
	return true
end

const function save(player: Player, slot: number): Result
	const data = dataOf(player)
	const session = SessionStore.get(player)
	if config == nil or data == nil or session == nil then
		return "Unavailable"
	end
	if not SavedRunSlots.isOffered(slot) or lockOf(player, data, slot) ~= nil then
		return "Locked"
	end
	if session.mode ~= "AllJumps" or session.currentTower == "" then
		return "NotAllJumps"
	end
	if ModifierRules.blocksSavedRuns(session.modifiers) ~= nil then
		return "NotWithModifiers"
	end
	if isBusy(session) then
		return "Busy"
	end
	const existing = savedAt(data, slot)
	if existing ~= nil and existing.locked then
		return "SlotLocked"
	end
	if #AllJumps.checkpoints(player, session.currentTower) == 0 then
		return "NoCheckpoint"
	end
	if not requests.allow(player) then
		return "Cooldown"
	end
	return if saveTo(player, data, session, slot) then "Saved" else "Unavailable"
end

const function autoSaveSlot(player: Player, data: Accessor, run: Run): number?
	const function usable(slot: number): boolean
		return SavedRunSlots.isOffered(slot) and lockOf(player, data, slot) == nil
	end
	const function free(slot: number): boolean
		return usable(slot) and savedAt(data, slot) == nil
	end

	const own = run.slot
	if own ~= nil and usable(own) then
		const held = savedAt(data, own)
		if held == nil or (held.runId == run.id and not held.locked) then
			return own
		end
	end
	const picked = data.settings.autoSaveSlot.Get()
	if free(picked) then
		return picked
	end
	for slot = 1, SavedRunSlots.count() do
		if free(slot) then
			return slot
		end
	end
	return nil
end

const function overwritable(player: Player, data: Accessor): (number, SavedRun?)
	const picked = data.settings.autoSaveSlot.Get()
	const held = savedAt(data, picked)
	if
		held == nil
		or held.locked
		or not SavedRunSlots.isOffered(picked)
		or lockOf(player, data, picked) ~= nil
	then
		return picked, nil
	end
	return picked, held
end

const function autoSave(player: Player, data: Accessor, session: PlayerInfo, mayAsk: boolean): ()
	lastAutoSave[player] = os.clock()
	if #AllJumps.checkpoints(player, session.currentTower) == 0 then
		return
	end
	const run = runOf(player)
	if declined[player] == run.id then
		return
	end
	const slot = autoSaveSlot(player, data, run)
	if slot ~= nil then
		saveTo(player, data, session, slot)
		return
	end

	const messages = MessagesConfig.savedRuns
	-- The client's dialog can outlive its run. Wait for that answer before
	-- offering another overwrite on this connection.
	if overwrites[player] ~= nil then
		return
	end
	const candidate, held = overwritable(player, data)
	if held ~= nil and mayAsk and messages ~= nil and messages.autoSaveOverwrite ~= nil then
		overwrites[player] = { runId = run.id, slot = candidate, replacedRunId = held.runId }
		BlinkServer.SavedRunOverwritePrompt.Fire(player, candidate)
		return
	end
	if fullRuns[player] ~= run.id and messages ~= nil then
		fullRuns[player] = run.id
		BlinkServer.ClientNotification.Fire(player, messages.autoSaveFull, nil, "Error")
	end
end

const function wantsAutoSave(player: Player, session: PlayerInfo): Accessor?
	const data = dataOf(player)
	if
		data == nil
		or not canSave(session)
		or not data.settings.autoSaveRuns.Get()
		or ModifierRules.blocksSavedRuns(session.modifiers) ~= nil
	then
		return nil
	end
	return data
end

const function autoSaveTick(): ()
	if config == nil then
		return
	end
	const now = os.clock()
	for _, player in Players:GetPlayers() do
		const session = SessionStore.get(player)
		const data = if session ~= nil then wantsAutoSave(player, session) else nil
		if
			session ~= nil
			and data ~= nil
			and now - (lastAutoSave[player] or 0) >= SavedRunSlots.autoSaveInterval()
		then
			autoSave(player, data, session, true)
		end
	end
end

const function answerOverwrite(player: Player, overwrite: boolean): ()
	const asked = overwrites[player]
	const run = runs[player]
	if asked == nil then
		return
	end
	overwrites[player] = nil
	if run == nil or run.id ~= asked.runId then
		return
	end
	if not overwrite then
		declined[player] = asked.runId
		return
	end
	const session = SessionStore.get(player)
	const data = if session ~= nil then wantsAutoSave(player, session) else nil
	if session == nil or data == nil or autoSaveSlot(player, data, run) ~= nil then
		return
	end
	const slot, held = overwritable(player, data)
	if slot == asked.slot and held ~= nil and held.runId == asked.replacedRunId then
		saveTo(player, data, session, slot)
	end
end

const function moveCharacter(player: Player, cframe: CFrame): ()
	const character = player.Character
	const root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
	if root ~= nil and root:IsA("BasePart") then
		root.CFrame = cframe
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end
end

const function resumeAsync(
	player: Player,
	data: Accessor,
	slot: number,
	run: SavedRun,
	state: SavedRunState,
	towerName: string,
	rushIndex: number,
	checkpoints: { AllJumps.CheckpointState },
	towerCheckpoint: number,
	objects: string?
): boolean
	if not PlayerLifecycle.beginRunAsync(player, "AllJumps", "savedRun") then
		return false
	end
	const rush = if run.rushCount > 0 then TowersConfig.rushes[run.tower] else nil
	SessionStore.update(player, {
		currentTowerRush = if rush ~= nil then run.tower else "",
		currentTowerRushIndex = if rush ~= nil then rushIndex else 0,
		currentTowerRushSplitTime = if rush ~= nil then state.rushSplit else 0,
		modifiers = ModifierRules.keepAllowed(ModifierRules.decode(run.modifiers), "AllJumps"),
	})

	const loaded = TowerRegistry.loadForPlayerAsync(player, towerName, {
		newAttempt = false,
		onStart = function()
			const session = SessionStore.get(player)
			const tower = TowerRegistry.get(towerName)
			if session ~= nil and tower ~= nil and session.currentTower == towerName then
				AllJumps.teleportToCheckpoint(session, tower)
			end
		end,
	})
	const session = SessionStore.get(player)
	if not loaded or session == nil or session.currentTower ~= towerName then
		return false
	end

	SessionStore.update(player, {
		towerTimer = run.time,
		currentCheckpoint = towerCheckpoint,
		boostItemUsed = run.boosted,
		boostItemNames = boostItems(state.boostItemNames),
		debugItemUsed = state.debug,
	})
	AllJumps.restoreCheckpoints(player, towerName, checkpoints, objects)
	const last = checkpoints[#checkpoints]
	if last ~= nil then
		moveCharacter(player, last.CharacterCFrame)
	end
	PlayerState.updatePlayerInfoStats(session)

	BlinkServer.SavedRunRestore.Fire(player, {
		loadId = session.loadId,
		checkpoints = checkpoints,
		objects = objects,
	})
	BlinkServer.UpdateTowerRush.Fire(
		player,
		if rush ~= nil then rushIndex else 0,
		if rush ~= nil then #rush.towers else 0
	)

	runs[player] = { id = run.runId, slot = slot }
	fullRuns[player] = nil
	lastAutoSave[player] = os.clock()
	if data.settings.autoSaveSlot.Get() ~= slot then
		data.settings.autoSaveSlot.Set(slot)
	end
	return true
end

const function teleportToRunAsync(player: Player, towerName: string, slot: number): Result
	const area = areaOf(towerName)
	if area == nil or area.placeId == 0 or area.placeId == game.PlaceId then
		return "Missing"
	end
	const world, resolved = TeleportRequirements.findArea(area.worldId, area.id)
	if world == nil or resolved == nil then
		return "Missing"
	end
	if not TeleportService.canEnter(player, world, resolved) then
		return "AreaLocked"
	end
	const options = Instance.new("TeleportOptions")
	const data: { [string]: TeleportData } = { [RESUME_KEY] = slot }
	options:SetTeleportData(data)
	TeleportService.teleportAsync(player, area.placeId, options, nil, nil, area.name)
	return "Teleporting"
end

const function loadAsync(player: Player, slot: number, mayTeleport: boolean): Result
	const data = dataOf(player)
	const session = SessionStore.get(player)
	if config == nil or data == nil or session == nil then
		return "Unavailable"
	end
	const run = savedAt(data, slot)
	const state = stateAt(data, slot)
	if run == nil or state == nil then
		return "Empty"
	end
	if isBusy(session) then
		return "Busy"
	end
	const towerName, rushIndex = SavedRunPlacement.towerOf(run, state)
	if towerName == nil then
		return "Missing"
	end
	if not requests.allow(player) then
		return "Cooldown"
	end
	if LagFreeService.removed(run.tower) or LagFreeService.removed(towerName) then
		return "NotInThisServer"
	end
	if TowerRegistry.get(towerName) == nil then
		return if mayTeleport then teleportToRunAsync(player, towerName, slot) else "Missing"
	end
	const checkpoints, towerCheckpoint, objects = SavedRunPlacement.place(towerName, state)
	if #checkpoints == 0 then
		return "TowerChanged"
	end
	const resumed = resumeAsync(
		player,
		data,
		slot,
		run,
		state,
		towerName,
		rushIndex,
		checkpoints,
		towerCheckpoint,
		objects
	)
	return if resumed then "Loaded" else "Busy"
end

const function delete(player: Player, slot: number): Result
	const data = dataOf(player)
	if config == nil or data == nil then
		return "Unavailable"
	end
	const run = savedAt(data, slot)
	if run == nil then
		return "Empty"
	end
	if run.locked then
		return "SlotLocked"
	end
	if not requests.allow(player) then
		return "Cooldown"
	end
	const success = Data.Transaction(player, function()
		data.savedRuns.Remove(slot)
		data.savedRunStates.Remove(slot)
	end)
	if not success then
		return "Unavailable"
	end
	const current = runs[player]
	if current ~= nil and current.slot == slot then
		current.slot = nil
	end
	return "Deleted"
end

const function filterNameAsync(player: Player, name: string): string?
	const ok, result = pcall(function()
		return TextService:FilterStringAsync(name, player.UserId, Enum.TextFilterContext.PublicChat)
			:GetNonChatStringForUserAsync(player.UserId)
	end)
	if not ok then
		LogService:Warn(
			"Could not filter a saved run's name for {player}: {reason}",
			{ player = player.Name, userId = player.UserId, reason = tostring(result) }
		)
		return nil
	end
	return result
end

const function editAsync(player: Player, change: BlinkServer.SavedRunChange): Result
	const before = dataOf(player)
	if config == nil or before == nil then
		return "Unavailable"
	end
	const slot = change.slot
	const original = savedAt(before, slot)
	if original == nil then
		return "Empty"
	end
	if not edits.allow(player) then
		return "Cooldown"
	end
	-- Filtering yields. Keep newer saves of this run, but never edit its replacement.
	const typed = change.name
	local name: string? = nil
	const cleaned = if typed ~= nil then SavedRunSlots.cleanName(typed) else nil
	if cleaned ~= nil then
		const filtered = filterNameAsync(player, cleaned)
		if filtered == nil then
			return "Unavailable"
		end
		name = SavedRunSlots.cleanName(filtered)
	end
	const data = dataOf(player)
	const run = if data ~= nil then savedAt(data, slot) else nil
	if data == nil or run == nil then
		return "Empty"
	end
	if run.runId ~= original.runId then
		return "Busy"
	end
	const updated = table.clone(run)
	if typed ~= nil then
		updated.name = name or defaultName(data, run.tower, slot)
	end
	if change.locked ~= nil then
		updated.locked = change.locked
	end
	data.savedRuns.Child(slot).Set(updated)
	return "Edited"
end

const function finishRun(player: Player): ()
	const run = runs[player]
	runs[player] = nil
	fullRuns[player] = nil
	const data = dataOf(player)
	const slot = if run ~= nil then run.slot else nil
	if config == nil or not config.clearOnWin or data == nil or run == nil or slot == nil then
		return
	end
	const held = savedAt(data, slot)
	if held ~= nil and held.runId == run.id then
		Data.Transaction(player, function()
			data.savedRuns.Remove(slot)
			data.savedRunStates.Remove(slot)
		end)
	end
end

--[=[
	Carries on the run a teleport from another place named. The join data only
	names one of the player's own slots, so a forged one does nothing more.
]=]
const function arriveAsync(player: Player): ()
	const teleportData = player:GetJoinData().TeleportData
	if typeof(teleportData) ~= "table" then
		return
	end
	const values = (teleportData :: unknown) :: { [string]: unknown }
	const slot = ClientInput.wholeInRange(values[RESUME_KEY], 1, SavedRunSlots.MAX_SLOTS)
	if slot == nil then
		return
	end

	const deadline = os.clock() + ARRIVAL_TIMEOUT
	while player.Parent == Players and player.Character == nil and os.clock() < deadline do
		task.wait(0.25)
	end
	task.wait(ARRIVAL_GRACE)
	if player.Parent ~= Players then
		return
	end

	const result = loadAsync(player, slot, false)
	const messages = MessagesConfig.savedRuns
	const data = dataOf(player)
	const run = if data ~= nil then savedAt(data, slot) else nil
	if messages == nil then
		return
	end
	if result == "Loaded" and run ~= nil then
		const text =
			Formatting.fill(messages.loaded, { Name = Formatting.escapeRichText(run.name) })
		BlinkServer.ClientNotification.Fire(player, text)
	elseif result == "Missing" then
		BlinkServer.ClientNotification.Fire(player, messages.missing, nil, "Error")
	elseif result == "TowerChanged" and run ~= nil then
		const text = Formatting.fill(
			messages.towerChanged or messages.missing,
			{ Name = Formatting.escapeRichText(run.name) }
		)
		BlinkServer.ClientNotification.Fire(player, text, nil, "Error")
	end
end

const function slotOf(value: number): number?
	return ClientInput.wholeInRange(value, 1, SavedRunSlots.MAX_SLOTS)
end

function SavedRunsService.start(): ()
	if started or config == nil then
		return
	end
	started = true

	BlinkServer.SavedRunSave.On(function(player, value)
		const slot = slotOf(value)
		return if slot ~= nil then save(player, slot) else "Locked"
	end)
	BlinkServer.SavedRunLoad.On(function(player, value)
		const slot = slotOf(value)
		return if slot ~= nil then loadAsync(player, slot, true) else "Empty"
	end)
	BlinkServer.SavedRunDelete.On(function(player, value)
		const slot = slotOf(value)
		return if slot ~= nil then delete(player, slot) else "Empty"
	end)
	BlinkServer.SavedRunEdit.On(function(player, change)
		if slotOf(change.slot) == nil then
			return "Empty"
		end
		return editAsync(player, change)
	end)

	BlinkServer.SavedRunOverwriteAnswer.On(answerOverwrite)

	Events.runEnded:Connect(function(player, run)
		if run.reason ~= "savedRun" then
			runs[player] = nil
			fullRuns[player] = nil
			declined[player] = nil
		end
	end)
	Events.towerWon:Connect(function(player, win)
		if win.mode == "AllJumps" and (win.rush == nil or win.rush == "") then
			finishRun(player)
		elseif win.mode ~= "AllJumps" then
			runs[player] = nil
		end
	end)
	Events.rushWon:Connect(function(player, win)
		if win.mode == "AllJumps" then
			finishRun(player)
		end
	end)
	Events.playerDataReady:Connect(function(player)
		task.spawn(arriveAsync, player)
	end)

	PlayerLifecycle.onLeave(function(player, session)
		const data = wantsAutoSave(player, session)
		if data ~= nil then
			autoSave(player, data, session, false)
		end
	end)
	-- Deferred, so the leave autosave above still finds the run whichever of
	-- the two Roblox calls first.
	Players.PlayerRemoving:Connect(function(player)
		task.defer(function()
			runs[player] = nil
			lastAutoSave[player] = nil
			fullRuns[player] = nil
			overwrites[player] = nil
			declined[player] = nil
		end)
	end)

	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_TICK)
			autoSaveTick()
		end
	end)
end

return SavedRunsService
