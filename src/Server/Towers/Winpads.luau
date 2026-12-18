const LogService = game:GetService("LogService")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const ServerStorage = game:GetService("ServerStorage")

const AnnouncementsService = require("@Server/Announcements/AnnouncementsService")
const AntiCheatLog = require("@Server/Towers/AntiCheatLog")
const Attributes = require("@Server/Towers/Attributes")
const Badges = require("@Server/Towers/Badges")
const BlinkServer = require("@ServerNetwork/BlinkServer")
const EloAwards = require("@Server/Accounts/EloAwards")
const Events = require("@Server/Events")
const Formatting = require("@Shared/Formatting")
const Instances = require("@Shared/Instances")
const LeaderboardsService = require("@Server/Leaderboards/LeaderboardsService")
const MessagesConfig = require("@Config/Messages")
const ModifierRules = require("@Shared/Modifiers/ModifierRules")
const PersonalBests = require("@Server/Towers/PersonalBests")
const PlayerState = require("@Server/Accounts/PlayerState")
const Progress = require("@Server/Accounts/Progress")
const SessionStore = require("@Server/Accounts/SessionStore")
const Tags = require("@Shared/Tags")
const Tickets = require("@Server/Shop/Tickets")
const Touch = require("@Shared/Towers/Touch")
const TowerRegistry = require("@Server/Towers/TowerRegistry")
const TowerRush = require("@Server/Towers/TowerRush")
const TowerTools = require("@Server/Towers/TowerTools")
const TowerTypes = require("@Shared/Towers/TowerTypes")
const WinRules = require("@Server/Towers/WinRules")

type PlayerInfo = TowerTypes.PlayerInfo
type TowerInfo = TowerTypes.TowerInfo
type EndingInfo = TowerTypes.EndingInfo

type Win = {
	time: number,
	boosted: boolean,
	allJumps: boolean,
	modifiers: { string },
	awardsBadges: boolean,
	loadId: number,
}

const WINPAD_PARTICLES =
	Instances.waitForChildAsync(ServerStorage, "WinpadParticles") :: ParticleEmitter

local started = false

const function validateWin(
	session: PlayerInfo,
	tower: TowerInfo,
	ending: EndingInfo
): (boolean, string)
	if ending.parentTower ~= session.currentTower then
		return false, MessagesConfig.antiCheat.wrongTower
	end

	if session.debugItemUsed then
		return true, ""
	end

	const towerTime = SessionStore.currentTowerTime(session)
	if tower.minimumTime > 0 and towerTime < tower.minimumTime then
		return false, MessagesConfig.antiCheat.tooEarly
	end

	const checkpointsReached = session.currentCheckpoint - 1
	if checkpointsReached < tower.checkpointCount then
		return false, MessagesConfig.antiCheat.outOfOrder
	end

	return true, ""
end

const function sendToWinroomAsync(session: PlayerInfo, loadId: number, winroomMarker: string): ()
	if SessionStore.get(session.player) == session and session.loadId == loadId then
		PlayerState.teleportToWinroomAsync(session, winroomMarker)
	end
end

const function finishUncountedRunAsync(
	session: PlayerInfo,
	winroomMarker: string,
	message: string
): ()
	BlinkServer.ClientNotification.Fire(session.player, message)
	sendToWinroomAsync(session, session.loadId, winroomMarker)
end

const function awardWinBadges(player: Player, tower: TowerInfo, ending: EndingInfo, win: Win): ()
	if win.allJumps or not win.awardsBadges then
		return
	end
	if tower.badgeId ~= 0 and not ending.preventTowerBadge then
		Badges.award(player, tower.badgeId)
	end
	if ending.badgeId ~= 0 then
		Badges.award(player, ending.badgeId)
	end
end

const function recordTowerWinAsync(
	player: Player,
	tower: TowerInfo,
	towerName: string,
	win: Win
): (boolean, boolean)
	const skipsBestTime = win.boosted or #win.modifiers > 0
	const previousBest, best =
		Progress.recordTowerWinAsync(player, towerName, win.time, skipsBestTime, win.allJumps)
	const personalBest = PersonalBests.report(player, towerName, win.allJumps, previousBest, best)
	if personalBest then
		LeaderboardsService.recordBest(player, "Tower", towerName, win.allJumps, best)
	end

	if win.allJumps then
		if win.awardsBadges then
			Badges.award(player, tower.ajBadgeId)
		end
		const points = tower.allJumpsPoints or tower.towerPoints
		return Progress.incrementAllJumpsAsync(player, towerName, points), personalBest
	end

	const firstWin = Progress.incrementTowersAsync(player, towerName, tower.towerPoints)
	TowerTools.giveTowerTools(player, towerName)
	if not win.boosted then
		Tickets.awardTickets(player, tower, ModifierRules.ticketMultiplier(win.modifiers))
	end
	return firstWin, personalBest
end

const function handleNormalCompletionAsync(
	session: PlayerInfo,
	tower: TowerInfo,
	ending: EndingInfo,
	endingId: string,
	towerName: string
): ()
	const endingDifficultyName = if endingId == towerName
		then tower.difficulty
		else ending.difficulty
	const endingName = if endingId == towerName then tower.name else ending.name
	const endingWinroom = ending.winroomMarker

	if session.debugItemUsed then
		finishUncountedRunAsync(session, endingWinroom, MessagesConfig.towers.debugRun)
		return
	end
	const modifiers = session.modifiers
	const modifierWords = MessagesConfig.modifiers
	if not ModifierRules.counts(modifiers) and modifierWords ~= nil then
		const list = table.concat(ModifierRules.names(modifiers), ", ")
		finishUncountedRunAsync(
			session,
			endingWinroom,
			Formatting.fill(modifierWords.runDoesntCount, { List = list })
		)
		return
	end
	const win: Win = {
		time = session.towerTimer,
		boosted = session.boostItemUsed,
		allJumps = session.mode == "AllJumps",
		modifiers = table.clone(modifiers),
		awardsBadges = ModifierRules.awardsBadges(modifiers),
		loadId = session.loadId,
	}
	AnnouncementsService.winAnnouncement(session, endingName, endingDifficultyName, win.time)
	awardWinBadges(session.player, tower, ending, win)

	local firstWin, personalBest = false, false
	if endingId == towerName then
		firstWin, personalBest = recordTowerWinAsync(session.player, tower, towerName, win)
	end

	Events.towerWon:Fire(session.player, {
		tower = towerName,
		ending = endingId,
		time = win.time,
		mode = if win.allJumps then "AllJumps" else "Normal",
		boosted = win.boosted,
		firstWin = firstWin,
		personalBest = personalBest,
		modifiers = win.modifiers,
	})
	sendToWinroomAsync(session, win.loadId, endingWinroom)
end

const function rejectWin(
	player: Player,
	session: PlayerInfo,
	tower: TowerInfo,
	towerName: string,
	reason: string
): ()
	LogService:Warn(
		"{player} was kicked from {tower}: {reason}. If they did nothing wrong, "
			.. "the tower's checkpoints may be too thin to catch between samples; see "
			.. "checkpointInterval in Config > Project.",
		{
			player = player.Name,
			userId = player.UserId,
			tower = towerName,
			reason = tostring(reason),
		}
	)
	-- Only on the first offence: several limbs touch the winpad before the
	-- kicked player leaves. The session table still reads after the kick.
	const firstOffence = AnnouncementsService.antiCheatKick(player, reason)
	if firstOffence and AntiCheatLog.enabled() then
		task.spawn(AntiCheatLog.reportAsync, session, tower, reason)
	end
end

const function onPlayerTouchedWinpadAsync(
	player: Player,
	towerName: string,
	endingId: string,
	tower: TowerInfo,
	ending: EndingInfo
): ()
	const session = SessionStore.get(player)
	if session == nil then
		return
	end

	if WinRules.boostBlocksWin(session, tower.noBoosts) then
		return
	end
	if
		session.currentTower == ""
		or session.mode == "Practice"
		or session.touchEventBusy
		or session.isLoadingTower
	then
		return
	end

	SessionStore.setTouchBusy(player, true)

	const valid, reason = validateWin(session, tower, ending)
	if not valid then
		rejectWin(player, session, tower, towerName, reason)
		SessionStore.setTouchBusy(player, false)
		return
	end

	local failure = ""
	const success = xpcall(function()
		if endingId == towerName then
			EloAwards.recordCompletion(session, towerName)
		end
		if session.currentTowerRush == "" then
			handleNormalCompletionAsync(session, tower, ending, endingId, towerName)
		else
			TowerRush.advanceTowerRushAsync(session)
		end

		task.wait(0.1)
	end, function(problem: unknown)
		failure = debug.traceback(tostring(problem), 2)
	end)
	if SessionStore.get(player) == session then
		SessionStore.setTouchBusy(player, false)
	end
	if not success then
		LogService:Warn("Completion handler failed for {player} on {tower}: {reason}", {
			player = player.Name,
			userId = player.UserId,
			tower = towerName,
			reason = failure,
		})
	end
end

const function setupWinpad(towerName: string, winpad: BasePart, tower: TowerInfo): ()
	winpad:AddTag(Tags.winpad)

	local endingId = Attributes.getString(winpad, "EndingID") or ""
	if endingId == "" then
		winpad:SetAttribute("EndingID", towerName)
		endingId = towerName
	end

	const ending = {
		name = Attributes.getString(winpad, "EndingName") or tower.name,
		difficulty = Attributes.getString(winpad, "Difficulty") or tower.difficulty,
		badgeId = Attributes.getInt(winpad, "BadgeID") or 0,
		preventTowerBadge = Attributes.getBoolean(winpad, "PreventTowerBadge") or false,
		parentTower = towerName,
		winroomMarker = Attributes.getString(winpad, "WinroomMarker")
			or Attributes.getString(winpad, "Winroom")
			or "",
	}

	tower.endings[endingId] = ending

	Touch.registerPlayerTouch(winpad, function(player)
		onPlayerTouchedWinpadAsync(player, towerName, endingId, tower, ending)
	end)
end

const Winpads = {}

function Winpads.start(): ()
	if started then
		return
	end
	started = true
	WINPAD_PARTICLES:Clone().Parent = ReplicatedStorage

	TowerRegistry.forEach(function(acronym, tower)
		for _, winpad in tower.folder:QueryDescendants("BasePart#WinPad") do
			setupWinpad(acronym, winpad :: BasePart, tower)
		end
	end)
end

return Winpads
