const MessagesConfig = require("@Config/Messages")
const ModifierRules = require("@Shared/Modifiers/ModifierRules")
const TowerTypes = require("@Shared/Towers/TowerTypes")
const TowersConfig = require("@Config/Towers")

type PlayerInfo = TowerTypes.PlayerInfo

const WinRules = {}

function WinRules.boostBlocksWin(session: PlayerInfo, towerBansBoosts: boolean?): boolean
	if not session.boostItemUsed then
		return false
	end
	if towerBansBoosts then
		return true
	end
	const rush = if session.currentTowerRush ~= ""
		then TowersConfig.rushes[session.currentTowerRush]
		else nil
	return rush ~= nil and rush.noBoosts == true
end

function WinRules.winningDisabled(session: PlayerInfo): boolean
	if session.currentTower == "" then
		return false
	end
	const modifiersBlockWin = (session.currentTowerRush ~= "" or MessagesConfig.modifiers ~= nil)
		and not ModifierRules.counts(session.modifiers)
	return session.mode == "Practice"
		or session.debugItemUsed
		or modifiersBlockWin
		or WinRules.boostBlocksWin(session, session.towerBansBoosts)
end

return WinRules
