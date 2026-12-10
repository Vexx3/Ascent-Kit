const AnnouncementsService = require("@Server/Announcements/AnnouncementsService")
const Badges = require("@Server/Towers/Badges")
const BlinkServer = require("@ServerNetwork/BlinkServer")
const ConfigTypes = require("@Shared/ConfigTypes")
const Difficulty = require("@Shared/Towers/Difficulty")
const Events = require("@Server/Events")
const Formatting = require("@Shared/Formatting")
const LeaderboardsService = require("@Server/Leaderboards/LeaderboardsService")
const MessagesConfig = require("@Config/Messages")
const ModifierRules = require("@Shared/Modifiers/ModifierRules")
const PersonalBests = require("@Server/Towers/PersonalBests")
const PlayerState = require("@Server/Accounts/PlayerState")
const Progress = require("@Server/Accounts/Progress")
const SessionStore = require("@Server/Accounts/SessionStore")
const TowerRegistry = require("@Server/Towers/TowerRegistry")
const TowerTools = require("@Server/Towers/TowerTools")
const TowerTypes = require("@Shared/Towers/TowerTypes")
const TowersConfig = require("@Config/Towers")

type TowerRush = ConfigTypes.TowerRush
type PlayerInfo = TowerTypes.PlayerInfo
type TowerInfo = TowerTypes.TowerInfo

const TowerRushes = TowersConfig.rushes

const function awardTowerCompletionAsync(
	session: PlayerInfo,
	tower: TowerInfo,
	splitTime: number
): ()
	const player = session.player
	const acronym = tower.folder.Name
	const isAllJumps = session.mode == "AllJumps"
	const modifiers = session.modifiers
	const awardsBadges = ModifierRules.awardsBadges(modifiers)

	const previousBest, best = Progress.recordTowerWinAsync(
		player,
		acronym,
		splitTime,
		session.boostItemUsed or #modifiers > 0,
		isAllJumps
	)
	const personalBest = PersonalBests.report(player, acronym, isAllJumps, previousBest, best)
	if personalBest then
		LeaderboardsService.recordBest(player, "Tower", acronym, isAllJumps, best)
	end

	local firstWin: boolean
	if isAllJumps then
		if awardsBadges then
			Badges.award(player, tower.ajBadgeId)
		end
		firstWin = Progress.incrementAllJumpsAsync(
			player,
			acronym,
			tower.allJumpsPoints or tower.towerPoints
		)
	else
		if tower.badgeId ~= 0 and awardsBadges then
			Badges.award(player, tower.badgeId)
		end
		firstWin = Progress.incrementTowersAsync(player, acronym, tower.towerPoints)
		TowerTools.giveTowerTools(player, acronym)
	end

	Events.towerWon:Fire(player, {
		tower = acronym,
		ending = acronym,
		time = splitTime,
		mode = if isAllJumps then "AllJumps" else "Normal",
		boosted = session.boostItemUsed,
		firstWin = firstWin,
		personalBest = personalBest,
		rush = session.currentTowerRush,
		modifiers = table.clone(modifiers),
	})
end

const function awardRushCompletionAsync(
	session: PlayerInfo,
	towerRushName: string,
	rushTime: number
): boolean
	const player = session.player
	const rushInfo = Difficulty.getTower(towerRushName)
	const rushConfig = TowerRushes[towerRushName]

	if rushInfo == nil or rushConfig == nil then
		warn(
			`{towerRushName} was finished and awards nothing: Config > Towers needs both `
				.. `rushes.{towerRushName} and an entry for it in towers.`
		)
		return false
	end

	const title = rushInfo.name
	const difficulty = Difficulty.getName(rushInfo.difficulty)
	const isAllJumps = session.mode == "AllJumps"

	AnnouncementsService.winAnnouncement(session, title, difficulty, rushTime, #rushConfig.towers)
	const modifiers = session.modifiers
	const previousBest, best = Progress.recordRushWinAsync(
		player,
		towerRushName,
		rushTime,
		session.boostItemUsed or #modifiers > 0,
		isAllJumps
	)
	const personalBest = PersonalBests.report(player, towerRushName, isAllJumps, previousBest, best)
	if personalBest then
		LeaderboardsService.recordBest(player, "Rush", towerRushName, isAllJumps, best)
	end

	if ModifierRules.awardsBadges(modifiers) then
		Badges.award(player, rushInfo.badgeId)
	end
	Events.rushWon:Fire(player, {
		rush = towerRushName,
		time = rushTime,
		mode = if isAllJumps then "AllJumps" else "Normal",
		boosted = session.boostItemUsed,
		personalBest = personalBest,
		modifiers = table.clone(modifiers),
	})
	return true
end

const function isCurrentRun(session: PlayerInfo, loadId: number): boolean
	return SessionStore.get(session.player) == session and session.loadId == loadId
end

const function missingTowers(rushConfig: TowerRush): { string }
	const missing: { string } = {}
	for _, acronym in rushConfig.towers do
		if TowerRegistry.get(acronym) == nil then
			table.insert(missing, acronym)
		end
	end
	return missing
end

const TowerRush = {}

function TowerRush.loadTowerRushAsync(
	session: PlayerInfo,
	towerRushName: string,
	reuseCharacter: boolean?,
	keepClientObjects: boolean?
): boolean
	const player = session.player
	const rushConfig: TowerRush? = TowerRushes[towerRushName]

	if rushConfig == nil then
		warn(
			`There is no tower rush "{towerRushName}" in Config > Towers > rushes. Check the TowerRush `
				.. "value in the portal that started it."
		)
		return false
	end

	if session.isLoadingTower then
		return false
	end

	-- Checked before anything is written: otherwise the session is set to the
	-- rush, the counter appears, the first tower quietly does not load, and
	-- every unreachable tower is still counted on the way past.
	const missing = missingTowers(rushConfig)
	if #missing > 0 then
		warn(
			`Tower rush "{towerRushName}" cannot run in this place, which has no `
				.. `{table.concat(missing, ", ")}. Every tower in a rush has to be in the same Area.`
		)
		BlinkServer.ClientNotification.Fire(
			player,
			MessagesConfig.towers.rushUnavailable,
			nil,
			"Error"
		)
		return false
	end

	if session.mode == "Practice" then
		SessionStore.setMode(player, "Normal")
	end
	SessionStore.update(player, {
		currentTowerRush = towerRushName,
		currentTowerRushIndex = 1,
		currentTowerRushSplitTime = 0,
		boostItemUsed = false,
		boostItemNames = {},
	})

	Progress.incrementRushAttemptAsync(player, towerRushName)

	-- Counting the attempt can yield, and the load does: after either the
	-- player may have gone, and a message fired to them then is never freed.
	if SessionStore.get(player) ~= session then
		return false
	end
	PlayerState.updatePlayerInfoStats(session)
	const loaded = TowerRegistry.loadForPlayerAsync(player, rushConfig.towers[1], {
		reuseCharacter = reuseCharacter,
		keepClientObjects = keepClientObjects,
	})

	if SessionStore.get(player) == session then
		BlinkServer.UpdateTowerRush.Fire(player, 1, #rushConfig.towers)
	end
	return loaded
end

function TowerRush.advanceTowerRushAsync(session: PlayerInfo): ()
	const player = session.player
	const completedRun = table.clone(session)
	completedRun.boostItemNames = table.clone(session.boostItemNames)
	const rushName = completedRun.currentTowerRush
	const rushConfig: TowerRush? = TowerRushes[rushName]
	if rushConfig == nil then
		return
	end

	const currentTowerName = rushConfig.towers[completedRun.currentTowerRushIndex]
	const tower = TowerRegistry.get(currentTowerName)
	const rushTime = completedRun.towerTimer
	const splitTime = SessionStore.currentTowerTime(completedRun)
	const counts = not completedRun.debugItemUsed and ModifierRules.counts(completedRun.modifiers)

	if tower ~= nil then
		if counts then
			awardTowerCompletionAsync(completedRun, tower, splitTime)
		end
	else
		warn(`Tower rush "{rushName}" reached {currentTowerName}, which this place no longer has.`)
	end

	const towerCount = #rushConfig.towers
	if completedRun.currentTowerRushIndex == towerCount then
		const awarded = if counts
			then awardRushCompletionAsync(completedRun, rushName, rushTime)
			else true
		const modifierWords = MessagesConfig.modifiers
		if completedRun.debugItemUsed then
			BlinkServer.ClientNotification.Fire(player, MessagesConfig.towers.debugRun)
		elseif not counts and modifierWords ~= nil then
			const list = table.concat(ModifierRules.names(completedRun.modifiers), ", ")
			BlinkServer.ClientNotification.Fire(
				player,
				Formatting.fill(modifierWords.runDoesntCount, { List = list })
			)
		end
		if awarded and isCurrentRun(session, completedRun.loadId) then
			PlayerState.teleportToWinroomAsync(session, rushConfig.winroomMarker or "WinroomSpawn")
		end
		return
	end

	if not isCurrentRun(session, completedRun.loadId) then
		return
	end

	const nextIndex = completedRun.currentTowerRushIndex + 1
	SessionStore.update(player, {
		currentTowerRushIndex = nextIndex,
		currentTowerRushSplitTime = rushTime,
	})

	PlayerState.updatePlayerInfoStats(session)
	TowerRegistry.loadForPlayerAsync(player, rushConfig.towers[nextIndex], { resetTimer = false })

	if SessionStore.get(player) == session then
		BlinkServer.UpdateTowerRush.Fire(player, nextIndex, towerCount)
	end
end

return TowerRush
