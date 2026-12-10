const AssetService = game:GetService("AssetService")

const AdminConfig = require("@Config/Admin")
const ChatConfig = require("@Config/Chat")
const ConfigTypes = require("@Shared/ConfigTypes")
const CosmeticUnlocks = require("@Server/Cosmetics/CosmeticUnlocks")
const Difficulty = require("@Shared/Towers/Difficulty")
const EconomyConfig = require("@Config/Economy")
const EconomyFeatures = require("@Shared/Shop/EconomyFeatures")
const EloProfile = require("@Shared/Accounts/EloProfile")
const FarMessages = require("@Server/Towers/FarMessages")
const GamePassesConfig = require("@Config/GamePasses")
const KitVersion = require("@Shared/KitVersion")
const MessagesConfig = require("@Config/Messages")
const ModifierRules = require("@Shared/Modifiers/ModifierRules")
const ModifiersConfig = require("@Config/Modifiers")
const ProjectConfig = require("@Config/Project")
const SavedRunSlots = require("@Shared/SavedRuns/SavedRunSlots")
const SettingsConfig = require("@Config/Settings")
const TimesStore = require("@Server/Leaderboards/TimesStore")
const TowersConfig = require("@Config/Towers")
const VisualsConfig = require("@Config/Visuals")
const WorldsConfig = require("@Config/Worlds")

type CosmeticCategory = ConfigTypes.CosmeticCategory

const MAX_PLACE_PAGES = 10

const MESSAGE_GROUPS = {
	"loading",
	"ringSelect",
	"dataKicks",
	"allJumpsLeaderstat",
	"wins",
	"rewards",
	"personalBests",
	"leaderboards",
	"modifiers",
	"savedRuns",
	"towerWarning",
	"teleports",
	"friends",
	"personalServers",
	"lagFree",
	"durations",
	"towers",
	"antiCheat",
	"locks",
	"teleportMenu",
	"shop",
	"cosmetics",
	"completions",
	"discordPresence",
	"spectate",
	"checkpoints",
	"settingsMenu",
	"editLayout",
	"shopRotation",
	"gifts",
	"shutdown",
	"shutdownKick",
	"kickedByAdmin",
	"commands",
}

const RENAMED_SETTINGS = {
	{ from = "resetOnDeath", to = "restartOnDeath" },
}

const ConfigChecks = {}
local started = false

const difficultyNames: { [string]: boolean? } = {}
for _, difficulty in TowersConfig.difficulties do
	difficultyNames[difficulty.name] = true
end

const areaIds: { [string]: boolean? } = {}
for _, world in WorldsConfig.worlds do
	for _, area in world.areas do
		areaIds[area.id] = true
	end
end

const function isTower(acronym: string): boolean
	return TowersConfig.towers[acronym] ~= nil
end

const function checkVersion(problems: { string }): ()
	-- Nil in a Config from before the field existed, whatever the type says.
	const written: number? = ProjectConfig.configVersion
	if written == KitVersion.config then
		return
	end
	table.insert(
		problems,
		`Config was written for configVersion {written or "none"}, and this release of Ascent `
			.. `({KitVersion.version}) reads configVersion {KitVersion.config}. Follow the steps `
			.. "for each release in between on the guide's Updating Ascent page, then set "
			.. `Config > Project configVersion to {KitVersion.config}.`
	)
end

const function checkMessages(problems: { string }): ()
	const messages = (MessagesConfig :: unknown) :: { [string]: unknown }
	const missing: { string } = {}
	for _, group in MESSAGE_GROUPS do
		if messages[group] == nil then
			table.insert(missing, group)
		end
	end
	if #missing > 0 then
		table.insert(
			problems,
			`Config > Messages has no {table.concat(missing, ", ")}. It is from an older release: `
				.. "copy those in from this release's Messages, or players see an error in their place."
		)
	end
end

const function checkProject(problems: { string }): ()
	if ProjectConfig.dataStoreKey == ProjectConfig.dataStoreKeyStudio then
		table.insert(
			problems,
			"Config > Project uses the same name for dataStoreKey and dataStoreKeyStudio, so "
				.. 'testing in Studio with dataStoreStudioMode = "Live" writes to real players\' saves.'
		)
	end
end

const function checkSettings(problems: { string }): ()
	const settings = (SettingsConfig :: unknown) :: { [string]: unknown }
	for _, rename in RENAMED_SETTINGS do
		if settings[rename.from] ~= nil and settings[rename.to] == nil then
			table.insert(
				problems,
				`Config > Settings has {rename.from}, which is now called {rename.to}. Rename it, or `
					.. "new players start with the kit's default instead."
			)
		end
	end
end

const function checkTowers(problems: { string }): ()
	const first, last = Difficulty.ratingRange()
	const firstRating = TowersConfig.firstRating
	if
		firstRating ~= nil
		and (not math.isfinite(firstRating) or firstRating ~= math.floor(firstRating))
	then
		table.insert(
			problems,
			`Config > Towers: firstRating is {firstRating}, and has to be a whole number. `
				.. `Ratings start from {first} instead.`
		)
	end

	for acronym, tower in TowersConfig.towers do
		const longest = TimesStore.longestName("Tower")
		if TowersConfig.rushes[acronym] == nil and #acronym > longest then
			table.insert(
				problems,
				`Config > Towers: towers.{acronym} is longer than the {longest} characters a `
					.. "fastest-times board can be named after, so its times are not ranked."
			)
		end
		if not areaIds[tower.area] then
			table.insert(
				problems,
				`Config > Towers: towers.{acronym}.area is "{tower.area}", and no Area in Config > Worlds `
					.. "has that id. It is left off the chart and counts toward no unlock."
			)
		end
		const rating = math.floor(tower.difficulty)
		if rating < first or rating > last then
			table.insert(
				problems,
				`Config > Towers: towers.{acronym}.difficulty is {tower.difficulty}, and ratings run from `
					.. `{first} to {last}, one per entry in difficulties. It shows with no difficulty name.`
			)
		end
	end

	for rushName, rush in TowersConfig.rushes do
		const longest = TimesStore.longestName("Rush")
		if #rushName > longest then
			table.insert(
				problems,
				`Config > Towers: rushes.{rushName} is longer than the {longest} characters a `
					.. "fastest-times board can be named after, so its times are not ranked."
			)
		end
		const rushTower = TowersConfig.towers[rushName]
		if rushTower == nil then
			table.insert(
				problems,
				`Config > Towers: rushes.{rushName} has no entry of its own in towers, which is where `
					.. "its name, difficulty and badge come from. Finishing it awards nothing."
			)
		end
		for _, acronym in rush.towers do
			const tower = TowersConfig.towers[acronym]
			if tower == nil then
				table.insert(
					problems,
					`Config > Towers: rushes.{rushName} lists {acronym}, which is not in towers.`
				)
			elseif rushTower ~= nil and tower.area ~= rushTower.area then
				table.insert(
					problems,
					`Config > Towers: rushes.{rushName} includes {acronym} from Area "{tower.area}", `
						.. `and the rush itself is in "{rushTower.area}". A rush runs in one place, so every `
						.. "tower in it has to stand in the same Area."
				)
			end
		end
	end

	const bandOf: { [number]: string } = {}
	for _, category in TowersConfig.categories do
		if category.from > category.to or category.from < first or category.to > last then
			table.insert(
				problems,
				`Config > Towers: the "{category.name}" category runs from {category.from} to `
					.. `{category.to}, and ratings run from {first} to {last}.`
			)
		end
		for rating = math.max(category.from, first), math.min(category.to, last) do
			const other = bandOf[rating]
			if other ~= nil then
				table.insert(
					problems,
					`Config > Towers: rating {rating} is in both the "{other}" and "{category.name}" `
						.. "categories. The first one listed wins."
				)
			else
				bandOf[rating] = category.name
			end
		end
	end
end

const function checkRequirements(problems: { string }): ()
	for _, world in WorldsConfig.worlds do
		for _, area in world.areas do
			const requirements = area.requirements
			if requirements == nil then
				continue
			end
			const where = `Config > Worlds: {world.id} > {area.id}`
			if requirements.elo ~= nil and not EloProfile.isEnabled() then
				table.insert(
					problems,
					`{where} needs {requirements.elo} Elo, and Elo is off in Config > Elo, so it doesn't `
						.. "ask for it."
				)
			end
			for _, acronym in requirements.requiredTowers or {} do
				if not isTower(acronym) then
					table.insert(
						problems,
						`{where} requires {acronym}, which is not in Config > Towers, so the Area can `
							.. "never be opened."
					)
				end
			end
			for name in requirements.difficulties or {} do
				if not difficultyNames[name] then
					table.insert(
						problems,
						`{where} requires the difficulty "{name}", which Config > Towers does not have, so `
							.. "the Area can never be opened."
					)
				end
			end
		end
	end
end

const function checkGoalBadges(problems: { string }): ()
	for index, badge in TowersConfig.goalBadges or {} do
		const where = `Config > Towers: goal badge {index}`
		if badge.id <= 0 then
			table.insert(problems, `{where} has no badge id, so it is never given.`)
			continue
		end
		if
			badge.towerCompletions == nil
			and badge.difficulties == nil
			and badge.requiredTowers == nil
			and badge.completedAreas == nil
			and badge.elo == nil
			and badge.sessionMinutes == nil
		then
			table.insert(problems, `{where} ({badge.id}) has no goal, so it is never given.`)
		end
		if badge.elo ~= nil and not EloProfile.isEnabled() then
			table.insert(
				problems,
				`{where} ({badge.id}) needs {badge.elo} Elo, and Elo is off in Config > Elo, so it `
					.. "doesn't ask for it, and a badge that needs only Elo is never given."
			)
		end
		for _, areaId in badge.completedAreas or {} do
			if not areaIds[areaId] then
				table.insert(
					problems,
					`{where} ({badge.id}) needs every tower in "{areaId}", which Config > Worlds does `
						.. "not have, so the badge is never given."
				)
			end
		end
		for _, acronym in badge.requiredTowers or {} do
			if not isTower(acronym) then
				table.insert(
					problems,
					`{where} ({badge.id}) requires {acronym}, which is not in Config > Towers, so `
						.. "the badge is never given."
				)
			end
		end
		for name in badge.difficulties or {} do
			if not difficultyNames[name] then
				table.insert(
					problems,
					`{where} ({badge.id}) requires the difficulty "{name}", which Config > Towers does `
						.. "not have, so the badge is never given."
				)
			end
		end
	end
end

const function checkCosmeticRules(problems: { string }, category: CosmeticCategory): ()
	if not EconomyFeatures.cosmeticCategoryEnabled(category) then
		return
	end
	for cosmeticId, item in CosmeticUnlocks.getCategoryItems(category) do
		for _, rule in item.unlocks do
			if rule.type == "Tower" and not isTower(rule.tower) then
				table.insert(
					problems,
					`Cosmetic {category}.{cosmeticId} unlocks by beating {rule.tower}, which is not in `
						.. "Config > Towers, so nobody can earn it that way."
				)
			elseif rule.type == "Difficulty" and not difficultyNames[rule.difficulty] then
				table.insert(
					problems,
					`Cosmetic {category}.{cosmeticId} unlocks with the difficulty "{rule.difficulty}", `
						.. "which Config > Towers does not have."
				)
			end
		end
	end
end

const function checkEconomy(problems: { string }): ()
	for name in EconomyConfig.tickets.rewards do
		if not difficultyNames[name] then
			table.insert(
				problems,
				`Config > Economy: tickets.rewards names "{name}", which is not a difficulty in Config > `
					.. "Towers. A difficulty that was renamed pays nothing until this is renamed too."
			)
		end
	end
	if EconomyFeatures.ticketsEnabled() then
		for name in difficultyNames do
			if EconomyConfig.tickets.rewards[name] == nil then
				table.insert(
					problems,
					`Config > Economy: tickets.rewards has nothing for "{name}", so its towers pay no `
						.. "tickets. Write 0 if that is what you mean."
				)
			end
		end
	end
	for acronym in EconomyConfig.tickets.perTower do
		if not isTower(acronym) then
			table.insert(
				problems,
				`Config > Economy: tickets.perTower.{acronym} is not a tower in Config > Towers.`
			)
		end
	end

	checkCosmeticRules(problems, "Trails")
	checkCosmeticRules(problems, "Auras")
end

const function checkModifiers(problems: { string }): ()
	if not ModifiersConfig.enabled then
		return
	end
	const seen: { [string]: boolean } = {}
	for index, modifier in ModifiersConfig.list do
		const key = modifier.key
		if not ModifierRules.usableKey(key) then
			table.insert(
				problems,
				`Config > Modifiers: modifier {index} has the key "{key}". A key is 1 to `
					.. `{ModifierRules.MAX_KEY_LENGTH} characters with no commas, or it is never `
					.. `offered.`
			)
		elseif seen[key] then
			table.insert(
				problems,
				`Config > Modifiers lists "{key}" twice. Only the first one is offered.`
			)
		end
		seen[key] = true
		const effect = modifier.effect
		if effect ~= nil and table.find(ModifierRules.EFFECTS, effect) == nil then
			table.insert(
				problems,
				`Config > Modifiers: "{key}" has effect = "{effect}", which is not one of the `
					.. `kit's, so it runs nothing. Leave effect out for a modifier of your own.`
			)
		end
		if modifier.tickets ~= nil and modifier.tickets < 0 then
			table.insert(
				problems,
				`Config > Modifiers: "{key}" has tickets = {modifier.tickets}, which pays as 0.`
			)
		end
	end
	for _, name in { "tickets", "elo" } do
		const limits = if name == "tickets" then ModifiersConfig.tickets else ModifiersConfig.elo
		if limits.min > limits.max then
			table.insert(
				problems,
				`Config > Modifiers.{name} has min {limits.min} above max {limits.max}, so every `
					.. `set gets {limits.min}.`
			)
		end
	end
end

const function checkSavedRuns(problems: { string }): ()
	const config = ProjectConfig.savedRuns
	if config == nil or config.enabled == false then
		return
	end
	const count = #config.slots
	if count > SavedRunSlots.MAX_SLOTS then
		table.insert(
			problems,
			`Config > Project.savedRuns lists {count} slots, and a save holds `
				.. `{SavedRunSlots.MAX_SLOTS}. The ones past that are never offered.`
		)
	end
	for index, slot in config.slots do
		const passName = slot.gamePass
		if passName ~= nil and GamePassesConfig[passName] == nil then
			table.insert(
				problems,
				`Config > Project.savedRuns: slot {index} needs the pass "{passName}", which `
					.. "Config > GamePasses does not have, so it is never offered."
			)
		end
	end
	const checkpoints = config.maxCheckpoints
	if checkpoints < 1 or checkpoints > SavedRunSlots.MAX_CHECKPOINTS then
		table.insert(
			problems,
			`Config > Project.savedRuns.maxCheckpoints is {checkpoints}. A slot keeps 1 to `
				.. `{SavedRunSlots.MAX_CHECKPOINTS}, so it is held to that.`
		)
	end
	if config.autoSaveInterval < SavedRunSlots.MIN_AUTOSAVE_INTERVAL then
		table.insert(
			problems,
			`Config > Project.savedRuns.autoSaveInterval is {config.autoSaveInterval}, and an `
				.. `autosave is a write to the player's save, so it waits `
				.. `{SavedRunSlots.MIN_AUTOSAVE_INTERVAL} seconds instead.`
		)
	end
	if not ProjectConfig.allJumpsEnabled then
		table.insert(
			problems,
			"Config > Project.savedRuns is on, and allJumpsEnabled is off, so there are no runs "
				.. "to save. Saved runs are off too."
		)
	end
end

const function checkGamePasses(problems: { string }): ()
	const free = EconomyFeatures.personalServersFree()
	for passName, pass in GamePassesConfig do
		if
			pass.disabled ~= true
			and pass.id <= 0
			and not (free and pass.kind == "PersonalServers")
		then
			table.insert(
				problems,
				`Config > GamePasses: {passName} has no id yet, so it is off. Put in the pass's ID `
					.. "from the Creator Dashboard, or set disabled = true if your game does not sell it."
			)
		end
	end
	const sold = EconomyFeatures.personalServersPass()
	if free and sold ~= nil then
		table.insert(
			problems,
			`Config > Worlds.personalServers.free is on, so the {sold} pass in Config > GamePasses `
				.. "is never needed. Set its id to 0, or turn free off."
		)
	end
end

const function checkAdmin(problems: { string }): ()
	if AdminConfig.roles == nil then
		table.insert(
			problems,
			"Config > Admin has no roles, so everyone in userIds can use every command. "
				.. "Copy roles, permissions and commands in from this release's Config > Admin."
		)
		return
	end
	if AdminConfig.userIds ~= nil and #AdminConfig.userIds > 0 then
		table.insert(
			problems,
			"Config > Admin.userIds is the form from before roles, and gives every command. "
				.. "Move those IDs into a role's userIds and delete it."
		)
	end

	const names: { [string]: boolean } = {}
	local ranked = false
	for index, role in AdminConfig.roles do
		if role.name == "" or names[role.name] then
			table.insert(problems, `Config > Admin.roles: role {index} needs a name of its own.`)
		end
		names[role.name] = true
		const rank = role.groupRank
		if rank ~= nil then
			ranked = true
			if rank < 1 or rank > 255 or rank % 1 ~= 0 then
				table.insert(
					problems,
					`Config > Admin.roles: {role.name}'s groupRank must be a whole rank from 1 to 255.`
				)
			end
		end
	end
	if #AdminConfig.roles == 0 then
		table.insert(
			problems,
			"Config > Admin.roles is empty, so only the game's owner has the console."
		)
	end
	if ranked and AdminConfig.groupId == 0 and game.CreatorType ~= Enum.CreatorType.Group then
		table.insert(
			problems,
			"Config > Admin: roles have a groupRank, but this game is not owned by a group. "
				.. "Put your group's ID in groupId."
		)
	end

	for group, role in AdminConfig.permissions do
		if not names[role] then
			table.insert(
				problems,
				`Config > Admin.permissions: {group} names the role "{role}", which is not in roles.`
			)
		end
	end
	for command, role in AdminConfig.commands do
		if not names[role] then
			table.insert(
				problems,
				`Config > Admin.commands: {command} names the role "{role}", which is not in roles.`
			)
		end
	end
end

const function report(problems: { string }, one: string, many: string): ()
	const count = #problems
	if count == 0 then
		return
	end
	table.sort(problems)
	warn(`Ascent Config: {count} {if count == 1 then one else many}. The game still runs.`)
	for _, problem in problems do
		warn(`  - {problem}`)
	end
end

const function checkFarMessages(problems: { string }): ()
	const config = ChatConfig.farMessages
	if config == nil then
		return
	end
	for _, problem in FarMessages.problems(config) do
		table.insert(problems, problem)
	end
end

const function checkVisuals(problems: { string }): ()
	const menu = VisualsConfig.menu
	const stale: { string } = {}
	if menu ~= nil then
		table.insert(stale, "menu")
	end
	if VisualsConfig.shopBuyButton ~= nil then
		table.insert(stale, "shopBuyButton")
	end
	if #stale > 0 then
		table.insert(
			problems,
			`Config > Visuals still sets {table.concat(stale, ", ")}, which nothing reads. `
				.. "Its colours are in ReplicatedStorage > Design > TokenSheet now: set yours there, "
				.. "then delete these lines."
		)
	end
	const editor = VisualsConfig.layoutEditor
	if editor ~= nil and (editor.panel ~= nil or editor.text ~= nil) then
		table.insert(
			problems,
			"Config > Visuals.layoutEditor still sets panel or text, which nothing reads: the "
				.. "Edit UI Layout bar is HUD > EditLayoutBar, drawn by the stylesheet. "
				.. "Delete those two lines."
		)
	end
end

const function checkPlaceIdsAsync(): ()
	if game.GameId == 0 then
		return
	end
	const ok, pages = pcall(function()
		return AssetService:GetGamePlacesAsync() :: Pages
	end)
	if not ok then
		return
	end

	const inExperience: { [number]: boolean } = {}
	for _ = 1, MAX_PLACE_PAGES do
		for _, place in pages:GetCurrentPage() do
			inExperience[place.PlaceId] = true
		end
		if pages.IsFinished then
			break
		end
		const advanced = pcall(function()
			pages:AdvanceToNextPageAsync()
		end)
		if not advanced then
			return
		end
	end

	const problems: { string } = {}
	const function check(placeId: number, where: string): ()
		if placeId > 0 and not inExperience[placeId] then
			table.insert(
				problems,
				`{where} is {placeId}, which is not a place in this experience. Put in the ID of your `
					.. "own place, or teleports there fail."
			)
		end
	end
	check(WorldsConfig.hubPlaceId, "Config > Worlds: hubPlaceId")
	for _, world in WorldsConfig.worlds do
		for _, area in world.areas do
			if area.disabled ~= true then
				check(area.placeId, `Config > Worlds: {world.id} > {area.id} placeId`)
			end
		end
	end
	report(problems, "place ID is not in this experience", "place IDs are not in this experience")
end

function ConfigChecks.start(): ()
	if started then
		return
	end
	started = true

	const problems: { string } = {}
	checkVersion(problems)
	checkMessages(problems)
	checkProject(problems)
	checkSettings(problems)
	checkTowers(problems)
	checkRequirements(problems)
	checkGoalBadges(problems)
	checkEconomy(problems)
	checkGamePasses(problems)
	checkSavedRuns(problems)
	checkModifiers(problems)
	checkAdmin(problems)
	checkFarMessages(problems)
	checkVisuals(problems)
	report(problems, "setting needs a look", "settings need a look")

	task.spawn(checkPlaceIdsAsync)
end

return ConfigChecks
