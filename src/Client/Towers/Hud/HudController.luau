const Players = game:GetService("Players")

const AccountTypes = require("@Shared/Accounts/AccountTypes")
const BlinkClient = require("@SharedNetwork/BlinkClient")
const ConfigTypes = require("@Shared/ConfigTypes")
const Difficulty = require("@Shared/Towers/Difficulty")
const Formatting = require("@Shared/Formatting")
const Instances = require("@Shared/Instances")
const LoadingScreen = require("@Client/Towers/Hud/LoadingScreen")
const MessagesConfig = require("@Config/Messages")
const ModifierRules = require("@Shared/Modifiers/ModifierRules")
const PlayerAttributes = require("@Shared/PlayerAttributes")
const Screens = require("@Client/UI/Screens")
const Time = require("@Shared/Towers/Time")
const TopbarPlus = require("@Packages/topbarplus")
const TowerHud = require("@Client/Towers/Hud/TowerHud")
const TowersConfig = require("@Config/Towers")
const Trove = require("@Packages/trove")
const VisualsConfig = require("@Config/Visuals")

type TowerRush = ConfigTypes.TowerRush
type TowerStat = AccountTypes.TowerStat

const TowerRushes = TowersConfig.rushes

const RUSH_COLOR_CURRENT = VisualsConfig.towerRush.current
const RUSH_COLOR_DONE = VisualsConfig.towerRush.done
const RUSH_COLOR_PENDING = VisualsConfig.towerRush.upcoming
const NO_RUSH_COLOR = Color3.new(1, 1, 1)
const NO_RUSH_STROKE = Color3.new(0.35, 0.35, 0.35)

const localPlayer = Players.LocalPlayer
const trove = Trove.new()
local started = false

local towerRushProgressLabel: TextButton?
local towerRushNameLabel: TextLabel?
local rushPanel: GuiObject?
local boostsUsedLabel: GuiObject?
local practiceModeLabel: TextLabel?
local allJumpsModeLabel: TextLabel?
local modifiersLabel: TextLabel?
local rushProgressListFrame: ScrollingFrame?
local rushProgressItemTemplate: TextLabel?
local boostListFrame: ScrollingFrame?
local boostListItemTemplate: TextLabel?
local bestTimeLabel: TextLabel?

local currentBoostList: { string } = {}
local currentRushList: { string } = {}
local currentRushIndex = 0
local currentRushName = ""
local currentRushDifficultyColor = NO_RUSH_COLOR
local currentRushStrokeColor = NO_RUSH_STROKE
local rushPanelOpen = false
local towerStats: { [string]: TowerStat } = {}
local rushStats: { [string]: TowerStat } = {}
local timerHidden = false
local timerHovered = false

const HudController = {}

const function setBoostListVisible(isVisible: boolean): ()
	if boostListFrame ~= nil then
		boostListFrame.Visible = isVisible
	end
end

--[=[
	Sizes the rush list to its towers, up to its UISizeConstraint, past which it
	scrolls. An AutomaticSize on a ScrollingFrame does not reach the panel round it.
]=]
const function fitRushList(): ()
	const list = rushProgressListFrame
	const layout = if list ~= nil then list:FindFirstChildOfClass("UIListLayout") else nil
	if list == nil or layout == nil then
		return
	end
	const padding = list:FindFirstChildOfClass("UIPadding")
	const edges = if padding ~= nil
		then padding.PaddingTop.Offset + padding.PaddingBottom.Offset
		else 0
	const height = layout.AbsoluteContentSize.Y / Instances.offsetScale(list) + edges
	list.Size = UDim2.new(list.Size.X.Scale, list.Size.X.Offset, 0, height)
end

const function setRushPanelOpen(open: boolean): ()
	rushPanelOpen = open and #currentRushList > 0
	if rushPanelOpen then
		setBoostListVisible(false)
	end
	if rushPanel ~= nil then
		rushPanel.Visible = rushPanelOpen
	end
end

const function rebuildBoostList(list: { string }): ()
	if boostListFrame == nil or boostListItemTemplate == nil then
		return
	end
	const template = boostListItemTemplate :: TextLabel

	for _, child in boostListFrame:GetChildren() do
		if child:IsA("TextLabel") and child ~= template then
			child:Destroy()
		end
	end

	template.Visible = false

	for _, name in list do
		const clone = template:Clone()
		clone.Name = `Item_{name}`
		clone.Text = name
		clone.Visible = true
		clone.Parent = boostListFrame
	end
end

const function updateBoostList(): ()
	const boostNames = PlayerAttributes.boostItemNames(localPlayer) or ""
	const pieces = string.split(boostNames, ",")
	const list = {}
	for _, piece in pieces do
		const trimmed = Formatting.trim(piece)
		if trimmed ~= "" then
			table.insert(list, trimmed)
		end
	end

	currentBoostList = list
	rebuildBoostList(currentBoostList)
end

const function syncBoostsUsedFromAttribute(): ()
	updateBoostList()
	if boostsUsedLabel ~= nil then
		boostsUsedLabel.Visible = #currentBoostList > 0
		if #currentBoostList == 0 then
			setBoostListVisible(false)
		end
	end
end

const function rebuildTowerRushList(): ()
	if rushProgressListFrame == nil or rushProgressItemTemplate == nil then
		return
	end
	const template = rushProgressItemTemplate :: TextLabel

	for _, child in rushProgressListFrame:GetChildren() do
		if child:IsA("TextLabel") and child ~= template then
			child:Destroy()
		end
	end

	template.Visible = false

	for index, acronym in currentRushList do
		const clone = template:Clone()
		clone.Name = `RushTower_{acronym}`
		clone.Text = acronym

		const textColor, strokeColor = Difficulty.getTowerColors(acronym)
		clone.TextColor3 = textColor
		clone.TextStrokeColor3 = strokeColor

		if index < currentRushIndex then
			clone.BackgroundColor3 = RUSH_COLOR_DONE
		elseif index == currentRushIndex then
			clone.BackgroundColor3 = RUSH_COLOR_CURRENT
		else
			clone.BackgroundColor3 = RUSH_COLOR_PENDING
		end

		clone.Visible = true
		clone.Parent = rushProgressListFrame
	end
end

const function refreshTowerRushUI(): ()
	if towerRushProgressLabel ~= nil then
		towerRushProgressLabel.TextColor3 = currentRushDifficultyColor
		towerRushProgressLabel.TextStrokeColor3 =
			currentRushStrokeColor:Lerp(Color3.new(1, 1, 1), 0.5)
	end
	if towerRushNameLabel ~= nil then
		towerRushNameLabel.Text = currentRushName
		towerRushNameLabel.TextColor3 = currentRushDifficultyColor
		towerRushNameLabel.TextStrokeColor3 = currentRushStrokeColor
	end

	rebuildTowerRushList()
	if #currentRushList == 0 then
		setRushPanelOpen(false)
	end
end

const function updateTowerRush(): ()
	const rushId = PlayerAttributes.currentTowerRush(localPlayer)
	const rush: TowerRush? = if rushId ~= nil then TowerRushes[rushId] else nil

	if rush ~= nil then
		const rushInfo = Difficulty.getTower(rushId :: string)
		currentRushName = if rushInfo ~= nil then rushInfo.name else rushId :: string
		currentRushDifficultyColor, currentRushStrokeColor =
			Difficulty.getTowerColors(rushId :: string)
		currentRushList = table.clone(rush.towers)
	else
		currentRushName = ""
		currentRushDifficultyColor = NO_RUSH_COLOR
		currentRushStrokeColor = NO_RUSH_STROKE
		currentRushList = {}
	end

	refreshTowerRushUI()
end

function HudController.setTowerRush(progress: number, total: number): ()
	currentRushIndex = progress
	updateTowerRush()

	if towerRushProgressLabel ~= nil then
		towerRushProgressLabel.Text = `{progress}/{total}`
		towerRushProgressLabel.Visible = total ~= 0
	end

	if total == 0 then
		setRushPanelOpen(false)
	end
end

function HudController.refreshBoostsUsed(): ()
	syncBoostsUsedFromAttribute()
	setBoostListVisible(false)
end

function HudController.setRestartLabel(progress: number, awaitingTap: boolean?): ()
	TowerHud.setRestartProgress(progress, awaitingTap == true)
end

const function bindHoverVisibility(target: GuiObject, setVisible: (boolean) -> ()): ()
	trove:Add(target.MouseEnter:Connect(function()
		setVisible(true)
	end))
	trove:Add(target.MouseLeave:Connect(function()
		setVisible(false)
	end))
end

const function updateRunModes(): ()
	const isPlaying = PlayerAttributes.currentTower(localPlayer) ~= nil
		or PlayerAttributes.currentTowerRush(localPlayer) ~= nil
	const mode = PlayerAttributes.runMode(localPlayer)

	if practiceModeLabel ~= nil then
		practiceModeLabel.Visible = isPlaying and mode == "Practice"
	end
	if allJumpsModeLabel ~= nil then
		allJumpsModeLabel.Visible = isPlaying and mode == "AllJumps"
	end

	const label = modifiersLabel
	const messages = MessagesConfig.modifiers
	if label == nil or messages == nil then
		return
	end
	const names = ModifierRules.names(ModifierRules.decode(PlayerAttributes.modifiers(localPlayer)))
	label.Visible = isPlaying and #names > 0
	label.Text = Formatting.fill(messages.hud, { List = table.concat(names, ", ") })
end

const function updateBestTime(): ()
	const label = bestTimeLabel
	if label == nil then
		return
	end
	const rush = PlayerAttributes.currentTowerRush(localPlayer)
	const tower = PlayerAttributes.currentTower(localPlayer)
	const stat = if rush ~= nil
		then rushStats[rush]
		elseif tower ~= nil then towerStats[tower]
		else nil
	const mode = PlayerAttributes.runMode(localPlayer)
	const best = if stat == nil or mode == "Practice"
		then 0
		elseif mode == "AllJumps" then stat.bestAjWinTime
		else stat.bestWinTime
	const messages = MessagesConfig.personalBests
	if messages == nil or best <= 0 or timerHidden or not timerHovered then
		label.Visible = false
		return
	end
	label.Text = Formatting.fill(messages.hud, { Time = Time.formatTimer(best) })
	label.Visible = true
end

function HudController.applyCompletions(data: AccountTypes.PlayerData): ()
	towerStats = data.towerStats
	rushStats = data.towerRushStats
	updateBestTime()
end

function HudController.setTimerHidden(hidden: boolean): ()
	timerHidden = hidden
	updateBestTime()
end

const function resolveParts(gui: ScreenGui): ()
	towerRushProgressLabel = Instances.findTextButton(gui, "TowerRushProgress", true)
	rushPanel = Instances.findGuiObject(gui, "RushPanel", true)
	towerRushNameLabel = Instances.findLabel(gui, "TowerRushName", true)
	boostsUsedLabel = Instances.findGuiObject(gui, "BoostsUsed", true)
	practiceModeLabel = Instances.findLabel(gui, "PracticeMode", true)
	allJumpsModeLabel = Instances.findLabel(gui, "AJMode", true)
	modifiersLabel = Instances.findLabel(gui, "ModifiersLabel", true)
	rushProgressListFrame = Instances.findScrollingFrame(gui, "TRProgressList", true)
	boostListFrame = Instances.findScrollingFrame(gui, "BoostList", true)
	bestTimeLabel = Instances.findLabel(gui, "BestTime", true)
	rushProgressItemTemplate = Instances.findLabel(rushProgressListFrame, "TowerName")
	boostListItemTemplate = Instances.findLabel(boostListFrame, "ItemName")
end

function HudController.startAsync(): ()
	if started then
		return
	end
	started = true

	const gui = Screens.waitForAsync("TowerGUI")
	assert(gui ~= nil, "PlayerGui.TowerGUI must exist and be a ScreenGui")
	gui.Enabled = true
	-- Above the topbar icons, which TopbarPlus draws at its base order and one
	-- over: on a narrow screen they reach the timer, and the timer matters more.
	-- A field TopbarPlus sets at runtime and does not type.
	const topbar = (TopbarPlus :: unknown) :: { baseDisplayOrder: number? }
	gui.DisplayOrder = math.max(gui.DisplayOrder, (topbar.baseDisplayOrder or 10) + 2)
	-- An open menu covers the lines under the timer. The loading screen lifts
	-- TowerGUI back over the menu while it shows.
	const menu = Screens.waitForAsync("MainMenu")
	if menu ~= nil then
		menu.DisplayOrder = math.max(menu.DisplayOrder, gui.DisplayOrder + 1)
	end

	resolveParts(gui)
	if const winningDisabled = Instances.findLabel(gui, "WinningDisabled", true) then
		const function updateWinningStatus(): ()
			winningDisabled.Visible = PlayerAttributes.winningDisabled(localPlayer)
		end
		trove:Add(
			PlayerAttributes.changed(localPlayer, "WinningDisabled"):Connect(updateWinningStatus)
		)
		updateWinningStatus()
	end
	LoadingScreen.setup(gui)
	TowerHud.setup(gui)
	trove:Add(BlinkClient.TeleportProgress.On(function(notice)
		if notice.stage == "Starting" then
			LoadingScreen.showTeleport(notice.destination)
		else
			LoadingScreen.hideTeleport()
		end
	end) :: Trove.Trackable)

	const boosts = boostsUsedLabel
	if boosts ~= nil and boostListFrame ~= nil then
		bindHoverVisibility(boosts, function(hovered)
			if hovered then
				setRushPanelOpen(false)
			end
			setBoostListVisible(hovered)
		end)
	end
	const rushLayout = if rushProgressListFrame ~= nil
		then rushProgressListFrame:FindFirstChildOfClass("UIListLayout")
		else nil
	if rushLayout ~= nil then
		trove:Add(rushLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fitRushList))
	end
	if towerRushProgressLabel ~= nil then
		trove:Add(towerRushProgressLabel.Activated:Connect(function()
			setRushPanelOpen(not rushPanelOpen)
		end))
	end
	if const closeButton = Instances.findButton(rushPanel, "CloseButton", true) then
		trove:Add(closeButton.Activated:Connect(function()
			setRushPanelOpen(false)
		end))
	end
	const timerTarget = Instances.findGuiObject(gui, "TimerPanel", true)
		or Instances.findGuiObject(gui, "Timer", true)
	if timerTarget ~= nil then
		bindHoverVisibility(timerTarget, function(hovered)
			timerHovered = hovered
			updateBestTime()
		end)
	end

	trove:Add(
		PlayerAttributes.changed(localPlayer, "BoostItemNames"):Connect(syncBoostsUsedFromAttribute)
	)
	const function refreshRun(): ()
		updateRunModes()
		updateBestTime()
	end
	trove:Add(PlayerAttributes.changed(localPlayer, "CurrentTowerRush"):Connect(function()
		updateTowerRush()
		refreshRun()
	end))
	trove:Add(PlayerAttributes.changed(localPlayer, "CurrentTower"):Connect(refreshRun))
	trove:Add(PlayerAttributes.changed(localPlayer, "RunMode"):Connect(refreshRun))
	trove:Add(PlayerAttributes.changed(localPlayer, "Modifiers"):Connect(updateRunModes))

	syncBoostsUsedFromAttribute()
	currentRushIndex = PlayerAttributes.currentTowerRushIndex(localPlayer)
	updateTowerRush()
	updateRunModes()
	updateBestTime()
end

function HudController.destroy(): ()
	if not started then
		return
	end
	started = false

	trove:Clean()
	TowerHud.destroy()
	LoadingScreen.destroy()
	towerRushProgressLabel = nil
	towerRushNameLabel = nil
	rushPanel = nil
	rushPanelOpen = false
	boostsUsedLabel = nil
	practiceModeLabel = nil
	allJumpsModeLabel = nil
	modifiersLabel = nil
	rushProgressListFrame = nil
	rushProgressItemTemplate = nil
	boostListFrame = nil
	boostListItemTemplate = nil
	currentBoostList = {}
	currentRushList = {}
end

return HudController
