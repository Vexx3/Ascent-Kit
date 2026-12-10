const TweenService = game:GetService("TweenService")

const Difficulty = require("@Shared/Towers/Difficulty")
const Formatting = require("@Shared/Formatting")
const Instances = require("@Shared/Instances")
const MessagesConfig = require("@Config/Messages")
const Theme = require("@Client/UI/Theme")
const Time = require("@Shared/Towers/Time")
const Trove = require("@Packages/trove")

type Strength = { text: number, stroke: number }

const NOTICE_FADE = 0.3

const trove = Trove.new()
local towerAcronymLabel: TextLabel?
local towerDetailsLabel: TextLabel?
local timerLabel: TextLabel?
local restartPrompt: GuiObject?
local restartFill: GuiObject?
local restartText: TextLabel?
local builtText = ""
local noticeLabel: TextLabel?
const strengths: { [TextLabel]: Strength? } = {}
local noticeGeneration = 0
local noticeTween: Tween? = nil
local currentAcronym = ""
local currentTowerName = ""
local started = false

const TowerHud = {}

function TowerHud.setAcronym(acronym: string): ()
	const label = towerAcronymLabel
	if label == nil then
		return
	end

	currentAcronym = acronym
	label.Visible = acronym ~= ""
	label.Text = acronym
	const textColor = Difficulty.getTowerColors(acronym)
	const outlineColor = Difficulty.shadeOf(textColor)
	label.TextColor3 = textColor
	Instances.setOutlineColor(label, outlineColor)

	const tower = Difficulty.getTower(acronym)
	currentTowerName = if tower ~= nil then tower.name else acronym
	if tower ~= nil then
		const difficulty = Difficulty.getName(tower.difficulty)
		if difficulty ~= "" then
			currentTowerName = Formatting.fill(
				MessagesConfig.towers.timerDetails or "{Tower} - {Difficulty} ({Rating})",
				{
					Tower = tower.name,
					Difficulty = difficulty,
					Rating = string.format("%.2f", tower.difficulty),
				}
			)
		end
	end
	const details = towerDetailsLabel
	if details ~= nil then
		details.Text = currentTowerName
		details.TextColor3 = textColor
		Instances.setOutlineColor(details, outlineColor)
		if acronym == "" then
			details.Visible = false
		end
	end
end

function TowerHud.setTimer(seconds: number): ()
	if timerLabel ~= nil then
		timerLabel.Text = Time.formatTimer(seconds)
	end
end

const function fullStrength(label: TextLabel): Strength
	const known = strengths[label]
	if known ~= nil then
		return known
	end
	const read: Strength = {
		text = label:GetStyled("TextTransparency") :: number,
		stroke = label:GetStyled("TextStrokeTransparency") :: number,
	}
	strengths[label] = read
	return read
end

function TowerHud.setRestartProgress(progress: number, awaitingTap: boolean?): ()
	const held = math.clamp(progress, 0, 1)
	if restartPrompt ~= nil then
		restartPrompt.Visible = held > 0
	end
	if restartText ~= nil then
		const words = MessagesConfig.towers
		const wanted = if awaitingTap then words.restartTapAgain else words.restartHolding
		restartText.Text = wanted or builtText
	end
	if restartFill ~= nil then
		restartFill.Size = UDim2.fromScale(held, 1)
	end
end

function TowerHud.flashNotice(text: string, seconds: number): ()
	const label = noticeLabel
	if label == nil then
		return
	end
	const full = fullStrength(label)
	if noticeTween ~= nil then
		noticeTween:Cancel()
		noticeTween = nil
	end
	label.Text = text
	label.TextTransparency = full.text
	label.TextStrokeTransparency = full.stroke
	label.Visible = true

	noticeGeneration += 1
	const generation = noticeGeneration
	task.delay(seconds, function()
		if generation ~= noticeGeneration then
			return
		end
		if Theme.reducedMotion() then
			label.Visible = false
			return
		end
		const tween = TweenService:Create(
			label,
			TweenInfo.new(NOTICE_FADE),
			{ TextTransparency = 1, TextStrokeTransparency = 1 }
		)
		noticeTween = tween
		tween.Completed:Connect(function(state)
			if state == Enum.PlaybackState.Completed and generation == noticeGeneration then
				label.Visible = false
			end
		end)
		tween:Play()
	end)
end

function TowerHud.setup(screenGui: ScreenGui): ()
	if started then
		return
	end
	started = true

	towerAcronymLabel = Instances.findLabel(screenGui, "TowerAcronym", true)
	towerDetailsLabel = Instances.findLabel(screenGui, "TowerDetails", true)
	timerLabel = Instances.findLabel(screenGui, "Timer", true)
	restartPrompt = Instances.findGuiObject(screenGui, "RestartPrompt", true)
	restartFill = Instances.findGuiObject(restartPrompt, "Fill")
	restartText = Instances.findLabel(restartPrompt, "RestartLabel")
	if restartPrompt ~= nil then
		restartPrompt.Visible = false
	end
	builtText = if restartText ~= nil then restartText.Text else ""
	noticeLabel = Instances.findLabel(screenGui, "NoticeLabel", true)
	if noticeLabel ~= nil then
		noticeLabel.Visible = false
	end

	const label = towerAcronymLabel
	const details = towerDetailsLabel
	if details ~= nil then
		details.Visible = false
	end
	if label ~= nil then
		trove:Add(label.MouseEnter:Connect(function()
			if details ~= nil then
				details.Visible = currentAcronym ~= ""
			elseif currentAcronym ~= "" then
				label.Text = currentTowerName
			end
		end))
		trove:Add(label.MouseLeave:Connect(function()
			if details ~= nil then
				details.Visible = false
			else
				label.Text = currentAcronym
			end
		end))
	end
end

function TowerHud.destroy(): ()
	if not started then
		return
	end

	started = false
	trove:Clean()
	towerAcronymLabel = nil
	towerDetailsLabel = nil
	timerLabel = nil
	restartPrompt = nil
	restartFill = nil
	restartText = nil
	noticeLabel = nil
	noticeGeneration += 1
	if noticeTween ~= nil then
		noticeTween:Cancel()
		noticeTween = nil
	end
	table.clear(strengths)
	currentAcronym = ""
	currentTowerName = ""
end

return TowerHud
