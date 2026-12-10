const SoundService = game:GetService("SoundService")
const Teams = game:GetService("Teams")
const TextChatService = game:GetService("TextChatService")
const Workspace = game:GetService("Workspace")

const ConfigModules = require("@Plugin/ConfigModules")
const CosmeticModel = require("@Plugin/CosmeticModel")
const ItemAssets = require("@Plugin/ItemAssets")
const ItemConfig = require("@Plugin/ItemConfig")
const NumberInput = require("@Plugin/NumberInput")
const PlaceConfig = require("@Plugin/PlaceConfig")
const PlaceModel = require("@Plugin/PlaceModel")
const SignModel = require("@Plugin/SignModel")
const TowerActions = require("@Plugin/TowerActions")
const TowerConfig = require("@Plugin/TowerConfig")
const TowerModel = require("@Plugin/TowerModel")
const UiModel = require("@Plugin/UiModel")
const Viewport = require("@Plugin/Viewport")

export type NumberAsk = {
	label: string?,
	placeholder: string?,
	rules: NumberInput.Rules,
	apply: (number?) -> (),
}

export type ChoiceAsk = {
	items: { string },
	labels: { [string]: string }?,
	apply: (string?) -> (),
}

export type Problem = {
	severity: "error" | "warning",
	title: string,
	detail: string,
	fixLabel: string?,
	fix: (() -> ())?,
	fixAsync: (() -> (boolean, string))?,
	show: { Instance }?,
	showLabel: string?,
	open: string?,
	section: string?,
	number: NumberAsk?,
	choice: ChoiceAsk?,
}

const CHECKPOINT_REACH = 50

const COST: { [UiModel.Cost]: string } = {
	stops = "Nothing on screen works without it.",
	errors = "The menu can't finish loading, so the loading screen stays up.",
	menu = "That menu is switched off until it's back.",
	breaks = "Only this part stops working.",
}

const Validate = {}

function Validate.report(problems: { Problem }, problem: Problem): ()
	table.insert(problems, problem)
end

const function listed(names: { string }): string
	if #names <= 1 then
		return names[1] or ""
	end
	return `{table.concat(names, ", ", 1, #names - 1)} and {names[#names]}`
end

const function itOrThem(count: number): string
	return if count == 1 then "it" else "them"
end

const function isOrAre(count: number): string
	return if count == 1 then "is" else "are"
end

const function missingSpawn(info: TowerModel.TowerInfo, problems: { Problem }): ()
	if info.spawn ~= nil then
		return
	end
	Validate.report(problems, {
		severity = "error",
		title = "No spawn",
		detail = "Players can't enter this tower. It needs a part called Spawn where they start.",
		fixLabel = "Add spawn",
		fix = function()
			const centre, size = TowerModel.bounds(info.instance)
			const spawn = TowerModel.makeSpawn(
				Vector3.new(centre.X, centre.Y - size.Y / 2 + 3, centre.Z),
				info.instance
			)
			Viewport.show({ spawn })
		end,
	})
end

const function winpadNaming(info: TowerModel.TowerInfo, problems: { Problem }): ()
	const nearMisses: { BasePart } = {}
	for _, descendant in info.instance:GetDescendants() do
		if
			descendant:IsA("BasePart")
			and descendant.Name ~= TowerModel.WINPAD_NAME
			and string.lower(descendant.Name) == string.lower(TowerModel.WINPAD_NAME)
		then
			table.insert(nearMisses, descendant)
		end
	end

	if #nearMisses > 0 then
		Validate.report(problems, {
			severity = "error",
			title = `Winpad called "{nearMisses[1].Name}"`,
			detail = "It has to be called WinPad, with a capital P, or the tower can't be finished.",
			fixLabel = "Rename to WinPad",
			fix = function()
				for _, part in nearMisses do
					part.Name = TowerModel.WINPAD_NAME
				end
			end,
		})
		return
	end

	if #info.winpads == 0 then
		Validate.report(problems, {
			severity = "error",
			title = "No winpad",
			detail = "There's nothing to touch to finish the tower.",
			fixLabel = "Add winpad",
			fix = function()
				const centre, size = TowerModel.bounds(info.instance)
				const winpad = TowerModel.makeWinpad(
					Vector3.new(centre.X, centre.Y + size.Y / 2 + 2, centre.Z),
					info.instance
				)
				Viewport.show({ winpad })
			end,
		})
	end
end

const function checkpointGaps(info: TowerModel.TowerInfo, problems: { Problem }): ()
	const numbers = info.checkpointNumbers
	if #numbers == 0 then
		return
	end

	const missing: { string } = {}
	for index = 1, numbers[#numbers] do
		if table.find(numbers, index) == nil then
			table.insert(missing, tostring(index))
		end
	end

	if #missing > 0 then
		Validate.report(problems, {
			severity = "error",
			title = "Checkpoints skip a number",
			detail = `{listed(missing)} {isOrAre(#missing)} missing. The tower stops loading `
				.. "checkpoints at the first gap.",
			fixLabel = "Renumber by height",
			fix = function()
				Validate.renumberCheckpoints(info)
			end,
		})
	end
end

const function duplicateCheckpoints(info: TowerModel.TowerInfo, problems: { Problem }): ()
	const duplicates = info.duplicateCheckpoints
	if #duplicates == 0 then
		return
	end
	const names: { string } = {}
	for _, number in duplicates do
		table.insert(names, tostring(number))
	end
	Validate.report(problems, {
		severity = "error",
		title = "Two checkpoints share a number",
		detail = `{listed(names)} {isOrAre(#names)} used more than once, so the tower stops `
			.. "loading checkpoints there.",
		fixLabel = "Renumber by height",
		fix = function()
			Validate.renumberCheckpoints(info)
		end,
	})
end

const function strayCheckpoints(info: TowerModel.TowerInfo, problems: { Problem }): ()
	const strays = info.strayCheckpoints
	if #strays == 0 then
		return
	end
	const first = strays[1]
	Validate.report(problems, {
		severity = "error",
		title = "Something in the checkpoints isn't a checkpoint",
		detail = `"{first.Name}" is a {first.ClassName}. The checkpoints folder should only hold `
			.. "parts named 1, 2, 3 and so on.",
		show = strays,
		showLabel = `Select {itOrThem(#strays)}`,
	})
end

const function checkpointsOutsideTower(info: TowerModel.TowerInfo, problems: { Problem }): ()
	const folder = info.editableCheckpoints
	if folder == nil or info.instance:FindFirstChildWhichIsA("BasePart", true) == nil then
		return
	end
	-- Shown checkpoints sit inside the tower, and must not stretch it to reach themselves.
	const shownFolder = if info.checkpointsShown then info.workspaceCheckpoints else nil
	const centre, size = TowerModel.bounds(info.instance, shownFolder)
	const low, high = centre - size / 2, centre + size / 2
	const far: { BasePart } = {}
	for _, checkpoint in folder:GetChildren() do
		if tonumber(checkpoint.Name) == nil or not checkpoint:IsA("BasePart") then
			continue
		end
		const position = checkpoint.Position
		if (position - position:Max(low):Min(high)).Magnitude > CHECKPOINT_REACH then
			table.insert(far, checkpoint)
		end
	end
	if #far == 0 then
		return
	end

	table.sort(far, function(a: BasePart, b: BasePart): boolean
		return (tonumber(a.Name) or 0) < (tonumber(b.Name) or 0)
	end)
	const names: { string } = {}
	const shown: { Instance } = {}
	for _, part in far do
		table.insert(names, part.Name)
		table.insert(shown, part)
	end

	const problem: Problem = {
		severity = "error",
		title = if #far == 1
			then `Checkpoint {names[1]} is far from the tower`
			else `Checkpoints {listed(names)} are far from the tower`,
		detail = `{if #far == 1 then "It's" else "They're"} more than {CHECKPOINT_REACH} studs `
			.. `outside the tower, so nobody can reach {itOrThem(#far)} and every win is refused. `
			.. "Drag it onto the route.",
	}
	if info.checkpointsShown then
		problem.show = shown
		problem.showLabel = "Show me"
	else
		problem.fixLabel = "Show me"
		problem.fix = function()
			if TowerModel.showCheckpoints(info.instance) ~= nil then
				Viewport.show(shown)
			end
		end
	end
	Validate.report(problems, problem)
end

const function checkpointsInWorkspace(info: TowerModel.TowerInfo, problems: { Problem }): ()
	const stranded = info.workspaceCheckpoints
	if stranded == nil then
		return
	end

	if info.checkpointsShown then
		Validate.report(problems, {
			severity = "warning",
			title = "Checkpoints are out for editing",
			detail = "They're in the tower so you can see them. Put them back before you publish, "
				.. "or the tower loads without them.",
			fixLabel = "Put back",
			fix = function()
				TowerModel.putBackCheckpoints(stranded)
			end,
		})
		return
	end

	if info.checkpointFolder == nil then
		Validate.report(problems, {
			severity = "error",
			title = "Checkpoints are in the wrong place",
			detail = `The "{stranded.Name}" folder is inside the tower. The game only reads `
				.. "checkpoints from ServerStorage > TowerCheckpoints.",
			fixLabel = "Move to ServerStorage",
			fix = function()
				const root = TowerModel.checkpointRoot(true)
				if root == nil or root:FindFirstChild(info.acronym) ~= nil then
					return
				end
				stranded.Name = info.acronym
				stranded.Parent = root
			end,
		})
		return
	end

	Validate.report(problems, {
		severity = "warning",
		title = "Two sets of checkpoints",
		detail = "One set is inside the tower and one is in ServerStorage. The game uses the "
			.. "ServerStorage set, so delete the other.",
		show = { stranded },
		showLabel = "Select the extra set",
	})
end

const function noCheckpoints(info: TowerModel.TowerInfo, problems: { Problem }): ()
	if #info.checkpointNumbers > 0 or info.workspaceCheckpoints ~= nil then
		return
	end
	Validate.report(problems, {
		severity = "warning",
		title = "No checkpoints",
		detail = "Without them, anyone who reaches the winpad wins, even by flying there.",
		fixLabel = "Add one where I'm looking",
		fix = function()
			TowerActions.addCheckpoint(info)
		end,
		section = "checkpoints",
	})
end

const function minimumTime(info: TowerModel.TowerInfo, problems: { Problem }): ()
	if info.minimumTime ~= nil and info.minimumTime > 0 then
		return
	end
	Validate.report(problems, {
		severity = "warning",
		title = "No minimum time",
		detail = "Any win counts, however fast. Set it a bit under the fastest real run.",
		number = {
			label = "seconds",
			placeholder = "60",
			rules = { min = 0 },
			apply = function(value)
				TowerModel.setValue(info.instance, "MinimumTime", value)
			end,
		},
	})
end

const function areaChoice(info: TowerModel.TowerInfo): ChoiceAsk
	const items, labels = PlaceConfig.areaChoices()
	return {
		items = items,
		labels = labels,
		apply = function(picked)
			TowerModel.setValue(info.instance, "Area", picked)
		end,
	}
end

function Validate.ratingOf(info: TowerModel.TowerInfo): number?
	if info.difficulty ~= nil then
		return info.difficulty
	end
	const named = info.difficultyName
	if named == nil then
		return nil
	end
	for _, difficulty in TowerConfig.difficultyNames() do
		if difficulty.name == named then
			return difficulty.rating
		end
	end
	return nil
end

const function uncatalogued(info: TowerModel.TowerInfo, problems: { Problem }): ()
	if TowerConfig.hasTower(info.acronym) then
		return
	end

	const rating = Validate.ratingOf(info)
	if rating == nil then
		const named = info.difficultyName
		Validate.report(problems, {
			severity = "warning",
			title = if named ~= nil then `No difficulty called "{named}"` else "No difficulty",
			detail = if named ~= nil
				then "Config > Towers has no difficulty by that name. Type a number instead."
				else "It shows as Unknown on the Completions chart.",
			number = {
				placeholder = "5.33",
				rules = { min = TowerConfig.firstRating() },
				apply = function(value)
					TowerModel.setValue(info.instance, "Difficulty", value)
				end,
			},
		})
	end

	if info.area == nil then
		Validate.report(problems, {
			severity = "warning",
			title = "No Area",
			detail = "The Completions chart doesn't know where to put this tower.",
			choice = areaChoice(info),
		})
	end

	const here = PlaceConfig.currentArea()
	const area = info.area or (if here ~= nil then here.id else nil)
	if rating == nil or area == nil then
		Validate.report(problems, {
			severity = "warning",
			title = "Not in Config > Towers",
			detail = "Your other places don't know this tower exists. Set its difficulty and "
				.. "Area, then add it.",
		})
		return
	end

	const line = TowerConfig.entryLine(info.acronym, {
		name = info.towerName or info.acronym,
		difficulty = rating,
		area = area,
		badgeId = info.badgeId,
		type = info.towerType,
	})
	Validate.report(problems, {
		severity = "warning",
		title = "Not in Config > Towers",
		detail = "Your other places don't know this tower exists, so it's missing from their "
			.. "Completions charts and Area unlocks.",
		fixLabel = "Add to Config",
		fixAsync = function()
			return TowerConfig.addTowerAsync(info.acronym, line)
		end,
	})
end

const function catalogueDrift(info: TowerModel.TowerInfo, problems: { Problem }): ()
	const entry = TowerConfig.entry(info.acronym)
	if entry == nil then
		return
	end

	const function differ(label: string, attribute: string, here: string?, config: string): ()
		if here == nil or here == config then
			return
		end
		Validate.report(problems, {
			severity = "warning",
			title = `{label} doesn't match Config > Towers`,
			detail = `It's {here} here and {config} in Config > Towers. The tower's own `
				.. `{string.lower(label)} wins.`,
			fixLabel = "Use Config's",
			fix = function()
				TowerModel.setValue(info.instance, attribute, nil)
			end,
		})
	end

	differ("Name", "TowerName", info.towerName, entry.name)
	differ("Area", "Area", info.area, entry.area)
	const rating = Validate.ratingOf(info)
	differ(
		"Difficulty",
		"Difficulty",
		if rating ~= nil then tostring(rating) else nil,
		tostring(entry.difficulty)
	)
end

const function brokenSigns(info: TowerModel.TowerInfo, problems: { Problem }): ()
	for _, sign in SignModel.read(info.instance) do
		const pointer = sign.instance
		const target = sign.target

		if not pointer:IsA("ObjectValue") then
			Validate.report(problems, {
				severity = "warning",
				title = `{pointer.Name} isn't an ObjectValue`,
				detail = `It's a {pointer.ClassName}, so nothing changes colour when someone beats `
					.. "the tower. Add the part as a sign in Signs instead.",
				show = { pointer },
				showLabel = "Select it",
				section = "signs",
			})
		elseif target == nil then
			Validate.report(problems, {
				severity = "warning",
				title = "A sign points at nothing",
				detail = "Set its Value to the thing that should change colour, or delete it.",
				show = { pointer },
				showLabel = "Select it",
			})
		elseif SignModel.changes(pointer, target) == nil then
			const named = SignModel.properties(pointer)
			Validate.report(problems, {
				severity = "warning",
				title = `{target.Name} can't change colour`,
				detail = if named ~= nil
					then `A {target.ClassName} has no colour called {table.concat(named, " or ")}. `
						.. "Fix the sign's SignProperty attribute."
					else `A {target.ClassName} has no colour. Point the sign at something that `
						.. "does, or give it a SignProperty attribute naming one.",
				show = { pointer },
				showLabel = "Select the sign",
			})
		end
	end
end

const function noPortal(info: TowerModel.TowerInfo, problems: { Problem }): ()
	if Workspace:FindFirstChild("Portals") == nil or #TowerActions.portalsTo(info.acronym) > 0 then
		return
	end
	for _, rush in TowerConfig.rushes() do
		if table.find(rush.towers, info.acronym) ~= nil then
			return
		end
	end
	Validate.report(problems, {
		severity = "warning",
		title = "No portal",
		detail = "Nothing in Workspace > Portals leads here, so players can't get in.",
		fixLabel = "Add one where I'm looking",
		fix = function()
			TowerActions.addPortal(info)
		end,
		section = "portals",
	})
end

function Validate.tower(info: TowerModel.TowerInfo): { Problem }
	const problems: { Problem } = {}
	missingSpawn(info, problems)
	winpadNaming(info, problems)
	checkpointsInWorkspace(info, problems)
	checkpointGaps(info, problems)
	duplicateCheckpoints(info, problems)
	strayCheckpoints(info, problems)
	checkpointsOutsideTower(info, problems)
	noCheckpoints(info, problems)
	noPortal(info, problems)
	brokenSigns(info, problems)
	minimumTime(info, problems)
	uncatalogued(info, problems)
	catalogueDrift(info, problems)
	return problems
end

function Validate.renumberCheckpoints(info: TowerModel.TowerInfo): number
	const folder = info.editableCheckpoints
	if folder == nil then
		return 0
	end

	const parts: { BasePart } = {}
	for _, child in folder:GetChildren() do
		if child:IsA("BasePart") then
			table.insert(parts, child)
		end
	end
	table.sort(parts, function(a: BasePart, b: BasePart): boolean
		return a.Position.Y < b.Position.Y
	end)

	-- Two passes, so no part is ever briefly named the same as another.
	for index, part in parts do
		part.Name = `__renumber_{index}`
	end
	for index, part in parts do
		part.Name = tostring(index)
	end
	return #parts
end

const function knownAcronyms(): { [string]: boolean }
	const names: { [string]: boolean } = {}
	for _, towerInstance in TowerModel.list() do
		names[towerInstance.Name] = true
	end
	for acronym in TowerConfig.entries() do
		names[acronym] = true
	end
	return names
end

const function toolsFolderShown(): { Instance }?
	const folder = ItemAssets.toolsFolder()
	return if folder ~= nil then { folder } else nil
end

const function missingToolsFolder(problems: { Problem }): ()
	if ItemAssets.toolsFolder() ~= nil then
		return
	end
	Validate.report(problems, {
		severity = "error",
		title = "No Tools folder",
		detail = "Shop tools and game pass tools come from ServerStorage > TicketShopItems > Tools, "
			.. "which is missing.",
		fixLabel = "Create it",
		fix = function()
			ItemAssets.toolsFolder(true)
		end,
	})
end

const function shopItemProblems(problems: { Problem }): ()
	for _, entry in ItemConfig.shopEntries() do
		if entry.category ~= "Items" and not ItemConfig.categoryEnabled(entry.category) then
			continue
		end

		if entry.category == "Items" then
			if entry.template == "" then
				Validate.report(problems, {
					severity = "error",
					title = `Shop item {entry.id} gives no tool`,
					detail = "Say which tool it gives in Config > Economy.",
					open = "Economy",
				})
			elseif ItemAssets.findTool(entry.template) == nil then
				Validate.report(problems, {
					severity = "error",
					title = `No tool for {entry.id}`,
					detail = `Add a Tool called "{entry.template}" to ServerStorage > TicketShopItems `
						.. "> Tools. Until then nobody can buy it.",
					show = toolsFolderShown(),
					showLabel = "Show folder",
				})
			end
			continue
		end

		if not CosmeticModel.exists(entry.category, entry.id) then
			Validate.report(problems, {
				severity = "error",
				title = `No cosmetic called {entry.id}`,
				detail = `The shop sells the {entry.category} item "{entry.id}", but Config > Economy `
					.. "has no cosmetic by that name. The two names have to match exactly.",
				open = "Economy",
			})
		end
	end
end

const function cosmeticProblems(problems: { Problem }): ()
	const missingFolders: { [string]: boolean } = {}

	for _, entry in ItemConfig.cosmetics() do
		if not ItemConfig.categoryEnabled(entry.category) then
			continue
		end
		const folder = ItemAssets.cosmeticFolder(entry.category)
		if folder == nil then
			missingFolders[entry.category] = true
			continue
		end
		if ItemAssets.findCosmetic(entry.category, entry.template) ~= nil then
			continue
		end
		Validate.report(problems, {
			severity = "error",
			title = `No model for {entry.id}`,
			detail = `Add something called "{entry.template}" to ServerStorage > Cosmetics > `
				.. `{entry.category}. Until then it shows nothing on players.`,
			show = { folder },
			showLabel = "Show folder",
		})
	end

	for category in missingFolders do
		Validate.report(problems, {
			severity = "error",
			title = `No {category} folder`,
			detail = `ServerStorage > Cosmetics > {category} is missing, so none of them can show.`,
			fixLabel = "Create it",
			fix = function()
				ItemAssets.cosmeticFolder(category, true)
			end,
		})
	end
end

const function gamePassProblems(problems: { Problem }): ()
	for _, pass in ItemConfig.toolPasses() do
		if ItemAssets.findTool(pass.tool) ~= nil then
			continue
		end
		Validate.report(problems, {
			severity = "error",
			title = `No tool for the {pass.name} pass`,
			detail = `Add a Tool called "{pass.tool}" to ServerStorage > TicketShopItems > Tools. `
				.. "Until then the pass gives nothing.",
			show = toolsFolderShown(),
			showLabel = "Show folder",
		})
	end

	for _, pass in ItemConfig.trailPasses() do
		if pass.trail ~= "" and not ItemConfig.hasCosmetic("Trails", pass.trail) then
			Validate.report(problems, {
				severity = "error",
				title = `No trail for the {pass.name} pass`,
				detail = `It unlocks the trail "{pass.trail}", which isn't in Config > Economy.`,
				open = "GamePasses",
			})
		end
		if pass.chatTag ~= "" and not ItemConfig.hasChatTagStyle(pass.chatTag) then
			Validate.report(problems, {
				severity = "warning",
				title = `No chat tag for the {pass.name} pass`,
				detail = `It gives the tag "{pass.chatTag}", which isn't in Config > Chat. The rest `
					.. "of the pass works.",
				open = "Chat",
			})
		end
	end
end

const function completionToolProblems(problems: { Problem }): ()
	const root = ItemAssets.completionRoot()
	if root == nil then
		return
	end

	const acronyms = knownAcronyms()
	const orphans: { Instance } = {}
	const empties: { Instance } = {}
	for _, folder in root:GetChildren() do
		if not acronyms[folder.Name] then
			table.insert(orphans, folder)
		elseif folder:FindFirstChildOfClass("Tool") == nil then
			table.insert(empties, folder)
		end
	end

	const function names(folders: { Instance }): string
		const list: { string } = {}
		for _, folder in folders do
			table.insert(list, folder.Name)
		end
		table.sort(list)
		return listed(list)
	end

	if #orphans > 0 then
		Validate.report(problems, {
			severity = "error",
			title = "Completion tools with no tower",
			detail = `{names(orphans)} in ServerStorage > CompletionTools {if #orphans == 1
				then "matches"
				else "match"} no tower, so {if #orphans == 1 then "it's" else "they're"} never given out.`,
			show = orphans,
			showLabel = `Select {itOrThem(#orphans)}`,
		})
	end

	if #empties > 0 then
		Validate.report(problems, {
			severity = "warning",
			title = "Empty completion tool folders",
			detail = `{names(empties)} {if #empties == 1 then "holds" else "hold"} no Tool, so `
				.. `beating {if #empties == 1 then "that tower" else "those towers"} gives nothing.`,
			show = empties,
			showLabel = `Select {itOrThem(#empties)}`,
		})
	end
end

const function looseToolProblems(problems: { Problem }): ()
	const loose = ItemAssets.looseTools()
	if #loose == 0 then
		return
	end

	const names: { string } = {}
	for _, tool in loose do
		table.insert(names, tool.Name)
	end
	table.sort(names)

	Validate.report(problems, {
		severity = "warning",
		title = "Tools outside the Tools folder",
		detail = `{listed(names)} {isOrAre(#names)} loose in ServerStorage > TicketShopItems, `
			.. "where the kit can't find them.",
		fixLabel = "Move into Tools",
		fix = function()
			const tools = ItemAssets.toolsFolder(true)
			if tools == nil then
				return
			end
			for _, tool in loose do
				tool.Parent = tools
			end
		end,
	})
end

function Validate.items(): { Problem }
	const problems: { Problem } = {}
	if not ItemConfig.isReadable() then
		return problems
	end

	missingToolsFolder(problems)
	shopItemProblems(problems)
	cosmeticProblems(problems)
	gamePassProblems(problems)
	completionToolProblems(problems)
	looseToolProblems(problems)
	return problems
end

const function orphanCheckpoints(problems: { Problem }): ()
	const root = TowerModel.checkpointRoot(false)
	if root == nil then
		return
	end
	const names: { [string]: boolean } = {}
	for _, towerInstance in TowerModel.list() do
		names[towerInstance.Name] = true
	end

	const orphans: { Instance } = {}
	const list: { string } = {}
	for _, folder in root:GetChildren() do
		if not names[folder.Name] then
			table.insert(orphans, folder)
			table.insert(list, folder.Name)
		end
	end
	if #orphans == 0 then
		return
	end
	table.sort(list)

	Validate.report(problems, {
		severity = "warning",
		title = "Checkpoint folders with no tower",
		detail = `{listed(list)} in ServerStorage > TowerCheckpoints {if #orphans == 1
			then "matches"
			else "match"} no tower. Renaming a tower without its folder leaves it with no checkpoints.`,
		show = orphans,
		showLabel = `Select {itOrThem(#orphans)}`,
	})
end

const function unusedConfigEntries(problems: { Problem }): ()
	const present: { [string]: boolean } = {}
	for _, towerInstance in TowerModel.list() do
		present[towerInstance.Name] = true
	end
	for _, rush in TowerConfig.rushes() do
		present[rush.name] = true
	end

	const here = PlaceConfig.currentArea()
	if here == nil then
		return
	end

	const unused: { string } = {}
	for acronym, entry in TowerConfig.entries() do
		if entry.area == here.id and not present[acronym] then
			table.insert(unused, acronym)
		end
	end
	if #unused == 0 then
		return
	end
	table.sort(unused)

	Validate.report(problems, {
		severity = "warning",
		title = "In Config, but not in this place",
		detail = `Config > Towers puts {listed(unused)} in {here.name}, but {if #unused == 1
			then "there's no such tower"
			else "those towers aren't"} here. Nobody can enter {itOrThem(#unused)}.`,
		open = "Towers",
	})
end

const function placeIdentity(problems: { Problem }): ()
	if PlaceConfig.currentArea() ~= nil or #PlaceConfig.areas() == 0 then
		return
	end
	Validate.report(problems, {
		severity = "warning",
		title = "Which Area is this place?",
		detail = "Its Place ID isn't in Config > Worlds. Pick the Area at the top of this window, "
			.. "or add the ID to Config > Worlds.",
		open = "Worlds",
	})
end

const function missingTeams(problems: { Problem }): ()
	const missing: { string } = {}
	for _, name in PlaceConfig.teamNames() do
		const team = Teams:FindFirstChild(name)
		if team == nil or not team:IsA("Team") then
			table.insert(missing, name)
		end
	end
	if #missing == 0 then
		return
	end

	Validate.report(problems, {
		severity = "error",
		title = `No team called {table.concat(missing, " or ")}`,
		detail = "The game won't start without the teams named in Config > Project.",
		fixLabel = if #missing == 1 then "Create team" else "Create teams",
		fix = function()
			for _, name in missing do
				if Teams:FindFirstChild(name) == nil then
					const team = Instance.new("Team")
					team.Name = name
					team.AutoAssignable = false
					team.Parent = Teams
				end
			end
		end,
	})
end

const function rushTowers(problems: { Problem }): ()
	const unknown: { string } = {}
	for _, rush in TowerConfig.rushes() do
		for _, acronym in rush.towers do
			if not TowerConfig.hasTower(acronym) then
				table.insert(unknown, `{rush.name} lists {acronym}`)
			end
		end
	end
	if #unknown == 0 then
		return
	end
	table.sort(unknown)

	Validate.report(problems, {
		severity = "error",
		title = "A rush names a tower that isn't in Config",
		detail = `{listed(unknown)}. The rush can't be finished until the name matches a tower `
			.. "in Config > Towers.",
		open = "Towers",
	})
end

const function rushAreas(problems: { Problem }): ()
	const entries = TowerConfig.entries()
	const split: { string } = {}

	for _, rush in TowerConfig.rushes() do
		local first: string? = nil
		local mixed = false
		for _, acronym in rush.towers do
			const entry = entries[acronym]
			if entry == nil then
				continue
			end
			if first == nil then
				first = entry.area
			elseif entry.area ~= first then
				mixed = true
			end
		end
		if mixed then
			table.insert(split, rush.name)
		end
	end
	if #split == 0 then
		return
	end
	table.sort(split)

	Validate.report(problems, {
		severity = "error",
		title = "A rush mixes Areas",
		detail = `{listed(split)} {if #split == 1 then "has" else "have"} towers from more than `
			.. "one Area, so the rush stops at the first tower this place doesn't have. Keep a "
			.. "rush's towers in one Area.",
		open = "Towers",
	})
end

const function towerAreas(problems: { Problem }): ()
	const known: { [string]: boolean } = {}
	for _, area in PlaceConfig.areas() do
		known[area.id] = true
	end

	const strays: { string } = {}
	for acronym, entry in TowerConfig.entries() do
		if entry.area == "" then
			table.insert(strays, `{acronym} (no Area)`)
		elseif not known[entry.area] then
			table.insert(strays, `{acronym} (in {entry.area})`)
		end
	end
	if #strays == 0 then
		return
	end
	table.sort(strays)

	Validate.report(problems, {
		severity = "warning",
		title = "Towers in an Area that doesn't exist",
		detail = `Config > Towers lists {listed(strays)}, and Config > Worlds has no such Area, so `
			.. "the Completions chart can't show them.",
		open = "Towers",
	})
end

const function missingContainers(problems: { Problem }): ()
	for _, container in PlaceModel.containers() do
		const severity = container.severity
		if container.instance ~= nil or severity == nil then
			continue
		end

		const missing = container
		Validate.report(problems, {
			severity = severity,
			title = `No {container.parentName} > {container.name}`,
			detail = container.consequence,
			fixLabel = if container.makes ~= nil then "Create it" else nil,
			fix = if container.makes ~= nil
				then function()
					PlaceModel.create(missing)
				end
				else nil,
		})
	end
end

const function lobbyMarkers(problems: { Problem }): ()
	if PlaceModel.markerFolder() == nil then
		return
	end

	const function addMarker(name: string): () -> ()
		return function()
			const marker = PlaceModel.makeMarker(name, TowerActions.cameraFocus())
			if marker ~= nil then
				Viewport.show({ marker })
			end
		end
	end

	if PlaceModel.marker(PlaceModel.SPAWN_MARKER) == nil then
		const needed = PlaceModel.marker(PlaceModel.LOBBY_MARKER) ~= nil
		Validate.report(problems, {
			severity = if needed then "error" else "warning",
			title = `No {PlaceModel.SPAWN_MARKER} marker`,
			detail = if needed
				then `The {PlaceModel.LOBBY_MARKER} marker sends players here, and without it `
					.. "nobody can finish a tower."
				else "Players leaving a tower land on a random spawn instead of your lobby.",
			fixLabel = "Add it where I'm looking",
			fix = addMarker(PlaceModel.SPAWN_MARKER),
		})
	end

	if PlaceModel.marker(PlaceModel.WINROOM_MARKER) == nil then
		Validate.report(problems, {
			severity = "warning",
			title = `No {PlaceModel.WINROOM_MARKER} marker`,
			detail = "Winners stay standing on the winpad instead of going to a winroom.",
			fixLabel = "Add it where I'm looking",
			fix = addMarker(PlaceModel.WINROOM_MARKER),
		})
	end
end

const function chatDelivery(problems: { Problem }): ()
	if not PlaceConfig.isReadable() then
		return
	end

	if not PlaceModel.usingTextChatService() then
		Validate.report(problems, {
			severity = "error",
			title = "Chat uses the old system",
			detail = "Win messages need the new chat. Set TextChatService > ChatVersion to "
				.. "TextChatService.",
			show = { TextChatService },
			showLabel = "Select TextChatService",
		})
		return
	end

	const channel = PlaceConfig.chatChannel()
	if PlaceModel.chatChannelWillExist(channel) then
		return
	end

	if PlaceModel.isDefaultChannel(channel) then
		Validate.report(problems, {
			severity = "error",
			title = `No chat channel called {channel}`,
			detail = "Turn on TextChatService > CreateDefaultTextChannels, or every win message "
				.. "fails.",
			show = { TextChatService },
			showLabel = "Select TextChatService",
		})
		return
	end

	Validate.report(problems, {
		severity = "error",
		title = `No chat channel called {channel}`,
		detail = "Config > Chat sends win messages to it, so every win message fails until it "
			.. "exists.",
		fixLabel = "Create it",
		fix = function()
			const made = Instance.new("TextChannel")
			made.Name = channel
			made.Parent = TextChatService
		end,
	})
end

const function practiceTools(problems: { Problem }): ()
	if not PlaceConfig.isReadable() or not PlaceConfig.practiceEnabled() then
		return
	end

	const missing = PlaceModel.missingPracticeTools()
	if #missing == 0 then
		return
	end

	Validate.report(problems, {
		severity = "warning",
		title = "Practice tools are missing",
		detail = `ServerStorage > PracticeTools has no {listed(missing)}. Copy `
			.. `{itOrThem(#missing)} in from the kit's place.`,
	})
end

const function missingConfig(problems: { Problem }): ()
	if not PlaceConfig.isReadable() then
		return
	end
	const missing: { string } = {}
	for _, name in PlaceModel.CONFIG_MODULES do
		if ConfigModules.find(name) == nil then
			table.insert(missing, name)
		end
	end
	if #missing == 0 then
		return
	end

	Validate.report(problems, {
		severity = "error",
		title = `Config is missing {listed(missing)}`,
		detail = if ConfigModules.packageLink() ~= nil
			then "The game won't start without them. Copy them in from the kit's place, then "
				.. "publish the Config package again."
			else "The game won't start without them. Copy them in from the kit's place.",
	})
end

const function configPackage(problems: { Problem }): ()
	const package = ConfigModules.package()
	if package == nil then
		return
	end
	if package.hasNewVersion == true then
		Validate.report(problems, {
			severity = "warning",
			title = "A newer Config package is out",
			detail = "Right-click Config and update it, then publish this place.",
		})
	end
	const link = ConfigModules.packageLink()
	if package.autoUpdate == false and link ~= nil then
		Validate.report(problems, {
			severity = "warning",
			title = "Config doesn't update itself here",
			detail = "Select Config's PackageLink and tick AutoUpdate.",
			show = { link },
			showLabel = "Select PackageLink",
		})
	end
end

function Validate.menuSounds(problems: { Problem }): ()
	if SoundService:FindFirstChild("Menu") ~= nil then
		return
	end
	Validate.report(problems, {
		severity = "warning",
		title = "No SoundService > Menu",
		detail = "The menus make no sound without it. Copy it in from the kit's place.",
	})
end

function Validate.place(): { Problem }
	const problems: { Problem } = {}
	missingConfig(problems)
	configPackage(problems)
	missingContainers(problems)
	missingTeams(problems)
	lobbyMarkers(problems)
	chatDelivery(problems)
	Validate.menuSounds(problems)
	practiceTools(problems)

	if TowerModel.folder() == nil then
		return problems
	end
	placeIdentity(problems)
	orphanCheckpoints(problems)
	unusedConfigEntries(problems)
	rushTowers(problems)
	rushAreas(problems)
	towerAreas(problems)
	return problems
end

function Validate.ui(): { Problem }
	const problems: { Problem } = {}

	for _, screen in UiModel.screens() do
		if UiModel.screenGui(screen) == nil then
			Validate.report(problems, {
				severity = "error",
				title = `No StarterGui > {screen.name}`,
				detail = `{screen.why} {COST[screen.cost]}`,
			})
			continue
		end

		for _, entry in UiModel.check(screen) do
			const requirement = entry.requirement
			const wrongClass = entry.wrongClass
			Validate.report(problems, {
				severity = if requirement.cost == "breaks" then "warning" else "error",
				title = if wrongClass ~= nil
					then `{entry.path} is a {wrongClass}`
					else `{entry.path} is missing`,
				detail = if wrongClass ~= nil
					then `It has to be a {requirement.class}. {requirement.why} {COST[requirement.cost]}`
					else `{requirement.why} {COST[requirement.cost]}`,
			})
		end
	end

	return problems
end

return Validate
