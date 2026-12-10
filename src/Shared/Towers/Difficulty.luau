const Workspace = game:GetService("Workspace")

const ConfigTypes = require("@Shared/ConfigTypes")
const TowerTypes = require("@Shared/Towers/TowerTypes")
const TowersConfig = require("@Config/Towers")

type DifficultyInfo = TowerTypes.DifficultyInfo

const configuredFirst = TowersConfig.firstRating
const FIRST_RATING = if configuredFirst ~= nil and math.isfinite(configuredFirst)
	then math.floor(configuredFirst)
	else 1
const LAST_RATING = FIRST_RATING + #TowersConfig.difficulties - 1

const DEFAULT_DIFFICULTY: DifficultyInfo = {
	name = "Unknown",
	rating = FIRST_RATING - 1,
	color = Color3.new(1, 1, 1),
	fancyFont = false,
	announceGlobally = false,
	announceAllJumpsGlobally = false,
}

const EDGE = 1e-9

const OUTLINE_DARKEN = 0.65
const OUTLINE_LIGHTEN = 0.7
const DARK_LUMINANCE = 0.05

const byName: { [string]: DifficultyInfo? } = {}
const byRating: { [number]: DifficultyInfo? } = {}
for index, difficulty in TowersConfig.difficulties do
	const rating = FIRST_RATING + index - 1
	const info: DifficultyInfo = {
		name = difficulty.name,
		rating = rating,
		color = difficulty.color,
		fancyFont = difficulty.fancyFont == true,
		announceGlobally = difficulty.announceGlobally == true,
		announceAllJumpsGlobally = difficulty.announceAllJumpsGlobally == true,
		image = difficulty.image,
		emoji = difficulty.emoji,
	}
	byName[difficulty.name] = info
	byRating[rating] = info
end

const categoryByRating: { [number]: ConfigTypes.DifficultyCategory? } = {}
for _, category in TowersConfig.categories do
	for rating = category.from, category.to do
		categoryByRating[rating] = category
	end
end

const configTowers = TowersConfig.towers

const ATTRIBUTE_NAMES = {
	name = "TowerName",
	difficulty = "Difficulty",
	badgeId = "BadgeID",
	ajBadgeId = "AJBadgeID",
	minimumTime = "MinimumTime",
	towerPoints = "TowerPoints",
	allJumpsPoints = "AllJumpsPoints",
	towerType = "TowerType",
	area = "Area",
	farMessages = "FarMessages",
	warning = "Warning",
}

const function towerFolder(acronym: string): Instance?
	const towers = Workspace:FindFirstChild("Towers")
	return if towers ~= nil then towers:FindFirstChild(acronym) else nil
end

const function numberAttribute(instance: Instance, name: string): number?
	const child = instance:FindFirstChild(name)
	if child ~= nil then
		if child:IsA("NumberValue") then
			return child.Value
		elseif child:IsA("IntValue") then
			return child.Value
		end
	end
	const value = instance:GetAttribute(name)
	return if type(value) == "number" then value else nil
end

const function stringAttribute(instance: Instance, name: string): string?
	const child = instance:FindFirstChild(name)
	if child ~= nil and child:IsA("StringValue") and child.Value ~= "" then
		return child.Value
	end
	const value = instance:GetAttribute(name)
	return if type(value) == "string" and value ~= "" then value else nil
end

const resolvedTowers: { [string]: { value: ConfigTypes.Tower? }? } = {}
const watchedFolders: { [Instance]: RBXScriptConnection? } = {}
local watchingTowers = false

const function forget(acronym: string): ()
	resolvedTowers[acronym] = nil
end

const function watchTowers(): ()
	if watchingTowers then
		return
	end
	const towers = Workspace:FindFirstChild("Towers")
	if towers == nil then
		return
	end
	watchingTowers = true

	const function watchFolder(folder: Instance): ()
		if watchedFolders[folder] ~= nil then
			return
		end
		watchedFolders[folder] = folder.AttributeChanged:Connect(function()
			forget(folder.Name)
		end)
	end

	for _, folder in towers:GetChildren() do
		watchFolder(folder)
	end
	towers.ChildAdded:Connect(function(folder)
		forget(folder.Name)
		watchFolder(folder)
	end)
	towers.ChildRemoved:Connect(function(folder)
		forget(folder.Name)
		const connection = watchedFolders[folder]
		if connection ~= nil then
			connection:Disconnect()
			watchedFolders[folder] = nil
		end
	end)
end

const function resolveFresh(acronym: string): ConfigTypes.Tower?
	const base = configTowers[acronym]
	const folder = towerFolder(acronym)
	if folder == nil then
		return base
	end

	const name = stringAttribute(folder, ATTRIBUTE_NAMES.name)
		or stringAttribute(folder, "ProperName")
	local difficulty = numberAttribute(folder, ATTRIBUTE_NAMES.difficulty)
	if difficulty == nil then
		const named = stringAttribute(folder, ATTRIBUTE_NAMES.difficulty)
		if named ~= nil then
			const known = byName[named]
			difficulty = if known ~= nil then known.rating else nil
		end
	end
	const badgeId = numberAttribute(folder, ATTRIBUTE_NAMES.badgeId)
	const ajBadgeId = numberAttribute(folder, ATTRIBUTE_NAMES.ajBadgeId)
	const minimumTime = numberAttribute(folder, ATTRIBUTE_NAMES.minimumTime)
	const towerPoints = numberAttribute(folder, ATTRIBUTE_NAMES.towerPoints)
	const allJumpsPoints = numberAttribute(folder, ATTRIBUTE_NAMES.allJumpsPoints)
	const towerType = stringAttribute(folder, ATTRIBUTE_NAMES.towerType)
	const area = stringAttribute(folder, ATTRIBUTE_NAMES.area)
	const farMessages = stringAttribute(folder, ATTRIBUTE_NAMES.farMessages)
	const rawWarning = folder:GetAttribute(ATTRIBUTE_NAMES.warning)
	const warning: (string | boolean)? = stringAttribute(folder, ATTRIBUTE_NAMES.warning)
		or (if type(rawWarning) == "boolean" then rawWarning else nil)

	if
		base == nil
		and name == nil
		and difficulty == nil
		and badgeId == nil
		and ajBadgeId == nil
		and minimumTime == nil
		and towerPoints == nil
		and allJumpsPoints == nil
		and towerType == nil
		and area == nil
		and farMessages == nil
		and warning == nil
	then
		return nil
	end

	return {
		name = name or (if base ~= nil then base.name else acronym),
		difficulty = difficulty
			or (if base ~= nil then base.difficulty else DEFAULT_DIFFICULTY.rating),
		area = area or (if base ~= nil then base.area else ""),
		badgeId = badgeId or (if base ~= nil then base.badgeId else nil),
		ajBadgeId = ajBadgeId or (if base ~= nil then base.ajBadgeId else nil),
		minimumTime = minimumTime or (if base ~= nil then base.minimumTime else nil),
		towerPoints = towerPoints or (if base ~= nil then base.towerPoints else nil),
		allJumpsPoints = allJumpsPoints or (if base ~= nil then base.allJumpsPoints else nil),
		type = towerType or (if base ~= nil then base.type else nil),
		noBoosts = if base ~= nil then base.noBoosts else nil,
		extended = if base ~= nil then base.extended else nil,
		farMessages = farMessages or (if base ~= nil then base.farMessages else nil),
		warning = if warning ~= nil then warning elseif base ~= nil then base.warning else nil,
	}
end

const function resolve(acronym: string): ConfigTypes.Tower?
	watchTowers()
	const hit = resolvedTowers[acronym]
	if hit ~= nil then
		return hit.value
	end
	const value = resolveFresh(acronym)
	resolvedTowers[acronym] = { value = value }
	return value
end

const bands = table.clone(TowersConfig.subDifficulties)
table.sort(
	bands,
	function(left: ConfigTypes.SubDifficulty, right: ConfigTypes.SubDifficulty): boolean
		return left.upTo < right.upTo
	end
)

const Difficulty = {}

const function split(value: number): (number, number)
	const rating = math.floor(value)
	return rating, value - rating
end

const function linearChannel(value: number): number
	return if value <= 0.04045 then value / 12.92 else ((value + 0.055) / 1.055) ^ 2.4
end

const function isDark(color: Color3): boolean
	const luminance = 0.2126 * linearChannel(color.R)
		+ 0.7152 * linearChannel(color.G)
		+ 0.0722 * linearChannel(color.B)
	return luminance < DARK_LUMINANCE
end

const function outlineOf(color: Color3): Color3
	return if isDark(color)
		then color:Lerp(Color3.new(1, 1, 1), OUTLINE_LIGHTEN)
		else color:Lerp(Color3.new(), OUTLINE_DARKEN)
end

const function richColor(color: Color3, text: string): string
	const font = `<font color="#{color:ToHex()}">{text}</font>`
	if not isDark(color) then
		return font
	end
	return `<stroke color="#{outlineOf(color):ToHex()}" thickness="1">{font}</stroke>`
end

const function getSubDifficulty(value: number): (string, Color3)
	const _, decimal = split(value)
	for _, band in bands do
		if decimal <= band.upTo + EDGE then
			return band.name, band.color
		end
	end

	const highest = bands[#bands]
	if highest == nil then
		return "Unknown", Color3.new(1, 1, 1)
	end
	return highest.name, highest.color
end

function Difficulty.ratingRange(): (number, number)
	return FIRST_RATING, LAST_RATING
end

function Difficulty.getInfo(name: string): DifficultyInfo
	return byName[name] or DEFAULT_DIFFICULTY
end

function Difficulty.getNameByRating(rating: number): string
	const info = byRating[rating]
	return if info == nil then "" else info.name
end

function Difficulty.getName(value: number): string
	const rating = split(value)
	return Difficulty.getNameByRating(rating)
end

function Difficulty.getTower(acronym: string): ConfigTypes.Tower?
	return resolve(acronym)
end

function Difficulty.isCatalogued(acronym: string): boolean
	return configTowers[acronym] ~= nil
end

function Difficulty.allTowers(): { [string]: ConfigTypes.Tower }
	const found: { [string]: ConfigTypes.Tower } = {}
	for acronym in configTowers do
		const tower = resolve(acronym)
		if tower ~= nil then
			found[acronym] = tower
		end
	end
	return found
end

function Difficulty.towersInArea(areaId: string): { [string]: ConfigTypes.Tower }
	const found: { [string]: ConfigTypes.Tower } = {}

	for acronym, tower in configTowers do
		if tower.area ~= areaId then
			continue
		end
		const resolved = resolve(acronym)
		if resolved ~= nil then
			found[acronym] = resolved
		end
	end

	return found
end

function Difficulty.getTowerType(tower: ConfigTypes.Tower?): ConfigTypes.TowerType?
	if tower ~= nil and tower.type ~= nil then
		const named = TowersConfig.types[tower.type]
		if named ~= nil then
			return named
		end
		warn(`Config > Towers uses the unknown tower type "{tower.type}".`)
	end
	return TowersConfig.types[TowersConfig.defaultType]
end

function Difficulty.getCategory(rating: number): ConfigTypes.DifficultyCategory?
	return categoryByRating[rating]
end

function Difficulty.isRush(acronym: string): boolean
	return TowersConfig.rushes[acronym] ~= nil
end

function Difficulty.getColors(name: string): (Color3, Color3)
	const color = Difficulty.getInfo(name).color
	return color, outlineOf(color)
end

function Difficulty.shadeOf(color: Color3): Color3
	return color:Lerp(Color3.new(), OUTLINE_DARKEN)
end

function Difficulty.getPlainText(value: number): string
	const subName = getSubDifficulty(value)
	const difficultyName = Difficulty.getName(value)
	return `{subName} {difficultyName} [{string.format("%.2f", value)}]`
end

function Difficulty.getRichText(value: number): string
	const rating = split(value)
	const difficultyName = Difficulty.getNameByRating(rating)
	const subName, subColor = getSubDifficulty(value)
	const difficultyColor = Difficulty.getInfo(difficultyName).color
	const ratingDisplay = "[" .. tostring(value) .. "]"

	return table.concat({
		richColor(subColor, subName),
		richColor(difficultyColor, difficultyName),
		richColor(subColor, ratingDisplay),
	}, " ")
end

function Difficulty.getTowerColors(acronym: string): (Color3, Color3)
	const tower = resolve(acronym)
	if tower ~= nil then
		const difficultyName = Difficulty.getName(tower.difficulty)
		if difficultyName ~= "" then
			return Difficulty.getColors(difficultyName)
		end
	end
	return Color3.new(1, 1, 1), Color3.new(0.35, 0.35, 0.35)
end

return Difficulty
