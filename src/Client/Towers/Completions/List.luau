const Players = game:GetService("Players")

const AccountData = require("@Shared/Accounts/AccountData")
const AccountTypes = require("@Shared/Accounts/AccountTypes")
const Areas = require("@Shared/Teleport/Areas")
const Catalog = require("@Client/Towers/Completions/Catalog")
const ConfigTypes = require("@Shared/ConfigTypes")
const Details = require("@Client/Towers/Completions/Details")
const Difficulty = require("@Shared/Towers/Difficulty")
const EloProfile = require("@Shared/Accounts/EloProfile")
const ExtendedCompletions = require("@Shared/Towers/ExtendedCompletions")
const Formatting = require("@Shared/Formatting")
const Instances = require("@Shared/Instances")
const MessagesConfig = require("@Config/Messages")
const Rainbow = require("@Client/UI/Rainbow")
const TicketCooldowns = require("@Client/Towers/Completions/TicketCooldowns")
const Time = require("@Shared/Towers/Time")
const Tooltip = require("@Client/UI/Components/Tooltip")
const Trove = require("@Packages/trove")
const VisualsConfig = require("@Config/Visuals")

type CompletionData = AccountTypes.CompletionData
type Stats = AccountTypes.TowerStat
type TowerData = ConfigTypes.Tower
type DifficultyEntry = Catalog.DifficultyEntry
type HardestTower = Catalog.HardestTower

export type SortMode = "Areas" | "Difficulties"

type GroupEntry = {
	acronym: string,
	data: TowerData,
	emblem: string,
}

type Group = {
	title: string,
	icon: string,
	titleColor: Color3?,
	titleStroke: Color3?,
	entries: { GroupEntry },
}

type GroupCounts = {
	total: number,
	completed: number,
	hardest: HardestTower,
}

type Category = {
	frame: Frame,
	list: Frame,
	title: TextLabel,
	bar: Frame,
}

export type Renderer = {
	render: (
		data: CompletionData,
		sortMode: SortMode,
		extended: boolean,
		userName: string,
		userId: number
	) -> (),
	updateElo: () -> (),
	updateRainbow: () -> (),
	updateCooldown: () -> (),
	destroy: () -> (),
}

type State = {
	menu: Frame,
	detailsScrim: Frame,
	details: ScrollingFrame,
	detailsName: TextLabel,
	hover: TextLabel,
	places: ScrollingFrame,
	placeTemplate: Frame,
	towerTemplate: GuiButton,
	playerName: TextLabel,
	playerAvatar: ImageLabel,
	elo: TextLabel,
	totalBar: Frame,
	hardest: TextLabel,
	playtime: TextLabel?,
	tooltip: Tooltip.Tooltip,
	hardestDifficulty: number?,
	rushButtons: { [GuiObject]: boolean? },
	rainbowFills: { Frame },
	data: CompletionData?,
	userId: number,
	shown: GroupEntry?,
	cooldownSeconds: number?,
	restoreHardestColor: () -> (),
	restoreHardestStroke: () -> (),
	trove: Trove.Trove,
}

const Data = AccountData.Client

const ELO_BOARD = "Elo"

const COMPLETED_COLOR = VisualsConfig.completions.beaten
const AJ_COMPLETED_COLOR = VisualsConfig.completions.allJumpsBeaten
const DEFAULT_FILL_COLOR = VisualsConfig.completions.notBeaten

const DEFAULT_STATS: Stats = {
	attempts = 0,
	wins = 0,
	allJumpsWins = 0,
	totalTimeSpent = 0,
	bestWinTime = 0,
	bestAjWinTime = 0,
}

const function eloRank(userId: number): number?
	if userId == Players.LocalPlayer.UserId then
		return Data.GetMyRank(ELO_BOARD)
	end
	for _, entry in Data.GetLeaderboard(ELO_BOARD) do
		if entry.UserId == userId then
			return entry.Rank
		end
	end
	return nil
end

const function updateProgressBar(
	bar: Frame,
	completed: number,
	total: number,
	label: string?
): Frame
	const progressText, ratio = Catalog.formatProgress(completed, total, label)
	const fill = Instances.expectFrame(bar, "Fill")
	fill.Size = UDim2.fromScale(ratio, 1)
	fill:SetAttribute("Is100Percent", ratio >= 1)
	Instances.expectLabel(bar, "ProgressLabel").Text = progressText
	return fill
end

const function buildGroups(sortMode: SortMode, extended: boolean): { Group }
	const groups: { Group } = {}

	if sortMode == "Areas" then
		for _, area in Areas.list() do
			if not extended and ExtendedCompletions.isExtendedArea(area.id) then
				continue
			end
			const emblem = area.emblem or ""
			const entries: { GroupEntry } = {}
			for _, towerEntry in Catalog.buildAreaEntries(area.id, extended) do
				table.insert(entries, {
					acronym = towerEntry.acronym,
					data = towerEntry.data,
					emblem = emblem,
				})
			end
			table.insert(groups, { title = area.name, icon = emblem, entries = entries })
		end
		return groups
	end

	const towersByDifficulty, sortedRatings = Catalog.buildByDifficulty(extended)
	for _, rating in sortedRatings do
		const towers = towersByDifficulty[rating]
		table.sort(towers, function(left: DifficultyEntry, right: DifficultyEntry): boolean
			if left.data.difficulty ~= right.data.difficulty then
				return left.data.difficulty < right.data.difficulty
			end
			return left.acronym < right.acronym
		end)

		const entries: { GroupEntry } = {}
		for _, towerEntry in towers do
			table.insert(entries, {
				acronym = towerEntry.acronym,
				data = towerEntry.data,
				emblem = towerEntry.areaEmblem,
			})
		end

		const name = Difficulty.getNameByRating(rating)
		const color, stroke = Difficulty.getColors(name)
		table.insert(groups, {
			title = name,
			icon = Difficulty.getInfo(name).image or "",
			titleColor = color,
			titleStroke = stroke,
			entries = entries,
		})
	end
	return groups
end

const function createCategory(template: Frame, name: string, icon: string): Category
	const frame = template:Clone()
	frame.Name = name
	-- Not AutomaticSize: a card taller than the list, made while the menu is
	-- open, never draws its own background.
	Instances.fitToContent(frame)
	const info = Instances.expectFrame(frame, "PlaceInfo")
	const title = Instances.expectLabel(info, "PlaceName")
	title.Text = name
	const hasIcon = Formatting.hasImage(icon)
	for _, iconName in { "Icon", "Icon2" } do
		const image = Instances.expectImage(info, iconName)
		image.Visible = hasIcon
		if hasIcon then
			image.Image = icon
		end
	end
	return {
		frame = frame,
		list = Instances.expectFrame(frame, "List"),
		title = title,
		bar = Instances.expectFrame(frame, "NormalProgressBar"),
	}
end

const function getTowerStats(state: State, acronym: string): Stats
	const data = state.data
	if data == nil then
		return DEFAULT_STATS
	end

	const statCategory = if Difficulty.isRush(acronym) then data.towerRushStats else data.towerStats
	return statCategory[acronym] or DEFAULT_STATS
end

const function updateCooldown(state: State): ()
	const shown = state.shown
	if shown == nil or not state.detailsScrim.Visible then
		return
	end
	const seconds = if state.userId == Players.LocalPlayer.UserId
		then math.ceil(TicketCooldowns.remaining(shown.acronym))
		else 0
	if seconds == state.cooldownSeconds then
		return
	end
	state.cooldownSeconds = seconds
	Details.showCooldown(state.details, seconds)
end

const function showTowerDetails(state: State, entry: GroupEntry): ()
	if state.data == nil then
		return
	end

	state.shown = entry
	state.tooltip.hide()
	Details.show(state.details, entry.acronym, entry.data, getTowerStats(state, entry.acronym))
	state.detailsScrim.Visible = true
	state.cooldownSeconds = nil
	updateCooldown(state)
end

const function updatePlaytime(state: State, data: CompletionData): ()
	const label = state.playtime
	if label == nil then
		return
	end
	local seconds = 0
	for _, stat in data.towerStats do
		seconds += stat.totalTimeSpent
	end
	label.Text = Time.formatDuration(seconds)
end

const function updateElo(state: State): ()
	const data = state.data
	if data == nil then
		return
	end
	const rank = eloRank(state.userId)
	state.elo.Text = if rank ~= nil then `{data.elo} (#{rank})` else tostring(data.elo)
end

const function showDifficulty(state: State, difficulty: number, isRush: boolean): ()
	state.hover:SetAttribute("isRush", isRush)
	state.tooltip.show(Difficulty.getRichText(difficulty))
end

const function createTowerButton(state: State, entry: GroupEntry): (GuiButton, boolean)
	const data = assert(state.data, "Completion data is not set.")
	const acronym, towerData = entry.acronym, entry.data
	const button = state.towerTemplate:Clone()
	const towerName = Instances.expectLabel(button, "TowerName")
	const emblem = Instances.expectImage(button, "Emblem")
	const isRush = Difficulty.isRush(acronym)
	const towerColor, towerStroke = Difficulty.getTowerColors(acronym)
	const hasEmblem = Formatting.hasImage(entry.emblem)

	button.Name = acronym
	towerName.Text = acronym
	towerName.TextColor3 = towerColor
	towerName.TextStrokeColor3 = towerStroke
	emblem.Visible = hasEmblem
	if hasEmblem then
		emblem.Image = entry.emblem
		emblem.ImageColor3 = towerColor
	end

	if isRush then
		state.rushButtons[button] = true
	end

	const completionList = if isRush then data.completedTowerRushes else data.completedTowers
	const isCompleted = table.find(completionList, acronym) ~= nil
	const isAjCompleted = not isRush and table.find(data.completedAjTowers, acronym) ~= nil
	const hasAllJumpsWin = isAjCompleted or getTowerStats(state, acronym).allJumpsWins > 0

	if isCompleted then
		button.BackgroundColor3 = COMPLETED_COLOR
	elseif hasAllJumpsWin then
		button.BackgroundColor3 = AJ_COMPLETED_COLOR
	end

	-- MouseEnter still fires on buttons under the details, scrim or not.
	button.MouseEnter:Connect(function()
		if state.detailsScrim.Visible then
			return
		end
		towerName.Text = towerData.name
		showDifficulty(state, towerData.difficulty, isRush)
	end)
	button.MouseLeave:Connect(function()
		towerName.Text = acronym
		state.tooltip.hide()
	end)
	button.Activated:Connect(function()
		showTowerDetails(state, entry)
	end)
	button.Visible = true

	return button, isCompleted
end

const function renderGroup(
	state: State,
	group: Group,
	hardestTower: HardestTower,
	label: string
): GroupCounts
	const category = createCategory(state.placeTemplate, group.title, group.icon)
	if group.titleColor ~= nil and group.titleStroke ~= nil then
		category.title.TextColor3 = group.titleColor
		category.title.TextStrokeColor3 = group.titleStroke
	end

	const counts: GroupCounts = { total = 0, completed = 0, hardest = hardestTower }
	for _, entry in group.entries do
		const button, isCompleted = createTowerButton(state, entry)
		button.Parent = category.list

		counts.total += 1
		if not isCompleted then
			continue
		end
		counts.completed += 1
		if not Difficulty.isRush(entry.acronym) then
			counts.hardest =
				Catalog.updateHardest(counts.hardest, entry.data.difficulty, entry.acronym)
		end
	end

	table.insert(
		state.rainbowFills,
		updateProgressBar(category.bar, counts.completed, counts.total, label)
	)
	category.frame.Visible = true
	category.frame.Parent = state.places
	return counts
end

const function render(
	state: State,
	data: CompletionData,
	sortMode: SortMode,
	extended: boolean,
	userName: string,
	userId: number
): ()
	state.data = data
	state.userId = userId
	table.clear(state.rushButtons)
	table.clear(state.rainbowFills)
	for _, child in state.places:GetChildren() do
		if child:IsA("Frame") and child.Name ~= state.placeTemplate.Name then
			child:Destroy()
		end
	end

	local totalCount = 0
	local completedCount = 0
	local hardestTower: HardestTower = { difficulty = -math.huge, acronym = nil }

	const messages = MessagesConfig.completions
	const label = if extended then messages.extended or "Extended" else messages.normal or "Normal"
	for _, group in buildGroups(sortMode, extended) do
		if #group.entries == 0 then
			continue
		end
		const counts = renderGroup(state, group, hardestTower, label)
		totalCount += counts.total
		completedCount += counts.completed
		hardestTower = counts.hardest
	end

	table.insert(
		state.rainbowFills,
		updateProgressBar(state.totalBar, completedCount, totalCount, nil)
	)
	state.playerName.Text = Formatting.fill(MessagesConfig.completions.title, { Name = userName })
	state.playerAvatar.Image = Formatting.headshot(userId, 150)
	updateElo(state)
	updatePlaytime(state, data)
	const shown = state.shown
	if state.detailsScrim.Visible and shown ~= nil then
		showTowerDetails(state, shown)
	end
	const hardest = state.hardest
	state.hardestDifficulty = if hardestTower.acronym ~= nil then hardestTower.difficulty else nil
	if hardestTower.acronym ~= nil then
		hardest.Text = hardestTower.acronym
		hardest.TextColor3, hardest.TextStrokeColor3 =
			Difficulty.getTowerColors(hardestTower.acronym)
	else
		hardest.Text = MessagesConfig.completions.none
		state.restoreHardestColor()
		state.restoreHardestStroke()
	end
end

const function updateRainbow(state: State): ()
	const hover = state.hover
	if not state.menu.Visible and not hover.Visible then
		return
	end

	const rainbowColor = Rainbow.color()
	const strokeColor = rainbowColor:Lerp(Color3.new(), 0.7)

	for button in state.rushButtons do
		if button.Parent == nil then
			state.rushButtons[button] = nil
			continue
		end

		const towerName = button:FindFirstChild("TowerName")
		if towerName ~= nil and towerName:IsA("TextLabel") then
			towerName.TextColor3 = rainbowColor
			towerName.TextStrokeColor3 = strokeColor
		end
		const emblem = button:FindFirstChild("Emblem")
		if emblem ~= nil and emblem:IsA("ImageLabel") then
			emblem.ImageColor3 = rainbowColor
		end
	end

	for _, fill in state.rainbowFills do
		fill.BackgroundColor3 = if fill:GetAttribute("Is100Percent") == true
			then rainbowColor
			else DEFAULT_FILL_COLOR
	end

	if hover.Visible and hover:GetAttribute("isRush") == true then
		hover.TextColor3 = rainbowColor
	end
	if state.detailsScrim.Visible and state.details:GetAttribute("isRush") == true then
		state.detailsName.TextColor3 = rainbowColor
		state.detailsName.TextStrokeColor3 = strokeColor
	end
end

const function destroy(state: State): ()
	state.data = nil
	state.tooltip.destroy()
	state.trove:Destroy()
	table.clear(state.rushButtons)
	table.clear(state.rainbowFills)
end

const function new(menu: Frame): Renderer
	const detailsScrim = Instances.expectFrame(menu, "DetailsScrim")
	const details = Instances.expectScrollingFrame(detailsScrim, "DetailsFrame")
	const hover = Instances.expectLabel(menu, "DifficultyHover")
	const places = Instances.expectScrollingFrame(menu, "PlacesContainer")
	const placeTemplate = Instances.expectFrame(places, "PlaceTemplate")
	const header = Instances.expectFrame(menu, "Header")
	const stats = Instances.expectFrame(menu, "Stats")
	const hardestBox = Instances.expectFrame(stats, "HardestStat")
	const hardest = Instances.expectLabel(hardestBox, "PlayerHardest")
	const state: State = {
		menu = menu,
		detailsScrim = detailsScrim,
		details = details,
		detailsName = Instances.expectLabel(details, "NameLabel", true),
		hover = hover,
		places = places,
		placeTemplate = placeTemplate,
		towerTemplate = Instances.expectButton(placeTemplate, "TowerTemplate", true),
		playerName = Instances.expectLabel(header, "PlayerName"),
		playerAvatar = Instances.expectImage(header, "PlayerAvatar"),
		elo = Instances.expectLabel(stats, "PlayerElo", true),
		totalBar = Instances.expectFrame(stats, "TotalNormalProgressBar", true),
		hardest = hardest,
		playtime = Instances.findLabel(
			Instances.findFrame(stats, "PlaytimeStat"),
			"PlayerPlaytime"
		),
		tooltip = Tooltip.new(hover),
		hardestDifficulty = nil,
		rushButtons = {},
		rainbowFills = {},
		data = nil,
		userId = 0,
		shown = nil,
		cooldownSeconds = nil,
		restoreHardestColor = Instances.rememberProperty(hardest, "TextColor3"),
		restoreHardestStroke = Instances.rememberProperty(hardest, "TextStrokeColor3"),
		trove = Trove.new(),
	}
	placeTemplate.Visible = false
	const eloStat = state.elo.Parent
	if not EloProfile.isEnabled() and eloStat ~= nil and eloStat:IsA("GuiObject") then
		eloStat.Visible = false
	end

	state.trove:Add(hardestBox.MouseEnter:Connect(function()
		const difficulty = state.hardestDifficulty
		if difficulty ~= nil and not detailsScrim.Visible then
			showDifficulty(state, difficulty, false)
		end
	end))
	state.trove:Add(hardestBox.MouseLeave:Connect(function()
		state.tooltip.hide()
	end))
	state.towerTemplate.Visible = false

	return {
		render = function(data, sortMode, extended, userName, userId)
			render(state, data, sortMode, extended, userName, userId)
		end,
		updateElo = function()
			updateElo(state)
		end,
		updateRainbow = function()
			updateRainbow(state)
		end,
		updateCooldown = function()
			updateCooldown(state)
		end,
		destroy = function()
			destroy(state)
		end,
	}
end

const List = {
	new = new,
}

return List
