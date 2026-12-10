const TowerTypes = require("@Shared/Towers/TowerTypes")

type PlayerInfo = TowerTypes.PlayerInfo
type PlayerMode = TowerTypes.PlayerMode
type SessionState = { [Player]: PlayerInfo }

type SessionPatch = {
	gameTimer: number?,
	lastRestart: number?,
	currentTower: string?,
	currentCheckpoint: number?,
	towerTimer: number?,
	mode: PlayerMode?,
	currentTowerRush: string?,
	currentTowerRushIndex: number?,
	currentTowerRushSplitTime: number?,
	touchEventBusy: boolean?,
	isLoadingTower: boolean?,
	debugItemUsed: boolean?,
	boostItemUsed: boolean?,
	boostItemNames: { [string]: string }?,
	modifiers: { string }?,
}

const sessions: SessionState = {}

const SessionStore = {}

const function nextLoadId(session: PlayerInfo): number
	session.loadId += 1
	return session.loadId
end

function SessionStore.get(player: Player): PlayerInfo?
	return sessions[player]
end

function SessionStore.forEach(callback: (Player, PlayerInfo) -> ()): ()
	for player, session in sessions do
		callback(player, session)
	end
end

function SessionStore.add(player: Player, info: PlayerInfo): ()
	sessions[player] = info
end

function SessionStore.remove(player: Player): ()
	sessions[player] = nil
end

function SessionStore.update(player: Player, patch: SessionPatch): boolean
	const session = sessions[player]
	if session == nil then
		return false
	end

	if patch.gameTimer ~= nil then
		session.gameTimer = patch.gameTimer
	end
	if patch.lastRestart ~= nil then
		session.lastRestart = patch.lastRestart
	end
	if patch.currentTower ~= nil then
		session.currentTower = patch.currentTower
	end
	if patch.currentCheckpoint ~= nil then
		session.currentCheckpoint = patch.currentCheckpoint
	end
	if patch.towerTimer ~= nil then
		session.towerTimer = patch.towerTimer
	end
	if patch.mode ~= nil then
		session.mode = patch.mode
	end
	if patch.currentTowerRush ~= nil then
		session.currentTowerRush = patch.currentTowerRush
	end
	if patch.currentTowerRushIndex ~= nil then
		session.currentTowerRushIndex = patch.currentTowerRushIndex
	end
	if patch.currentTowerRushSplitTime ~= nil then
		session.currentTowerRushSplitTime = patch.currentTowerRushSplitTime
	end
	if patch.touchEventBusy ~= nil then
		session.touchEventBusy = patch.touchEventBusy
	end
	if patch.isLoadingTower ~= nil then
		session.isLoadingTower = patch.isLoadingTower
	end
	if patch.debugItemUsed ~= nil then
		session.debugItemUsed = patch.debugItemUsed
	end
	if patch.boostItemUsed ~= nil then
		session.boostItemUsed = patch.boostItemUsed
	end
	if patch.boostItemNames ~= nil then
		session.boostItemNames = patch.boostItemNames
	end
	if patch.modifiers ~= nil then
		session.modifiers = patch.modifiers
	end

	return true
end

function SessionStore.setTower(
	player: Player,
	towerName: string,
	resetTimer: boolean,
	keepCheckpoint: boolean?,
	towerBansBoosts: boolean?
): number?
	const session = sessions[player]
	if session == nil then
		return nil
	end

	if keepCheckpoint ~= true or session.currentTower ~= towerName then
		session.currentCheckpoint = 1
	end
	session.currentTower = towerName
	session.towerBansBoosts = towerBansBoosts
	session.isLoadingTower = true
	session.awaitingReady = true
	session.towerCharacter = nil
	const loadId = nextLoadId(session)

	if resetTimer then
		session.towerTimer = 0
		session.boostItemUsed = false
		session.boostItemNames = {}
		session.debugItemUsed = false
	end

	return loadId
end

function SessionStore.resetRun(player: Player): ()
	const session = sessions[player]
	if session == nil then
		return
	end

	session.towerTimer = 0
	session.currentTower = ""
	session.towerBansBoosts = nil
	session.currentCheckpoint = 0
	session.currentTowerRush = ""
	session.currentTowerRushIndex = 0
	session.currentTowerRushSplitTime = 0
	session.boostItemNames = {}
	session.boostItemUsed = false
	session.debugItemUsed = false
	session.isLoadingTower = false
	session.awaitingReady = false
	session.towerCharacter = nil
	session.modifiers = {}
	nextLoadId(session)
end

function SessionStore.setMode(player: Player, mode: PlayerMode): ()
	const session = sessions[player]
	if session ~= nil then
		session.mode = mode
		session.modifiers = {}
	end
end

function SessionStore.advanceCheckpoint(player: Player): ()
	const session = sessions[player]
	if session ~= nil then
		session.currentCheckpoint += 1
	end
end

function SessionStore.setTouchBusy(player: Player, busy: boolean): ()
	const session = sessions[player]
	if session ~= nil then
		session.touchEventBusy = busy
	end
end

function SessionStore.finishLoading(player: Player, loadId: number, character: Model?): boolean
	const session = sessions[player]
	if session == nil or session.loadId ~= loadId then
		return false
	end

	session.isLoadingTower = false
	session.towerCharacter = character
	return true
end

function SessionStore.markReady(player: Player, loadId: number): boolean
	const session = sessions[player]
	if session == nil or session.loadId ~= loadId or not session.awaitingReady then
		return false
	end
	session.awaitingReady = false
	return true
end

function SessionStore.currentTowerTime(session: PlayerInfo): number
	return if session.currentTowerRush ~= ""
		then session.towerTimer - session.currentTowerRushSplitTime
		else session.towerTimer
end

function SessionStore.incrementTimers(deltaTime: number): ()
	for _, session in sessions do
		session.gameTimer += deltaTime
		if session.currentTower ~= "" and not session.awaitingReady then
			session.towerTimer += deltaTime
		end
	end
end

return SessionStore
