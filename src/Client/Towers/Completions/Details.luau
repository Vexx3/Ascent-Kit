const AccountTypes = require("@Shared/Accounts/AccountTypes")
const ConfigTypes = require("@Shared/ConfigTypes")
const Difficulty = require("@Shared/Towers/Difficulty")
const Formatting = require("@Shared/Formatting")
const Instances = require("@Shared/Instances")
const MessagesConfig = require("@Config/Messages")
const ProjectConfig = require("@Config/Project")
const Time = require("@Shared/Towers/Time")

type Stats = AccountTypes.TowerStat
type TowerData = ConfigTypes.Tower

const MENU_MARGIN = 12

const Messages = MessagesConfig.completions

const Details = {}

const function bestTime(seconds: number): string
	return if seconds > 0 then Time.formatTimer(seconds) else Messages.none
end

const function labelOf(template: string): string
	return (Formatting.fill(template, { Value = "" }):gsub("[%s:]+$", ""))
end

const function setRow(
	frame: Instance,
	name: string,
	template: string,
	value: string | number
): Frame
	const row = Instances.expectFrame(frame, name, true)
	Instances.expectLabel(row, "Label").Text = labelOf(template)
	Instances.expectLabel(row, "Value").Text = tostring(value)
	return row
end

function Details.fit(frame: GuiObject): () -> ()
	const menu = frame.Parent
	return Instances.fitToContent(
		frame,
		if menu ~= nil and menu:IsA("GuiObject") then menu else nil,
		MENU_MARGIN
	)
end

function Details.show(
	frame: ScrollingFrame,
	acronym: string,
	towerData: TowerData,
	stats: Stats
): ()
	const name = Instances.expectLabel(frame, "NameLabel", true)
	name.Text = towerData.name
	name.TextColor3, name.TextStrokeColor3 = Difficulty.getTowerColors(acronym)
	frame:SetAttribute("isRush", Difficulty.isRush(acronym))

	const difficulty = Instances.expectLabel(frame, "DifficultyLabel", true)
	difficulty.RichText = true
	difficulty.Text = Difficulty.getRichText(towerData.difficulty)

	setRow(frame, "Attempts", Messages.attempts, stats.attempts)
	setRow(frame, "TimeSpent", Messages.timeSpent, Time.formatDuration(stats.totalTimeSpent))
	setRow(frame, "Wins", Messages.wins, stats.wins)
	setRow(frame, "BestWin", Messages.bestWin, bestTime(stats.bestWinTime))
	const allJumps = ProjectConfig.allJumpsEnabled
	setRow(frame, "AllJumpsWins", Messages.allJumpsWins, stats.allJumpsWins).Visible = allJumps
	setRow(frame, "BestAllJumpsWin", Messages.bestAllJumpsWin, bestTime(stats.bestAjWinTime)).Visible =
		allJumps

	frame.CanvasPosition = Vector2.zero
end

function Details.showCooldown(frame: ScrollingFrame, seconds: number): ()
	const row = Instances.findFrame(frame, "TicketCooldown", true)
	if row == nil then
		return
	end
	row.Visible = seconds > 0
	if seconds > 0 then
		setRow(
			frame,
			"TicketCooldown",
			Messages.ticketCooldown or "Ticket Cooldown",
			Time.formatDuration(seconds, true)
		)
	end
end

return Details
