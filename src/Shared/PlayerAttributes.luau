const TowerTypes = require("@Shared/Towers/TowerTypes")

type PlayerMode = TowerTypes.PlayerMode

export type Name =
	"CurrentTower"
	| "TowerTimer"
	| "TowerTimerStartedAt"
	| "RunMode"
	| "CurrentTowerRush"
	| "CurrentTowerRushIndex"
	| "BoostItemNames"
	| "Modifiers"
	| "WinningDisabled"
	| "ReportedFPS"
	| "SpectateSampleAt"
	| "SpectateSong"
	| "SpectateSongPosition"
	| "SpectatorCount"

type Run = {
	currentTower: string,
	mode: PlayerMode,
	currentTowerRush: string,
	currentTowerRushIndex: number,
	boostItemNames: string,
	modifiers: string,
	winningDisabled: boolean,
}

const PlayerAttributes = {}

function PlayerAttributes.ownsGamePass(passId: number): string
	return `OwnsGamePass_{passId}`
end

function PlayerAttributes.publishRun(player: Player, run: Run): ()
	player:SetAttribute("CurrentTower", run.currentTower)
	player:SetAttribute("RunMode", run.mode)
	player:SetAttribute("CurrentTowerRush", run.currentTowerRush)
	player:SetAttribute("CurrentTowerRushIndex", run.currentTowerRushIndex)
	player:SetAttribute("BoostItemNames", run.boostItemNames)
	player:SetAttribute("Modifiers", run.modifiers)
	player:SetAttribute("WinningDisabled", if run.winningDisabled then true else nil)
end

-- A nil start time holds the display during a load. Official run times stay in SessionStore.
function PlayerAttributes.publishTimer(player: Player, elapsed: number, now: number?): ()
	if now ~= nil then
		const start = now - elapsed
		const current = player:GetAttribute("TowerTimerStartedAt")
		if type(current) == "number" and math.abs(start - current) < 0.1 then
			return
		end
		player:SetAttribute("TowerTimerStartedAt", start)
	else
		player:SetAttribute("TowerTimerStartedAt", nil)
	end
	player:SetAttribute("TowerTimer", elapsed)
end

function PlayerAttributes.publishSpectate(
	player: Player,
	reportedFps: number,
	song: Sound?,
	songPosition: number,
	sampledAt: number
): ()
	player:SetAttribute("ReportedFPS", reportedFps)
	player:SetAttribute("SpectateSong", song)
	player:SetAttribute("SpectateSongPosition", songPosition)
	player:SetAttribute("SpectateSampleAt", sampledAt)
end

function PlayerAttributes.clearSpectate(player: Player): ()
	player:SetAttribute("ReportedFPS", nil)
	player:SetAttribute("SpectateSong", nil)
	player:SetAttribute("SpectateSongPosition", nil)
	player:SetAttribute("SpectateSampleAt", nil)
end

function PlayerAttributes.publishSpectatorCount(player: Player, count: number): ()
	player:SetAttribute("SpectatorCount", if count > 0 then count else nil)
end

function PlayerAttributes.changed(player: Player, name: Name): RBXScriptSignal
	return player:GetAttributeChangedSignal(name)
end

function PlayerAttributes.currentTower(player: Player): string?
	const value = player:GetAttribute("CurrentTower")
	return if type(value) == "string" and value ~= "" then value else nil
end

function PlayerAttributes.towerTimer(player: Player, now: number): number
	const start = player:GetAttribute("TowerTimerStartedAt")
	if type(start) == "number" then
		return math.max(0, now - start)
	end
	const value = player:GetAttribute("TowerTimer")
	return if type(value) == "number" then value else 0
end

function PlayerAttributes.runMode(player: Player): PlayerMode
	const value = player:GetAttribute("RunMode")
	if value == "AllJumps" or value == "Practice" then
		return value
	end
	return "Normal"
end

function PlayerAttributes.currentTowerRush(player: Player): string?
	const value = player:GetAttribute("CurrentTowerRush")
	return if type(value) == "string" and value ~= "" then value else nil
end

function PlayerAttributes.currentTowerRushIndex(player: Player): number
	const value = player:GetAttribute("CurrentTowerRushIndex")
	return if type(value) == "number" then value else 0
end

function PlayerAttributes.boostItemNames(player: Player): string?
	const value = player:GetAttribute("BoostItemNames")
	return if type(value) == "string" and value ~= "" then value else nil
end

function PlayerAttributes.modifiers(player: Player): string?
	const value = player:GetAttribute("Modifiers")
	return if type(value) == "string" and value ~= "" then value else nil
end

function PlayerAttributes.winningDisabled(player: Player): boolean
	return player:GetAttribute("WinningDisabled") == true
end

function PlayerAttributes.reportedFps(player: Player): number?
	const value = player:GetAttribute("ReportedFPS")
	return if type(value) == "number" then value else nil
end

function PlayerAttributes.spectateSampleAt(player: Player): number?
	const value = player:GetAttribute("SpectateSampleAt")
	return if type(value) == "number" then value else nil
end

function PlayerAttributes.spectatorCount(player: Player): number
	const value = player:GetAttribute("SpectatorCount")
	return if type(value) == "number" then value else 0
end

return PlayerAttributes
