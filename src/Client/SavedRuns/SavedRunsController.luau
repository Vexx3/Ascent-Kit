const Players = game:GetService("Players")
const Workspace = game:GetService("Workspace")

const AccountTypes = require("@Shared/Accounts/AccountTypes")
const Areas = require("@Shared/Teleport/Areas")
const BlinkClient = require("@SharedNetwork/BlinkClient")
const Difficulty = require("@Shared/Towers/Difficulty")
const Formatting = require("@Shared/Formatting")
const Instances = require("@Shared/Instances")
const MenuUI = require("@Client/UI/Components/MenuUI")
const MessagesConfig = require("@Config/Messages")
const ModifierRules = require("@Shared/Modifiers/ModifierRules")
const Notification = require("@Client/UI/Components/Notification")
const PlayerAttributes = require("@Shared/PlayerAttributes")
const PromptDialog = require("@Client/UI/Components/PromptDialog")
const SavedRunSlots = require("@Shared/SavedRuns/SavedRunSlots")
const Tags = require("@Shared/Tags")
const Time = require("@Shared/Towers/Time")
const TowersConfig = require("@Config/Towers")
const Trove = require("@Packages/trove")

type SavedRun = AccountTypes.SavedRun
type Result = BlinkClient.SavedRunResult

type SlotRow = {
	frame: GuiObject,
	name: TextLabel,
	info: TextLabel,
	requirement: TextLabel?,
	lockBadge: GuiObject?,
	edit: GuiButton,
	delete: GuiButton,
	save: GuiButton,
	load: GuiButton,
}

type Dialog = {
	frame: GuiObject,
	title: TextLabel?,
	body: TextLabel?,
}

const localPlayer = Players.LocalPlayer

const trove = Trove.new()
local started = false
local menu: GuiObject? = nil
const rows: { [number]: SlotRow? } = {}
local savedRuns: { [number]: SavedRun } = {}
local allJumpsWins = 0
local search = ""
local requesting = false
local confirmDialog: Dialog? = nil
local confirmAction: (() -> ())? = nil
local editDialog: Dialog? = nil
local nameBox: TextBox? = nil
local lockButton: GuiButton? = nil
local editingSlot: number? = nil

const SavedRunsController = {}

const function ownsPass(_name: string, id: number): boolean
	return localPlayer:GetAttribute(PlayerAttributes.ownsGamePass(id)) == true
end

const function slotName(slot: number): string
	const run = savedRuns[slot]
	if run ~= nil then
		return run.name
	end
	const messages = MessagesConfig.savedRuns
	return if messages ~= nil
		then Formatting.fill(messages.slotName, { Slot = tostring(slot) })
		else ""
end

const function towerText(run: SavedRun, coloured: boolean?): string
	local name = Formatting.escapeRichText(run.tower)
	if coloured then
		const color, stroke = Difficulty.getTowerColors(run.tower)
		name = `<stroke color="#{stroke:ToHex()}" thickness="1" transparency="0.3">`
			.. `<font color="#{color:ToHex()}">{name}</font></stroke>`
	end
	const messages = MessagesConfig.savedRuns
	if run.rushCount == 0 or messages == nil then
		return name
	end
	return Formatting.fill(messages.rush, {
		Tower = name,
		Index = tostring(run.rushIndex),
		Count = tostring(run.rushCount),
	})
end

const function infoText(run: SavedRun): string
	const messages = MessagesConfig.savedRuns
	if messages == nil then
		return ""
	end
	const count = run.checkpoints
	local text = Formatting.fill(messages.info, {
		Tower = towerText(run, true),
		Time = Time.formatTimer(run.time),
		Checkpoints = Formatting.fill(
			if count == 1 then messages.checkpoint else messages.checkpoints,
			{ Count = tostring(count) }
		),
	})
	const modifierCount = #ModifierRules.decode(run.modifiers)
	const modifierLine = messages.modifiers
	if modifierCount > 0 and modifierLine ~= nil then
		text ..= Formatting.fill(modifierLine, { Count = tostring(modifierCount) })
	end
	return if run.boosted then text .. messages.boosted else text
end

const function lockText(lock: SavedRunSlots.Lock): string
	const messages = MessagesConfig.savedRuns
	if messages == nil then
		return ""
	end
	const wins = lock.wins
	if wins ~= nil then
		return Formatting.fill(messages.requiresAllJumps, { Wins = tostring(wins) })
	end
	return Formatting.fill(messages.requiresPass, { Pass = lock.pass or "" })
end

const function areaName(run: SavedRun): string
	local acronym = run.tower
	if run.rushCount > 0 then
		const rush = TowersConfig.rushes[run.tower]
		acronym = if rush ~= nil then rush.towers[run.rushIndex] or acronym else acronym
	end
	const tower = TowersConfig.towers[acronym]
	for _, area in Areas.list() do
		if tower ~= nil and area.id == tower.area then
			return area.name
		end
	end
	return SavedRunSlots.towerName(acronym)
end

const function isGone(run: SavedRun): boolean
	if run.rushCount > 0 then
		return TowersConfig.rushes[run.tower] == nil
	end
	const towers = Workspace:FindFirstChild("Towers")
	return TowersConfig.towers[run.tower] == nil
		and (towers == nil or towers:FindFirstChild(run.tower) == nil)
end

const function matchesSearch(slot: number): boolean
	if search == "" then
		return true
	end
	const run = savedRuns[slot]
	local haystack = string.lower(slotName(slot))
	if run ~= nil then
		haystack ..= " " .. string.lower(run.tower .. " " .. SavedRunSlots.towerName(run.tower))
	end
	return string.find(haystack, search, 1, true) ~= nil
end

const function redraw(): ()
	const messages = MessagesConfig.savedRuns
	if messages == nil then
		return
	end
	const canSave = PlayerAttributes.currentTower(localPlayer) ~= nil
		and PlayerAttributes.runMode(localPlayer) == "AllJumps"
	for slot, row in rows do
		const lock = SavedRunSlots.lock(slot, allJumpsWins, ownsPass)
		const offered = SavedRunSlots.isOffered(slot)
		row.frame.Visible = offered and matchesSearch(slot)
		if not offered then
			continue
		end

		Instances.setTag(row.frame, Tags.locked, lock ~= nil)

		const run = savedRuns[slot]
		const held = run ~= nil
		const playerLocked = run ~= nil and run.locked
		const gone = run ~= nil and isGone(run)
		row.name.Text = slotName(slot)
		row.info.Text = if run ~= nil then infoText(run) else messages.empty
		const requirement = row.requirement
		if requirement ~= nil then
			requirement.Visible = lock ~= nil or gone
			requirement.Text = if lock ~= nil
				then lockText(lock)
				elseif gone then messages.missing
				else ""
		end
		const lockBadge = row.lockBadge
		if lockBadge ~= nil then
			lockBadge.Visible = playerLocked
		end
		row.load.Visible = held and not gone
		row.edit.Visible = held
		row.delete.Visible = held and not playerLocked
		row.save.Visible = lock == nil and not playerLocked
		row.save.Interactable = canSave
	end
end

const function say(result: Result, slot: number, named: string): ()
	const messages = MessagesConfig.savedRuns
	if messages == nil then
		return
	end
	const words = { Name = Formatting.escapeRichText(named), Slot = tostring(slot) }
	const run = savedRuns[slot]
	const good: { [string]: string } = {
		Saved = messages.saved,
		Loaded = messages.loaded,
		Deleted = messages.deleted,
		Edited = messages.edited,
	}
	const bad: { [string]: string } = {
		Locked = messages.locked,
		SlotLocked = messages.slotLocked,
		Cooldown = messages.cooldown,
		NotAllJumps = messages.notAllJumps,
		NoCheckpoint = messages.noCheckpoint,
		Empty = messages.emptySlot,
		Unavailable = messages.unavailable,
		Busy = messages.busy,
		Missing = messages.missing,
		TowerChanged = messages.towerChanged or messages.missing,
	}
	if result == "NotWithModifiers" then
		const blocking = ModifierRules.blocksSavedRuns(
			ModifierRules.decode(PlayerAttributes.modifiers(localPlayer))
		)
		const modifier = if blocking ~= nil then ModifierRules.get(blocking) else nil
		const line = messages.notWithModifiers
		if line ~= nil then
			const name = if modifier ~= nil then modifier.name else ""
			Notification.show(Formatting.fill(line, { Name = name }), nil, "Error")
		end
	elseif result == "NotInThisServer" then
		const lagFree = MessagesConfig.lagFree
		const line = if lagFree ~= nil then lagFree.savedRunNotHere else messages.missing
		const tower = if run ~= nil then Formatting.escapeRichText(run.tower) else ""
		Notification.show(Formatting.fill(line, { Tower = tower }), nil, "Error")
	elseif result == "Teleporting" then
		const area = if run ~= nil then areaName(run) else ""
		Notification.show(Formatting.fill(messages.teleporting, { Area = area }))
	elseif good[result] ~= nil then
		Notification.show(Formatting.fill(good[result], words))
	elseif bad[result] ~= nil then
		Notification.show(Formatting.fill(bad[result], words), nil, "Error")
	end
end

const function request(slot: number, invoke: () -> Result): Result?
	if requesting then
		return nil
	end
	requesting = true
	MenuUI.playClick()
	const named = slotName(slot)
	const asked, result = pcall(invoke)
	requesting = false
	const answer: Result = if asked then result :: Result else "Unavailable"
	say(answer, slot, named)
	return answer
end

const function openConfirm(title: string, body: string, action: () -> ()): ()
	const dialog = confirmDialog
	if dialog == nil then
		action()
		return
	end
	if dialog.title ~= nil then
		dialog.title.Text = title
	end
	if dialog.body ~= nil then
		dialog.body.Text = body
	end
	confirmAction = action
	dialog.frame.Visible = true
end

const function closeConfirm(): ()
	confirmAction = nil
	const dialog = confirmDialog
	if dialog ~= nil then
		dialog.frame.Visible = false
	end
end

const function saveSlot(slot: number): ()
	request(slot, function(): Result
		return BlinkClient.SavedRunSave.Invoke(slot)
	end)
end

const function loadSlot(slot: number): ()
	MenuUI.closeMenuOf(menu)
	request(slot, function(): Result
		return BlinkClient.SavedRunLoad.Invoke(slot)
	end)
end

const function deleteSlot(slot: number): ()
	request(slot, function(): Result
		return BlinkClient.SavedRunDelete.Invoke(slot)
	end)
end

const function refreshLockButton(): ()
	const messages = MessagesConfig.savedRuns
	const slot = editingSlot
	const button = lockButton
	const run = if slot ~= nil then savedRuns[slot] else nil
	if messages == nil or button == nil or run == nil then
		return
	end
	Instances.setButtonText(button, if run.locked then messages.unlock else messages.lock)
end

const function openEdit(slot: number): ()
	const dialog = editDialog
	const box = nameBox
	if dialog == nil or box == nil then
		return
	end
	editingSlot = slot
	box.Text = slotName(slot)
	refreshLockButton()
	dialog.frame.Visible = true
end

const function closeEdit(): ()
	editingSlot = nil
	const dialog = editDialog
	if dialog ~= nil then
		dialog.frame.Visible = false
	end
end

const function confirmWords(slot: number): (string, string, string)
	const messages = MessagesConfig.savedRuns
	if messages == nil then
		return "", "", ""
	end
	const name = Formatting.escapeRichText(slotName(slot))
	const run = savedRuns[slot]
	const load = if run ~= nil
		then Formatting.fill(messages.confirmLoad, {
			Name = name,
			Tower = towerText(run),
			Time = Time.formatTimer(run.time),
		})
		else ""
	return load,
		Formatting.fill(messages.confirmOverwrite, { Name = name }),
		Formatting.fill(messages.confirmDelete, { Name = name })
end

const function askOverwrite(slot: number): ()
	const messages = MessagesConfig.savedRuns
	const run = savedRuns[slot]
	const template = if messages ~= nil then messages.autoSaveOverwrite else nil
	if messages == nil or run == nil or template == nil then
		BlinkClient.SavedRunOverwriteAnswer.Fire(false)
		return
	end
	const shown = PromptDialog.show({
		title = messages.overwriteTitle or "",
		body = Formatting.fill(template, {
			Slot = tostring(slot),
			Name = Formatting.escapeRichText(run.name),
			Tower = towerText(run, true),
			Time = Time.formatTimer(run.time),
		}),
		confirm = messages.overwriteYes or "",
		cancel = messages.overwriteNo or "",
		onAnswer = function(confirmed)
			BlinkClient.SavedRunOverwriteAnswer.Fire(confirmed)
		end,
	})
	if not shown then
		BlinkClient.SavedRunOverwriteAnswer.Fire(false)
	end
end

const function buildRow(template: GuiObject, slot: number): SlotRow
	const frame = template:Clone()
	frame.Name = `Slot{slot}`
	frame.LayoutOrder = slot
	Instances.markGenerated(frame)
	const row: SlotRow = {
		frame = frame,
		name = Instances.expectLabel(frame, "SlotName", true),
		info = Instances.expectLabel(frame, "Info", true),
		requirement = Instances.findLabel(frame, "Requirement", true),
		lockBadge = Instances.findGuiObject(frame, "LockBadge", true),
		edit = Instances.expectButton(frame, "EditButton", true),
		delete = Instances.expectButton(frame, "DeleteButton", true),
		save = Instances.expectButton(frame, "SaveButton", true),
		load = Instances.expectButton(frame, "LoadButton", true),
	}

	trove:Add(row.load.Activated:Connect(function()
		const load = confirmWords(slot)
		openConfirm(slotName(slot), load, function()
			loadSlot(slot)
		end)
	end))
	trove:Add(row.save.Activated:Connect(function()
		if savedRuns[slot] == nil then
			saveSlot(slot)
			return
		end
		const _, overwrite = confirmWords(slot)
		openConfirm(slotName(slot), overwrite, function()
			saveSlot(slot)
		end)
	end))
	trove:Add(row.delete.Activated:Connect(function()
		const _, _, delete = confirmWords(slot)
		openConfirm(slotName(slot), delete, function()
			deleteSlot(slot)
		end)
	end))
	trove:Add(row.edit.Activated:Connect(function()
		MenuUI.playClick()
		openEdit(slot)
	end))
	for _, button in { row.load, row.save, row.delete, row.edit } do
		trove:Add(button.MouseEnter:Connect(MenuUI.playHover))
	end
	return row
end

const function findDialog(root: Instance, name: string): Dialog?
	const frame = Instances.findGuiObject(root, name)
	if frame == nil then
		return nil
	end
	frame.Visible = false
	return {
		frame = frame,
		title = Instances.findLabel(frame, "Title", true),
		body = Instances.findLabel(frame, "Body", true),
	}
end

const function bindDialogs(root: GuiObject): ()
	const confirm = findDialog(root, "ConfirmDialog")
	confirmDialog = confirm
	if confirm ~= nil then
		trove:Add(
			Instances.expectButton(confirm.frame, "Confirm", true).Activated:Connect(function()
				const action = confirmAction
				closeConfirm()
				if action ~= nil then
					action()
				end
			end)
		)
		trove:Add(Instances.expectButton(confirm.frame, "Cancel", true).Activated:Connect(function()
			MenuUI.playClick()
			closeConfirm()
		end))
	end

	const edit = findDialog(root, "EditDialog")
	editDialog = edit
	if edit == nil then
		return
	end
	const box = Instances.expectChild(edit.frame, "NameBox", true)
	if not box:IsA("TextBox") then
		error(`{box:GetFullName()} must be a TextBox`)
	end
	nameBox = box
	const lock = Instances.expectButton(edit.frame, "LockButton", true)
	lockButton = lock

	const function rename(): ()
		const slot = editingSlot
		if slot == nil then
			return
		end
		const typed = string.sub(box.Text, 1, 64)
		closeEdit()
		request(slot, function(): Result
			return BlinkClient.SavedRunEdit.Invoke({ slot = slot, name = typed })
		end)
	end
	trove:Add(Instances.expectButton(edit.frame, "SaveName", true).Activated:Connect(rename))
	trove:Add(box.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			rename()
		end
	end))
	trove:Add(lock.Activated:Connect(function()
		const slot = editingSlot
		const run = if slot ~= nil then savedRuns[slot] else nil
		if slot == nil or run == nil then
			return
		end
		request(slot, function(): Result
			return BlinkClient.SavedRunEdit.Invoke({ slot = slot, locked = not run.locked })
		end)
	end))
	trove:Add(Instances.expectButton(edit.frame, "Cancel", true).Activated:Connect(function()
		MenuUI.playClick()
		closeEdit()
	end))
end

function SavedRunsController.setup(root: GuiObject): ()
	if started or SavedRunSlots.config() == nil then
		return
	end
	started = true
	menu = root

	const list = Instances.expectChild(root, "List", true)
	const template = Instances.expectChild(list, "SlotTemplate")
	if not template:IsA("GuiObject") then
		error(`{template:GetFullName()} must be a GuiObject`)
	end
	template.Visible = false
	Instances.sweepGenerated(list)
	for slot = 1, SavedRunSlots.count() do
		const row = buildRow(template, slot)
		row.frame.Visible = true
		row.frame.Parent = list
		rows[slot] = row
	end

	const note = root:FindFirstChild("Note", true)
	const messages = MessagesConfig.savedRuns
	if note ~= nil and note:IsA("TextLabel") and messages ~= nil then
		note.Text = messages.note
		note.Visible = messages.note ~= ""
	end
	const searchBox = root:FindFirstChild("Search", true)
	if searchBox ~= nil and searchBox:IsA("TextBox") then
		trove:Add(searchBox:GetPropertyChangedSignal("Text"):Connect(function()
			search = string.lower(Formatting.trim(searchBox.Text))
			redraw()
		end))
	end
	bindDialogs(root)
	trove:Add(BlinkClient.SavedRunOverwritePrompt.On(askOverwrite) :: Trove.Trackable)

	for _, name in { "CurrentTower", "RunMode" } :: { PlayerAttributes.Name } do
		trove:Add(PlayerAttributes.changed(localPlayer, name):Connect(redraw))
	end
	for _, id in SavedRunSlots.passIds() do
		trove:Add(
			localPlayer:GetAttributeChangedSignal(PlayerAttributes.ownsGamePass(id)):Connect(redraw)
		)
	end
	trove:Add(root:GetPropertyChangedSignal("Visible"):Connect(function()
		if not root.Visible then
			closeConfirm()
			closeEdit()
		elseif list:IsA("ScrollingFrame") then
			list.CanvasPosition = Vector2.zero
		end
	end))
	redraw()
end

function SavedRunsController.applyPlayerData(data: AccountTypes.PlayerData): ()
	savedRuns = table.clone(data.savedRuns)
	allJumpsWins = data.allJumps
	refreshLockButton()
	if started then
		redraw()
	end
end

function SavedRunsController.destroy(): ()
	if not started then
		return
	end
	started = false
	trove:Clean()
	for _, row in rows do
		row.frame:Destroy()
	end
	table.clear(rows)
	menu = nil
	confirmDialog = nil
	editDialog = nil
	nameBox = nil
	lockButton = nil
end

return SavedRunsController
