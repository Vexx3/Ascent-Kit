const ChatConfig = require("@Config/Chat")
const Difficulty = require("@Shared/Towers/Difficulty")
const SessionStore = require("@Server/Accounts/SessionStore")
const Time = require("@Shared/Towers/Time")
const TowerTypes = require("@Shared/Towers/TowerTypes")
const Webhook = require("@Server/Announcements/Webhook")

type PlayerInfo = TowerTypes.PlayerInfo
type TowerInfo = TowerTypes.TowerInfo

const WEBHOOK_SECRET = "ANTICHEAT_WEBHOOK"

const EMBED_COLOR = 0xE53935

const AntiCheatLog = {}

const function field(name: string, value: string, inline: boolean): { [string]: unknown }
	return { name = name, value = value, inline = inline }
end

const function checkpointSummary(session: PlayerInfo, tower: TowerInfo): string
	const total = tower.checkpointCount
	if total <= 0 then
		return "This tower has no checkpoints"
	end
	const reached = math.clamp(session.currentCheckpoint - 1, 0, total)
	return `{reached} of {total} reached, {total - reached} missed (next was #{session.currentCheckpoint})`
end

function AntiCheatLog.reportAsync(session: PlayerInfo, tower: TowerInfo, reason: string): ()
	const player = session.player
	const towerTime = SessionStore.currentTowerTime(session)
	const difficulty = Difficulty.getInfo(tower.difficulty)
	const boosts = {}
	for _, boostName in session.boostItemNames do
		table.insert(boosts, boostName)
	end
	table.sort(boosts)

	const fields = {
		field("Reason", reason, false),
		field("Player", `{player.DisplayName} (@{player.Name})`, true),
		field("User ID", tostring(player.UserId), true),
		field("Tower", `{tower.name} [{session.currentTower}]`, true),
		field("Difficulty", `{difficulty.emoji or ""} {tower.difficulty}`, true),
		field("Tower time", Time.formatTimer(towerTime), true),
		field(
			"Minimum time",
			if tower.minimumTime > 0 then Time.formatTimer(tower.minimumTime) else "none set",
			true
		),
		field("Server time", Time.formatTimer(session.gameTimer), true),
		field("Mode", session.mode, true),
		field("Checkpoints", checkpointSummary(session, tower), false),
		field("Boosts used", if #boosts > 0 then table.concat(boosts, ", ") else "none", true),
		field("Debug item used", if session.debugItemUsed then "yes" else "no", true),
	}
	if session.currentTowerRush ~= "" then
		table.insert(
			fields,
			field(
				"Rush",
				`{session.currentTowerRush} (tower #{session.currentTowerRushIndex})`,
				true
			)
		)
	end

	Webhook.postAsync(WEBHOOK_SECRET, {
		embeds = {
			{
				title = "Failed win check",
				color = EMBED_COLOR,
				fields = fields,
				footer = {
					text = `Place {game.PlaceId} v{game.PlaceVersion} · Job {game.JobId}`,
				},
			},
		},
	})
end

function AntiCheatLog.enabled(): boolean
	return ChatConfig.webhooks.antiCheat == true
end

return AntiCheatLog
