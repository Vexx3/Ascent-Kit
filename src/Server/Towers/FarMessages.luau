const AccountData = require("@Shared/Accounts/AccountData")
const BlinkServer = require("@ServerNetwork/BlinkServer")
const ChatConfig = require("@Config/Chat")
const ConfigTypes = require("@Shared/ConfigTypes")
const Difficulty = require("@Shared/Towers/Difficulty")
const Events = require("@Server/Events")
const Formatting = require("@Shared/Formatting")
const MessagesConfig = require("@Config/Messages")
const ProjectConfig = require("@Config/Project")
const ShutdownService = require("@Server/Shutdown/ShutdownService")
const Time = require("@Shared/Towers/Time")
const TowerRegistry = require("@Server/Towers/TowerRegistry")
const TowerTypes = require("@Shared/Towers/TowerTypes")
const TowersConfig = require("@Config/Towers")
const Webhook = require("@Server/Announcements/Webhook")

type FarLevel = ConfigTypes.FarLevel
type FarMessagesConfig = ConfigTypes.FarMessages
type TowerInfo = TowerTypes.TowerInfo

const MARK_ATTRIBUTE = "FarMessage"
const NO_SET = "None"

const Data = AccountData.Server
local closing = false
local started = false

const FarMessages = {}

const function knownDifficulty(name: string): boolean
	return Difficulty.getInfo(name).name == name
end

const function difficultySet(config: FarMessagesConfig, rating: number): string?
	const towerRating = Difficulty.getInfo(Difficulty.getName(rating)).rating
	local chosen: string? = nil
	local chosenRating = -math.huge
	for name, set in config.byDifficulty do
		const listed = Difficulty.getInfo(name).rating
		if knownDifficulty(name) and listed <= towerRating and listed > chosenRating then
			chosen = set
			chosenRating = listed
		end
	end
	return chosen
end

const function setName(config: FarMessagesConfig, entry: ConfigTypes.Tower?): string?
	if entry == nil then
		return nil
	end
	if entry.farMessages ~= nil then
		return if entry.farMessages == NO_SET then nil else entry.farMessages
	end
	const byDifficulty = difficultySet(config, entry.difficulty)
	if byDifficulty == nil then
		return nil
	end
	const towerType = entry.type or TowersConfig.defaultType
	return config.byType[towerType] or byDifficulty
end

const function readMarks(tower: TowerInfo): { [string]: number }?
	local marks: { [string]: number }? = nil
	for index, checkpoint in tower.checkpoints do
		const word = checkpoint:GetAttribute(MARK_ATTRIBUTE)
		if type(word) == "string" and word ~= "" then
			const found = marks or {}
			marks = found
			if found[word] == nil then
				found[word] = index
			end
		end
	end
	return marks
end

const function levelReached(
	levels: { FarLevel },
	marks: { [string]: number }?,
	passed: number,
	count: number
): (FarLevel?, number)
	local reached: FarLevel? = nil
	local needed = 0
	for _, level in levels do
		const start = if marks ~= nil then marks[level.word] else level.at * count
		if start ~= nil and passed >= start then
			reached = level
			needed = start
		end
	end
	return reached, needed
end

function FarMessages.compose(
	config: FarMessagesConfig,
	run: Events.RunEnd,
	tower: TowerInfo,
	entry: ConfigTypes.Tower?,
	playerName: string
): { [string]: string }?
	if run.mode == "Practice" or (run.mode == "AllJumps" and not config.allJumpsRuns) then
		return nil
	end
	if run.boosted and not config.boostedRuns then
		return nil
	end
	const action = (config.actions :: { [string]: string? })[run.reason]
	if action == nil or action == "" or entry == nil or run.checkpointCount == 0 then
		return nil
	end
	const name = setName(config, entry)
	const levels = if name ~= nil then config.sets[name] else nil
	if levels == nil then
		return nil
	end

	const level, needed =
		levelReached(levels, readMarks(tower), run.checkpoints, run.checkpointCount)
	if level == nil or run.time < tower.minimumTime * needed / run.checkpointCount then
		return nil
	end

	const difficultyName = Difficulty.getName(entry.difficulty)
	return {
		Player = playerName,
		Action = action,
		Far = level.word,
		Tower = run.tower,
		TowerName = entry.name,
		Difficulty = difficultyName,
		DifficultyEmoji = Difficulty.getInfo(difficultyName).emoji or "",
		Time = Time.formatTimer(run.time),
		Progress = `{math.floor(run.checkpoints / run.checkpointCount * 100)}%`,
		Checkpoint = `{run.checkpoints}/{run.checkpointCount}`,
	}
end

function FarMessages.problems(config: FarMessagesConfig): { string }
	const found: { string } = {}
	const function needSet(where: string, set: string): ()
		if set ~= NO_SET and config.sets[set] == nil then
			table.insert(
				found,
				`{where} names the set "{set}", which Config > Chat.farMessages.sets does not have.`
			)
		end
	end

	for name, set in config.byDifficulty do
		if not knownDifficulty(name) then
			table.insert(
				found,
				`Config > Chat.farMessages.byDifficulty names "{name}", which is not a difficulty in Config > Towers.`
			)
		end
		needSet(`Config > Chat.farMessages.byDifficulty.{name}`, set)
	end
	for typeName, set in config.byType do
		if TowersConfig.types[typeName] == nil then
			table.insert(
				found,
				`Config > Chat.farMessages.byType names "{typeName}", which is not a type in Config > Towers.`
			)
		end
		needSet(`Config > Chat.farMessages.byType.{typeName}`, set)
	end
	for acronym, tower in TowersConfig.towers do
		if tower.farMessages ~= nil then
			needSet(`Config > Towers: {acronym}.farMessages`, tower.farMessages)
		end
	end

	for name, levels in config.sets do
		local previous = 0
		for _, level in levels do
			if level.word == "" then
				table.insert(
					found,
					`Config > Chat.farMessages.sets["{name}"] has a level with no word.`
				)
			end
			if not (level.at > previous and level.at <= 1) then
				table.insert(
					found,
					`Config > Chat.farMessages.sets["{name}"]: "{level.word}" is at {level.at}. Each level's \`at\` `
						.. "must be higher than the one before it, and at most 1."
				)
			end
			previous = level.at
		end
	end
	return found
end

const function announce(template: string, values: { [string]: string }): ()
	const escaped: { [string]: string } = {}
	for key, value in values do
		escaped[key] = Formatting.escapeRichText(value)
	end
	BlinkServer.GameAnnouncement.FireAll(
		`{MessagesConfig.wins.serverPrefix} {Formatting.fill(template, escaped)}`,
		Difficulty.getInfo(values.Difficulty).color,
		false
	)
end

const function keepsProgressQuiet(player: Player): boolean
	return Data.GetState(player) ~= "Ready" or Data.Get(player).settings.disableProgress.Get()
end

const function onRunEnded(player: Player, run: Events.RunEnd): ()
	const config = ChatConfig.farMessages
	if config == nil or not (config.chat or config.discord) then
		return
	end
	if run.reason == "quit" and (closing or ShutdownService.pending()) then
		return
	end
	if keepsProgressQuiet(player) then
		return
	end
	const tower = TowerRegistry.get(run.tower)
	if tower == nil then
		return
	end

	const playerName = if ProjectConfig.useDisplayName then player.DisplayName else player.Name
	const values =
		FarMessages.compose(config, run, tower, Difficulty.getTower(run.tower), playerName)
	if values == nil then
		return
	end
	if config.chat and config.chatMessage ~= "" then
		announce(config.chatMessage, values)
	end
	if config.discord and config.discordMessage ~= "" then
		Webhook.postAsync(
			config.webhook,
			{ content = Formatting.fill(config.discordMessage, values) }
		)
	end
end

const function warnAboutMarks(config: FarMessagesConfig): ()
	TowerRegistry.forEach(function(acronym, tower)
		const marks = readMarks(tower)
		if marks == nil then
			return
		end
		const name = setName(config, Difficulty.getTower(acronym))
		const levels: { ConfigTypes.FarLevel }? = if name ~= nil then config.sets[name] else nil
		if levels == nil then
			warn(
				`{acronym}'s checkpoints are marked for far messages, but it posts none: no set in `
					.. "Config > Chat.farMessages applies to it."
			)
			return
		end
		for word, index in marks do
			local known = false
			for _, level in levels do
				known = known or level.word == word
			end
			if not known then
				warn(
					`{acronym}'s checkpoint {index} has FarMessage "{word}", which its far message set `
						.. `("{name}") has no level called.`
				)
			end
		end
	end)
end

function FarMessages.start(): ()
	if started then
		return
	end
	started = true

	game:BindToClose(function()
		closing = true
	end)
	Events.runEnded:Connect(onRunEnded)

	const config = ChatConfig.farMessages
	if config ~= nil and (config.chat or config.discord) then
		warnAboutMarks(config)
	end
end

return FarMessages
