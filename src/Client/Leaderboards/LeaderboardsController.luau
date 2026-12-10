const Players = game:GetService("Players")

const AccountData = require("@Shared/Accounts/AccountData")
const AccountTypes = require("@Shared/Accounts/AccountTypes")
const BlinkClient = require("@SharedNetwork/BlinkClient")
const BoardList = require("@Client/Leaderboards/BoardList")
const ConfigTypes = require("@Shared/ConfigTypes")
const Difficulty = require("@Shared/Towers/Difficulty")
const EloProfile = require("@Shared/Accounts/EloProfile")
const Formatting = require("@Shared/Formatting")
const Instances = require("@Shared/Instances")
const MenuUI = require("@Client/UI/Components/MenuUI")
const MessagesConfig = require("@Config/Messages")
const ProjectConfig = require("@Config/Project")
const Tags = require("@Shared/Tags")
const Time = require("@Shared/Towers/Time")
const TowerPicker = require("@Client/UI/Components/TowerPicker")
const Trove = require("@Packages/trove")

type PlayerData = AccountTypes.PlayerData
type Choice = TowerPicker.Choice
type Stat = "towers" | "allJumps" | "elo"

type ScoreTab = {
	button: string,
	frame: string,
	board: string,
	stat: Stat,
}

type Fetched = {
	board: BlinkClient.TimesBoard,
	at: number,
}

const SCORE_TABS: { ScoreTab } = {
	{ button = "TowersTab", frame = "TowersBoard", board = "Towers", stat = "towers" },
	{ button = "AllJumpsTab", frame = "AllJumpsBoard", board = "AllJumps", stat = "allJumps" },
	{ button = "EloTab", frame = "EloBoard", board = "Elo", stat = "elo" },
}
const REFETCH_SECONDS = 60

const Data = AccountData.Client
const localPlayer = Players.LocalPlayer

const trove = Trove.new()
local started = false
local messages: ConfigTypes.LeaderboardMessages
const visibleScoreLists: { [string]: BoardList.BoardList? } = {}
local timesVisible = false
local timesList: BoardList.BoardList? = nil
local titleLabel: TextLabel? = nil
local normalMode: GuiButton? = nil
local allJumpsMode: GuiButton? = nil
local picker: TowerPicker.TowerPicker? = nil
local playerData: PlayerData? = nil
local choice: Choice? = nil
local inAllJumps = false
const fetched: { [string]: Fetched? } = {}
local requestId = 0

const LeaderboardsController = {}

const function ownScore(stat: Stat): number?
	const data = playerData
	if data == nil then
		return nil
	end
	if stat == "towers" then
		return data.towers
	elseif stat == "allJumps" then
		return data.allJumps
	end
	return data.elo
end

const function drawScores(tab: ScoreTab): ()
	const list = visibleScoreLists[tab.board]
	if list == nil then
		return
	end
	const rows: { BoardList.Row } = {}
	for _, entry in Data.GetLeaderboard(tab.board) do
		table.insert(rows, {
			rank = entry.Rank,
			userId = entry.UserId,
			name = entry.Name,
			value = tostring(entry.Score),
		})
	end
	const score = ownScore(tab.stat)
	list.show(rows, {
		rank = Data.GetMyRank(tab.board),
		value = if score ~= nil then tostring(score) else nil,
	})
	list.setStatus(if #rows == 0 then messages.empty else nil)
end

const function boardKey(picked: Choice, allJumps: boolean): string
	return `{picked.kind}/{picked.name}/{if allJumps then "AllJumps" else "Normal"}`
end

const function ownBest(picked: Choice, allJumps: boolean): number?
	const data = playerData
	if data == nil then
		return nil
	end
	const stats = if picked.kind == "Rush" then data.towerRushStats else data.towerStats
	const stat = stats[picked.name]
	if stat == nil then
		return nil
	end
	const best = if allJumps then stat.bestAjWinTime else stat.bestWinTime
	return if best > 0 then best else nil
end

const function drawTimes(picked: Choice, allJumps: boolean, board: BlinkClient.TimesBoard?): ()
	const list = timesList
	if list == nil then
		return
	end
	const best = ownBest(picked, allJumps)
	const you: BoardList.You = {
		rank = nil,
		value = if best ~= nil then Time.formatTimer(best) else nil,
	}
	if board == nil then
		list.show({}, you)
		list.setStatus(messages.failed)
		return
	end

	const rows: { BoardList.Row } = {}
	for index, entry in board.entries do
		table.insert(rows, {
			rank = index,
			userId = entry.userId,
			name = entry.name,
			value = Time.formatTimer(entry.time),
		})
		if entry.userId == localPlayer.UserId then
			you.rank = index
		end
	end
	list.show(rows, you)
	list.setStatus(if #rows == 0 then messages.noTimes else nil)
end

const function drawHeading(picked: Choice): ()
	const label = titleLabel
	if label ~= nil then
		const tower = Difficulty.getTower(picked.name)
		label.Text = Formatting.fill(messages.boardTitle, {
			Acronym = picked.name,
			Name = if tower ~= nil then tower.name else picked.name,
		})
		label.TextColor3, label.TextStrokeColor3 = Difficulty.getTowerColors(picked.name)
	end
	if normalMode ~= nil then
		Instances.setTag(normalMode, Tags.selected, not inAllJumps)
	end
	if allJumpsMode ~= nil then
		Instances.setTag(allJumpsMode, Tags.selected, inAllJumps)
	end
end

const function showTimesAsync(): ()
	const picked = choice
	const list = timesList
	if not timesVisible or picked == nil or list == nil then
		return
	end
	drawHeading(picked)

	const allJumps = inAllJumps
	const key = boardKey(picked, allJumps)
	requestId += 1
	const thisRequest = requestId
	const held = fetched[key]
	if held ~= nil and os.clock() - held.at < REFETCH_SECONDS then
		drawTimes(picked, allJumps, held.board)
		return
	end

	list.setStatus(messages.loading)
	const answered, reply = pcall(function()
		return BlinkClient.GetTimesBoard.Invoke({
			kind = picked.kind,
			name = picked.name,
			allJumps = allJumps,
		})
	end)
	if thisRequest ~= requestId then
		return
	end
	const board = if answered then reply else nil
	if board ~= nil then
		fetched[key] = { board = board, at = os.clock() }
	end
	drawTimes(picked, allJumps, board)
end

const function bindTab(button: GuiButton, page: GuiObject, onReselect: (() -> ())?): ()
	trove:Add(button.Activated:Connect(function()
		const alreadyOpen = page.Visible
		MenuUI.openFrame(page, button, true)
		if alreadyOpen and onReselect ~= nil then
			onReselect()
		end
	end))
	trove:Add(button.MouseEnter:Connect(MenuUI.playHover))
end

const function bindScoreTabs(
	menu: GuiObject,
	tabs: Instance
): { { button: GuiButton, page: GuiObject } }
	const bound: { { button: GuiButton, page: GuiObject } } = {}
	for _, tab in SCORE_TABS do
		const button = Instances.expectButton(tabs, tab.button)
		const page: GuiObject = Instances.expectFrame(menu, tab.frame)
		page.Visible = false
		if
			(tab.stat == "allJumps" and not ProjectConfig.allJumpsEnabled)
			or (tab.stat == "elo" and not EloProfile.isEnabled())
		then
			button.Visible = false
			continue
		end
		if tab.stat == "towers" then
			Instances.setButtonText(button, ProjectConfig.towerWordPlural)
		end
		const list = BoardList.new(page, messages.none, messages.you)
		MenuUI.observeVisibility(trove, page, function(visible)
			visibleScoreLists[tab.board] = if visible then list else nil
			if visible then
				drawScores(tab)
			end
		end)
		bindTab(button, page, nil)
		table.insert(bound, { button = button, page = page })
	end
	return bound
end

const function bindFastestTab(menu: GuiObject, tabs: Instance): ()
	const button = Instances.expectButton(tabs, "FastestTab")
	const page = Instances.expectFrame(menu, "FastestBoard")
	page.Visible = false
	timesList =
		BoardList.new(Instances.expectFrame(page, "Times", true), messages.none, messages.you)
	titleLabel = Instances.expectLabel(page, "BoardTitle", true)

	const normal = Instances.expectButton(page, "NormalMode", true)
	const allJumps = Instances.expectButton(page, "AllJumpsMode", true)
	normalMode, allJumpsMode = normal, allJumps
	if not ProjectConfig.allJumpsEnabled then
		const switch = allJumps.Parent
		if switch ~= nil and switch:IsA("GuiObject") then
			switch.Visible = false
		end
	end
	const function setMode(toAllJumps: boolean): ()
		if inAllJumps == toAllJumps then
			return
		end
		MenuUI.playTab()
		inAllJumps = toAllJumps
		task.spawn(showTimesAsync)
	end
	trove:Add(normal.Activated:Connect(function()
		setMode(false)
	end))
	trove:Add(allJumps.Activated:Connect(function()
		setMode(true)
	end))

	const newPicker = TowerPicker.new(
		Instances.expectScrollingFrame(page, "TowerList", true),
		messages.rushes,
		function(picked)
			choice = picked
			task.spawn(showTimesAsync)
		end
	)
	picker = newPicker
	choice = newPicker.first
	if choice ~= nil then
		newPicker.select(choice)
	end

	bindTab(button, page, function()
		task.spawn(showTimesAsync)
	end)
	MenuUI.observeVisibility(trove, page, function(visible)
		timesVisible = visible
		if visible then
			task.spawn(showTimesAsync)
		else
			requestId += 1
		end
	end)
end

function LeaderboardsController.setup(menu: GuiObject): ()
	if started then
		return
	end
	messages = assert(
		MessagesConfig.leaderboards,
		"Config > Messages has no leaderboards group; copy it from this release."
	)
	started = true

	const tabs = Instances.expectChild(menu, "LeaderboardTabs")
	const bound = bindScoreTabs(menu, tabs)
	bindFastestTab(menu, tabs)

	const first = bound[1]
	if first ~= nil then
		MenuUI.selectFrame(first.page, first.button, true)
	end

	trove:Add(Data.OnLeaderboard:Connect(function(name)
		for _, tab in SCORE_TABS do
			if tab.board == name then
				drawScores(tab)
			end
		end
	end))
end

function LeaderboardsController.applyPlayerData(data: PlayerData): ()
	playerData = data
	if not started then
		return
	end
	for _, tab in SCORE_TABS do
		drawScores(tab)
	end
	table.clear(fetched)
	if timesVisible then
		task.spawn(showTimesAsync)
	end
end

function LeaderboardsController.destroy(): ()
	if not started then
		return
	end
	started = false
	trove:Clean()
	if picker ~= nil then
		picker.destroy()
		picker = nil
	end
	table.clear(visibleScoreLists)
	table.clear(fetched)
	timesVisible = false
	requestId += 1
	timesList = nil
	titleLabel = nil
	normalMode = nil
	allJumpsMode = nil
	choice = nil
end

return LeaderboardsController
