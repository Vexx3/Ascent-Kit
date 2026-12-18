const Workspace = game:GetService("Workspace")

const BlinkServer = require("@ServerNetwork/BlinkServer")
const Formatting = require("@Shared/Formatting")
const Instances = require("@Shared/Instances")
const ModifierRules = require("@Shared/Modifiers/ModifierRules")
const PlayerAttributes = require("@Shared/PlayerAttributes")
const PlayerCharacter = require("@Shared/Accounts/PlayerCharacter")
const PlayerTeams = require("@Server/Accounts/PlayerTeams")
const SessionStore = require("@Server/Accounts/SessionStore")
const TowerTypes = require("@Shared/Towers/TowerTypes")
const WinRules = require("@Server/Towers/WinRules")

type PlayerInfo = TowerTypes.PlayerInfo

const MARKERS = Instances.waitForChildAsync(Workspace, "Markers")

const PlayerState = {}

function PlayerState.syncTimer(session: PlayerInfo): ()
	const running = session.currentTower ~= "" and not session.awaitingReady
	PlayerAttributes.publishTimer(
		session.player,
		session.towerTimer,
		if running then Workspace:GetServerTimeNow() else nil
	)
end

function PlayerState.updatePlayerInfoStats(session: PlayerInfo): ()
	PlayerState.syncTimer(session)
	PlayerAttributes.publishRun(session.player, {
		currentTower = session.currentTower,
		mode = session.mode,
		currentTowerRush = session.currentTowerRush,
		currentTowerRushIndex = session.currentTowerRushIndex,
		boostItemNames = Formatting.formatBoosts(session.boostItemNames),
		modifiers = ModifierRules.encode(session.modifiers),
		winningDisabled = WinRules.winningDisabled(session),
	})
end

function PlayerState.refresh(player: Player): ()
	const session = SessionStore.get(player)
	if session ~= nil then
		PlayerState.updatePlayerInfoStats(session)
	end
end

function PlayerState.teleportToWinroomAsync(session: PlayerInfo, winroomMarker: string?): ()
	const player = session.player
	SessionStore.setTouchBusy(player, true)

	player.Team = PlayerTeams.winners
	BlinkServer.TowerWon.Fire(player)
	BlinkServer.UnloadTower.Fire(player)

	SessionStore.resetRun(player)
	PlayerState.refresh(player)

	const marker = if winroomMarker ~= nil and winroomMarker ~= ""
		then winroomMarker
		else "WinroomSpawn"
	const winroomPart = MARKERS:FindFirstChild(marker, true)
	if winroomPart ~= nil and winroomPart:IsA("BasePart") then
		PlayerCharacter.respawnAndTeleportAsync(player, winroomPart)
	end

	SessionStore.setTouchBusy(player, false)
end

return PlayerState
