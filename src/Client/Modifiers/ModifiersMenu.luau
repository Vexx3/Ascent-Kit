const Players = game:GetService("Players")
const Workspace = game:GetService("Workspace")

const BlinkClient = require("@SharedNetwork/BlinkClient")
const ConfigTypes = require("@Shared/ConfigTypes")
const Difficulty = require("@Shared/Towers/Difficulty")
const EconomyFeatures = require("@Shared/Shop/EconomyFeatures")
const EloProfile = require("@Shared/Accounts/EloProfile")
const Formatting = require("@Shared/Formatting")
const Instances = require("@Shared/Instances")
const MenuUI = require("@Client/UI/Components/MenuUI")
const MessagesConfig = require("@Config/Messages")
const ModifierRules = require("@Shared/Modifiers/ModifierRules")
const Notification = require("@Client/UI/Components/Notification")
const PlayerAttributes = require("@Shared/PlayerAttributes")
const Portals = require("@Shared/Towers/Portals")
const ProjectConfig = require("@Config/Project")
const SavedRunSlots = require("@Shared/SavedRuns/SavedRunSlots")
const Tags = require("@Shared/Tags")
const Toggle = require("@Client/UI/Components/Toggle")
const TowerPicker = require("@Client/UI/Components/TowerPicker")
const TowerTickets = require("@Shared/Shop/TowerTickets")
const TowersConfig = require("@Config/Towers")
const Trove = require("@Packages/trove")

type Modifier = ConfigTypes.Modifier
type Messages = ConfigTypes.ModifierMessages
type Result = BlinkClient.ModifierRunResult

type Row = {
	modifier: Modifier,
	frame: GuiObject,
	toggle: TextButton,
	setValue: (boolean) -> (),
}

const localPlayer = Players.LocalPlayer
const trove = Trove.new()
local started = false
local menu: GuiObject? = nil
local picker: TowerPicker.TowerPicker? = nil
local choice: TowerPicker.Choice? = nil
local allJumps = false
const picked: { [string]: boolean? } = {}
const rows: { Row } = {}
local towerTitle: TextLabel? = nil
local summaryLabel: TextLabel? = nil
local legitButton: GuiButton? = nil
local allJumpsButton: GuiButton? = nil
local playButton: GuiButton? = nil
local requesting = false

const ModifiersMenu = {}

const function messages(): Messages
	return assert(
		MessagesConfig.modifiers,
		"Config > Messages has no modifiers group; copy it from this release."
	)
end

const function decimal(value: number): string
	local text = string.format("%.2f", value)
	text = string.gsub(text, "0+$", "")
	text = string.gsub(text, "%.$", "")
	return text
end

const function percent(change: number): string
	const whole = math.round(change * 100)
	return if whole > 0 then `+{whole}` else tostring(whole)
end

const function rewardsText(modifier: Modifier): string
	const words = messages()
	const chips: { string } = {}
	const tickets = modifier.tickets or 1
	if EconomyFeatures.ticketsEnabled() and tickets ~= 1 then
		table.insert(chips, Formatting.fill(words.ticketsChip, { Multiplier = decimal(tickets) }))
	end
	const elo = modifier.elo or 0
	if elo ~= 0 and EloProfile.isEnabled() then
		table.insert(chips, Formatting.fill(words.eloChip, { Percent = percent(elo) }))
	end
	if modifier.badges == false then
		table.insert(chips, words.noBadge)
	end
	if modifier.allJumps == false and ProjectConfig.allJumpsEnabled then
		table.insert(chips, words.legitOnly)
	end
	if modifier.savedRuns == false and SavedRunSlots.config() ~= nil then
		table.insert(chips, words.noSave)
	end
	if modifier.counts == false then
		table.insert(chips, words.doesntCount)
	end
	return table.concat(chips, ", ")
end

const function pickedKeys(): { string }
	const keys: { string } = {}
	for key in picked do
		table.insert(keys, key)
	end
	return ModifierRules.normalize(keys)
end

const function ticketsFor(acronym: string, keys: { string }): number?
	if allJumps or TowersConfig.rushes[acronym] ~= nil or not EconomyFeatures.ticketsEnabled() then
		return nil
	end
	const towers = Workspace:FindFirstChild("Towers")
	const folder = if towers ~= nil then towers:FindFirstChild(acronym) else nil
	const base = TowerTickets.baseReward(acronym, folder)
	if base == 0 then
		return nil
	end
	const passes = TowerTickets.passMultiplier(function(_passName, pass)
		return localPlayer:GetAttribute(PlayerAttributes.ownsGamePass(pass.id)) == true
	end)
	return TowerTickets.reward(base, passes, ModifierRules.ticketMultiplier(keys))
end

const function eloFor(acronym: string, keys: { string }): number
	const mode: EloProfile.Mode = if allJumps then "AllJumps" else "Normal"
	const weight = ModifierRules.eloWeight(keys)
	const rush = TowersConfig.rushes[acronym]
	if rush == nil then
		return EloProfile.towerWorth(acronym, mode, weight)
	end
	if not EloProfile.canCredit(mode, true) then
		return 0
	end
	local total = 0
	for _, tower in rush.towers do
		total += EloProfile.towerWorth(tower, mode, weight)
	end
	return total
end

const function drawSummary(): ()
	const keys = pickedKeys()
	if playButton ~= nil then
		playButton.Interactable = #keys > 0
	end
	const label = summaryLabel
	if label == nil then
		return
	end
	const words = messages()
	if #keys == 0 then
		label.Text = words.summaryNone
		return
	end
	if not ModifierRules.counts(keys) then
		label.Text = words.doesntCount
		return
	end

	const ticketMultiplier = decimal(ModifierRules.ticketMultiplier(keys))
	const eloMultiplier = decimal(ModifierRules.eloWeight(keys))
	const parts: { string } = {}
	const current = choice
	if current ~= nil then
		const tickets = ticketsFor(current.name, keys)
		if tickets ~= nil then
			table.insert(
				parts,
				Formatting.fill(words.summaryTickets, {
					Count = tostring(tickets),
					Currency = Formatting.currencyWord(tickets),
					Multiplier = ticketMultiplier,
				})
			)
		end
		const elo = math.round(eloFor(current.name, keys))
		if elo > 0 then
			table.insert(
				parts,
				Formatting.fill(
					words.summaryElo,
					{ Count = tostring(elo), Multiplier = eloMultiplier }
				)
			)
		end
	end
	if #parts == 0 then
		if EloProfile.isEnabled() then
			table.insert(
				parts,
				Formatting.fill(words.summary, { Tickets = ticketMultiplier, Elo = eloMultiplier })
			)
		elseif EconomyFeatures.ticketsEnabled() then
			table.insert(
				parts,
				Formatting.fill(words.summaryTicketsOnly, { Tickets = ticketMultiplier })
			)
		end
	end
	if not ModifierRules.awardsBadges(keys) then
		table.insert(parts, words.noBadge)
	end
	label.Text = table.concat(parts, ", ")
end

const function drawMode(): ()
	if legitButton ~= nil then
		Instances.setTag(legitButton, Tags.selected, not allJumps)
	end
	if allJumpsButton ~= nil then
		Instances.setTag(allJumpsButton, Tags.selected, allJumps)
	end
	const mode: ModifierRules.Mode = if allJumps then "AllJumps" else "Normal"
	for _, row in rows do
		const allowed = ModifierRules.refusedIn({ row.modifier.key }, mode) == nil
		if not allowed and picked[row.modifier.key] then
			picked[row.modifier.key] = nil
			row.setValue(false)
		end
		row.toggle.Interactable = allowed
		Instances.setTag(row.frame, Tags.locked, not allowed)
	end
	drawSummary()
end

const function drawTitle(): ()
	const label = towerTitle
	const current = choice
	if label == nil or current == nil then
		return
	end
	const tower = Difficulty.getTower(current.name)
	label.Text = Formatting.fill(messages().title, {
		Acronym = current.name,
		Name = if tower ~= nil then tower.name else current.name,
	})
	label.TextColor3, label.TextStrokeColor3 = Difficulty.getTowerColors(current.name)
end

const function say(result: Result, target: string, keys: { string }): ()
	const words = messages()
	if result == "Started" then
		const tower = Difficulty.getTower(target)
		Notification.show(Formatting.fill(words.started, {
			Tower = if tower ~= nil then tower.name else target,
			Count = tostring(#keys),
		}))
		return
	end
	const refused = ModifierRules.refusedIn(keys, if allJumps then "AllJumps" else "Normal")
	const modifier = if refused ~= nil then ModifierRules.get(refused) else nil
	const lines: { [Result]: string } = {
		NotHere = words.notHere,
		NotAllowedInMode = Formatting.fill(words.notAllowedInMode, {
			Name = if modifier ~= nil then modifier.name else "",
		}),
		UnknownModifier = words.unknownModifier,
		NoModifiers = words.noModifiers,
		Busy = words.busy,
		Cooldown = words.cooldown,
		Unavailable = words.unavailable,
	}
	Notification.show(lines[result] or words.unavailable, nil, "Error")
end

const function play(): ()
	const current = choice
	if current == nil then
		MenuUI.playError()
		Notification.show(messages().pickTower, nil, "Error")
		return
	end
	const keys = pickedKeys()
	if #keys == 0 then
		MenuUI.playError()
		Notification.show(messages().noModifiers, nil, "Error")
		return
	end
	if requesting then
		return
	end
	requesting = true
	MenuUI.playClick()
	MenuUI.closeMenuOf(menu)
	const asked, result = pcall(function(): Result
		return BlinkClient.StartModifierRun.Invoke({
			target = current.name,
			allJumps = allJumps,
			modifiers = keys,
		})
	end)
	requesting = false
	const answer: Result = if asked then result :: Result else "Unavailable"
	say(answer, current.name, keys)
end

const function addRow(
	list: ScrollingFrame,
	template: GuiObject,
	modifier: Modifier,
	order: number
): ()
	const frame = trove:Clone(template)
	frame.Name = modifier.key
	frame.LayoutOrder = order
	frame.Visible = true
	Instances.expectLabel(frame, "ModifierName", true).Text = modifier.name
	Instances.expectLabel(frame, "Description", true).Text = modifier.description
	const rewards = Instances.expectLabel(frame, "Rewards", true)
	rewards.Text = rewardsText(modifier)
	rewards.Visible = rewards.Text ~= ""

	const found = frame:FindFirstChild("ToggleButton", true)
	if found == nil or not found:IsA("TextButton") then
		error(`{template:GetFullName()} needs a TextButton named ToggleButton`)
	end
	const setValue, unbind = Toggle(found, function(on)
		if on then
			picked[modifier.key] = true
		else
			picked[modifier.key] = nil
		end
		drawSummary()
	end)
	trove:Add(unbind :: Trove.Trackable)
	frame.Parent = list
	table.insert(rows, { modifier = modifier, frame = frame, toggle = found, setValue = setValue })
end

const function bindMode(root: GuiObject): ()
	const legit = Instances.expectButton(root, "LegitButton", true)
	const allJumpsMode = Instances.expectButton(root, "AllJumpsButton", true)
	legitButton, allJumpsButton = legit, allJumpsMode
	if not ProjectConfig.allJumpsEnabled then
		allJumpsMode.Visible = false
	end
	const function setMode(toAllJumps: boolean): ()
		if allJumps == toAllJumps then
			return
		end
		MenuUI.playTab()
		allJumps = toAllJumps
		drawMode()
	end
	trove:Add(legit.Activated:Connect(function()
		setMode(false)
	end))
	trove:Add(allJumpsMode.Activated:Connect(function()
		setMode(true)
	end))
	trove:Add(legit.MouseEnter:Connect(MenuUI.playHover))
	trove:Add(allJumpsMode.MouseEnter:Connect(MenuUI.playHover))
end

function ModifiersMenu.setup(root: GuiObject): ()
	if started then
		return
	end
	const words = messages()
	started = true
	menu = root

	towerTitle = Instances.expectLabel(root, "TowerTitle", true)
	summaryLabel = Instances.expectLabel(root, "Summary", true)
	bindMode(root)

	const list = Instances.expectScrollingFrame(root, "List", true)
	const template = Instances.expectFrame(list, "ModifierTemplate")
	template.Visible = false
	for index, modifier in ModifierRules.list() do
		addRow(list, template, modifier, index)
	end

	const towerList = Instances.expectScrollingFrame(root, "TowerList", true)
	const function buildPicker(): ()
		if picker ~= nil then
			picker.destroy()
		end
		const newPicker = TowerPicker.new(towerList, words.rushes, function(choosing)
			choice = choosing
			drawTitle()
			drawSummary()
		end, ModifierRules.offers)
		picker = newPicker
		choice = newPicker.first
		if choice ~= nil then
			newPicker.select(choice)
		end
		drawTitle()
		drawSummary()
	end
	buildPicker()
	const portalsChanged = Portals.changed()
	if portalsChanged ~= nil then
		trove:Add(portalsChanged:Connect(buildPicker))
	end

	const button = Instances.expectButton(root, "PlayButton", true)
	playButton = button
	trove:Add(button.Activated:Connect(play))
	trove:Add(button.MouseEnter:Connect(MenuUI.playHover))
	drawMode()
end

function ModifiersMenu.destroy(): ()
	if not started then
		return
	end
	started = false
	trove:Clean()
	if picker ~= nil then
		picker.destroy()
		picker = nil
	end
	table.clear(rows)
	table.clear(picked)
	menu = nil
	choice = nil
	towerTitle = nil
	summaryLabel = nil
	legitButton = nil
	allJumpsButton = nil
	playButton = nil
end

return ModifiersMenu
