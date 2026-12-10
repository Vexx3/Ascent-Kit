const LogService = game:GetService("LogService")
const Players = game:GetService("Players")

const AccountData = require("@Shared/Accounts/AccountData")
const AccountTypes = require("@Shared/Accounts/AccountTypes")
const Areas = require("@Shared/Teleport/Areas")
const BlinkClient = require("@SharedNetwork/BlinkClient")
const ConfigTypes = require("@Shared/ConfigTypes")
const Difficulty = require("@Shared/Towers/Difficulty")
const EconomyFeatures = require("@Shared/Shop/EconomyFeatures")
const Formatting = require("@Shared/Formatting")
const Instances = require("@Shared/Instances")
const LagFree = require("@Shared/Teleport/LagFree")
const MenuUI = require("@Client/UI/Components/MenuUI")
const MessagesConfig = require("@Config/Messages")
const Notification = require("@Client/UI/Components/Notification")
const OnlineFriends = require("@Client/Teleport/OnlineFriends")
const PersonalServerCode = require("@Shared/Teleport/PersonalServerCode")
const PersonalServerSettings = require("@Client/Teleport/PersonalServerSettings")
const Tags = require("@Shared/Tags")
const TeleportRequirements = require("@Shared/Teleport/TeleportRequirements")
const Trove = require("@Packages/trove")

type PlayerData = AccountTypes.PlayerData
type Area = ConfigTypes.TeleportArea
type World = ConfigTypes.TeleportWorld
type PlaceCard = {
	world: World,
	area: Area,
	enterButton: GuiButton,
}

const HEADSHOT_SIZE = 150

const FRIENDS_COOLDOWN = 10

const BADGE_ATTRIBUTES: { [string]: true? } = {}
for _, badgeId in TeleportRequirements.badgeIds() do
	BADGE_ATTRIBUTES[TeleportRequirements.badgeAttribute(badgeId)] = true
end

const localPlayer = Players.LocalPlayer
const trove = Trove.new()
const friendTrove = Trove.new()
const cards: { PlaceCard } = {}
local personalServerMode = false
local lagFreeBox: TextBox? = nil

local playerData: PlayerData? = nil
local started = false

local refreshFriends: (() -> ())? = nil
local loadingFriends = false
local friendsLoadedAt = -math.huge

const personalServerPass = EconomyFeatures.personalServersPass()
const personalServersFree = EconomyFeatures.personalServersFree()
const personalServersOn = EconomyFeatures.personalServersEnabled()
const offersPersonalServers = personalServersOn
	and (personalServersFree or personalServerPass ~= nil)
const _, currentArea = TeleportRequirements.findAreaByPlaceId(game.PlaceId)

const function bindHover(button: GuiButton): ()
	trove:Add(button.MouseEnter:Connect(MenuUI.playHover))
end

const function getLockReason(world: World, area: Area): string?
	if playerData == nil then
		return MessagesConfig.teleports.dataStillLoading
	end
	const lock = TeleportRequirements.getLock(localPlayer, playerData, world, area)
	return if lock ~= nil then lock.richText else nil
end

const function refreshCards(): ()
	for _, card in cards do
		const lockReason = getLockReason(card.world, card.area)
		const labels = MessagesConfig.teleportMenu
		const loading = playerData == nil
		const locked = not loading and lockReason ~= nil
		Instances.setButtonText(
			card.enterButton,
			if loading then labels.loading elseif locked then labels.locked else labels.enter
		)
		Instances.setTag(card.enterButton, Tags.locked, locked)
		card.enterButton.Interactable = not loading
	end
end

const function canOpenPersonalServer(): boolean
	if personalServersFree then
		return true
	end
	const passName = personalServerPass
	if passName == nil then
		Notification.showError(MessagesConfig.personalServers.notEnabled)
		return false
	end
	if AccountData.Client.Owns(passName) then
		return true
	end
	const success, errorMessage = AccountData.Client.PromptPurchase(passName)
	if not success then
		LogService:Warn(
			"Could not open the Personal Servers purchase prompt: {reason}",
			{ reason = tostring(errorMessage) }
		)
		Notification.showError(MessagesConfig.shop.promptFailed)
	end
	return false
end

const function lagFreeEntries(): { string }
	const box = lagFreeBox
	if box == nil or not box.Visible then
		return {}
	end
	return LagFree.split(box.Text)
end

const function lagFreeRichText(entries: { string }): string
	const parts: { string } = {}
	for _, entry in entries do
		const acronym = LagFree.match(entry)
		if acronym == nil then
			table.insert(parts, `<s>{Formatting.escapeRichText(entry)}</s>`)
		else
			const colour, outline = Difficulty.getTowerColors(acronym)
			table.insert(
				parts,
				`<font color="#{colour:ToHex()}"><stroke color="#{outline:ToHex()}" thickness="1">`
					.. `{Formatting.escapeRichText(acronym)}</stroke></font>`
			)
		end
	end
	return table.concat(parts, ", ")
end

const function setupLagFreeBox(root: Frame): ()
	const found = root:FindFirstChild("LagFreeBox", true)
	if found == nil or not found:IsA("TextBox") then
		return
	end
	const box = found
	box.Visible = false
	const messages = MessagesConfig.lagFree
	if messages == nil or not LagFree.enabled() then
		return
	end
	lagFreeBox = box
	box.ClearTextOnFocus = false
	box.PlaceholderText = messages.placeholder

	const previewFound = box:FindFirstChild("Preview")
	const preview = if previewFound ~= nil and previewFound:IsA("TextLabel")
		then previewFound
		else nil
	if preview == nil then
		return
	end
	preview.RichText = true
	const showTyped = Instances.rememberProperty(box, "TextTransparency")

	const function draw(): ()
		const entries = LagFree.split(box.Text)
		const coloured = not box:IsFocused() and #entries > 0
		preview.Text = if coloured then lagFreeRichText(entries) else ""
		preview.Visible = coloured
		if coloured then
			box.TextTransparency = 1
		else
			showTyped()
		end
	end

	trove:Add(box.Focused:Connect(draw))
	trove:Add(box.FocusLost:Connect(function()
		const entries = LagFree.split(box.Text)
		for index, entry in entries do
			entries[index] = LagFree.match(entry) or entry
		end
		box.Text = table.concat(entries, ", ")
		draw()
	end))
	trove:Add(box:GetPropertyChangedSignal("Text"):Connect(draw))
	draw()
end

const function sayLagFree(): ()
	const messages = MessagesConfig.lagFree
	const towers = LagFree.here()
	if messages ~= nil and towers ~= nil then
		Notification.show(Formatting.fill(messages.here, { Towers = LagFree.describe(towers) }), 8)
	end
end

type CardTemplates = {
	place: ImageLabel,
	sub: ImageLabel?,
}

const function readCardTemplates(firstMenu: ScrollingFrame): CardTemplates
	const subInstance = firstMenu:FindFirstChild("SubPlace")
	return {
		place = Instances.expectImage(firstMenu, "Place"),
		sub = if subInstance ~= nil and subInstance:IsA("ImageLabel")
			then subInstance :: ImageLabel
			else nil,
	}
end

const function populateWorld(menu: ScrollingFrame, world: World, templates: CardTemplates): ()
	for _, child in menu:GetChildren() do
		if (child.Name == "Place" or child.Name == "SubPlace") and child:IsA("GuiObject") then
			child.Visible = false
		end
	end

	for placeIndex, area in world.areas do
		if area.disabled == true or area.placeId <= 0 then
			continue
		end

		const source = if area.sub == true and templates.sub ~= nil
			then templates.sub
			else templates.place
		const card = source:Clone()
		Instances.markGenerated(card)
		card.Name = area.id
		card.LayoutOrder = placeIndex
		card.Image = Areas.image(area)
		Instances.setTag(card, Tags.current, area == currentArea)

		Instances.expectLabel(card, "PlaceName").Text = area.name

		const enterButton = Instances.expectButton(card, "EnterButton")
		trove:Add(enterButton.Activated:Connect(function()
			MenuUI.playClick()
			const lockReason = getLockReason(world, area)
			if lockReason ~= nil then
				Notification.showError(lockReason)
				return
			end
			if not personalServerMode then
				BlinkClient.RequestPlaceTeleport.Fire(world.id, area.id)
				return
			end
			const towers, problem = LagFree.choose(lagFreeEntries(), area)
			if towers == nil then
				Notification.showError(problem or "")
			elseif canOpenPersonalServer() then
				BlinkClient.RequestPersonalServer.Fire(world.id, area.id, towers)
			end
		end))
		bindHover(enterButton)

		table.insert(cards, {
			world = world,
			area = area,
			enterButton = enterButton,
		})
		card.Parent = menu
		card.Visible = true
		trove:Add(card)
	end
end

type OnlineFriend = OnlineFriends.OnlineFriend

const function addFriendRow(
	list: Instance,
	template: ImageLabel,
	friend: OnlineFriend,
	order: number
): ()
	const row = template:Clone()
	Instances.markGenerated(row)
	row.Name = `Friend{order}`
	row.LayoutOrder = order
	row.Image = Areas.image(friend.area)

	Instances.expectImage(row, "PlayerThumb").Image =
		Formatting.headshot(friend.userId, HEADSHOT_SIZE)
	Instances.expectLabel(row, "PlayerInfo").Text = `{friend.displayName} ({friend.area.name})`

	const here = friend.jobId == game.JobId
	const enterButton = Instances.expectButton(row, "EnterButton")
	Instances.setButtonText(
		enterButton,
		if here then MessagesConfig.teleportMenu.here else MessagesConfig.teleportMenu.enter
	)
	friendTrove:Add(enterButton.Activated:Connect(function()
		MenuUI.playClick()
		if here then
			Notification.showError(MessagesConfig.friends.alreadyHere)
			return
		end
		BlinkClient.RequestFriendTeleport.Fire({
			userId = friend.userId,
			displayName = friend.displayName,
			worldId = friend.world.id,
			areaId = friend.area.id,
			jobId = friend.jobId,
		})
	end))
	friendTrove:Add(enterButton.MouseEnter:Connect(MenuUI.playHover))

	row.Parent = list
	row.Visible = true
	friendTrove:Add(row)
end

const function setupFriends(panel: ScrollingFrame): () -> ()
	const list = Instances.expectChild(panel, "Friends", true)
	const template = Instances.expectImage(list, "Friend")
	template.Visible = false

	const info = Instances.expectLabel(panel, "InfoLabel", true)
	local hasRows = false

	const function setInfo(message: string?): ()
		info.Text = message or ""
		info.Visible = message ~= nil
	end

	const function render(friends: { OnlineFriend }, anyInGame: boolean): ()
		friendTrove:Clean()
		for order, friend in friends do
			addFriendRow(list, template, friend, order)
		end

		hasRows = #friends > 0
		if hasRows then
			setInfo(nil)
			return
		end
		setInfo(
			if anyInGame
				then MessagesConfig.friends.noneReachable
				else MessagesConfig.friends.nonePlaying
		)
	end

	const function loadAsync(): ()
		if loadingFriends or os.clock() - friendsLoadedAt < FRIENDS_COOLDOWN then
			return
		end
		if playerData == nil then
			setInfo(MessagesConfig.friends.dataStillLoading)
			return
		end

		friendsLoadedAt = os.clock()
		loadingFriends = true
		if not hasRows then
			setInfo(MessagesConfig.friends.loading)
		end

		const found = OnlineFriends.loadAsync()
		loadingFriends = false
		if not started or panel.Parent == nil then
			return
		end
		if found == nil then
			if not hasRows then
				setInfo(MessagesConfig.friends.loadFailed)
			end
			return
		end

		const friends: { OnlineFriend } = {}
		for _, friend in found do
			if getLockReason(friend.world, friend.area) == nil then
				table.insert(friends, friend)
			end
		end
		render(friends, #found > 0)
	end

	refreshFriends = function(): ()
		if panel.Visible then
			task.spawn(loadAsync)
		end
	end

	setInfo(nil)
	return function(): ()
		task.spawn(loadAsync)
	end
end

const function setupPersonalServerToggle(root: Frame): ()
	const toggle = Instances.expectButton(root, "PersonalServerToggle", true)
	toggle.Visible = offersPersonalServers
	const labels = MessagesConfig.teleportMenu

	const function draw(): ()
		const text = if personalServerMode
			then labels.personalServerOn
			else labels.personalServerOff
		Instances.setButtonText(toggle, text or labels.personalServer)
		Instances.setTag(toggle, Tags.on, personalServerMode)
		if lagFreeBox ~= nil then
			lagFreeBox.Visible = personalServerMode and offersPersonalServers
		end
	end

	trove:Add(toggle.Activated:Connect(function()
		MenuUI.playClick()
		if personalServerMode or canOpenPersonalServer() then
			personalServerMode = not personalServerMode
			draw()
		end
	end))
	bindHover(toggle)
	draw()
end

const function setupJoinByCode(panel: ScrollingFrame): ()
	const inputCode = Instances.expectTextBox(panel, "InputCode", true)
	inputCode.ClearTextOnFocus = false

	const joinCode = Instances.expectButton(panel, "JoinCode", true)
	trove:Add(joinCode.Activated:Connect(function()
		MenuUI.playClick()
		const code = PersonalServerCode.normalize(inputCode.Text)
		if code == nil then
			Notification.showError(
				Formatting.fill(
					MessagesConfig.teleportMenu.invalidCode,
					{ Length = tostring(PersonalServerCode.length) }
				)
			)
			return
		end
		inputCode.Text = code
		BlinkClient.JoinPersonalServer.Fire(code)
	end))
	bindHover(joinCode)
end

const function setupServers(
	root: Frame,
	options: ScrollingFrame,
	panels: { GuiObject },
	openPanel: (GuiObject, GuiButton) -> ()
): ()
	const panel = Instances.expectScrollingFrame(root, "ServersMenu")
	panel.Visible = false
	table.insert(panels, panel)

	if personalServersOn then
		setupJoinByCode(panel)
		PersonalServerSettings.setup(panel)
	else
		const joinByCode = panel:FindFirstChild("JoinByCode")
		if joinByCode ~= nil and joinByCode:IsA("GuiObject") then
			joinByCode.Visible = false
		end
	end
	const loadFriends = setupFriends(panel)

	const tab = Instances.expectButton(options, "Servers")
	tab.Visible = true
	trove:Add(tab.Activated:Connect(function()
		openPanel(panel, tab)
		loadFriends()
	end))
	bindHover(tab)
end

const function hideAuthoredWorlds(root: Frame, options: ScrollingFrame): ()
	for _, child in options:GetChildren() do
		if child:IsA("GuiButton") and string.match(child.Name, "^World%d+Button$") ~= nil then
			child.Visible = false
		end
	end
	for _, child in root:GetChildren() do
		if child:IsA("ScrollingFrame") and string.match(child.Name, "^World%d+Menu$") ~= nil then
			child.Visible = false
		end
	end
end

const function findOrClone(parent: Instance, name: string, template: Instance): ()
	if parent:FindFirstChild(name) ~= nil then
		return
	end
	const clone = template:Clone()
	clone.Name = name
	Instances.markGenerated(clone)
	clone.Parent = parent
	trove:Add(clone)
end

const TeleportController = {}

function TeleportController.applyPlayerData(data: PlayerData): ()
	playerData = data
	refreshCards()
	if refreshFriends ~= nil then
		refreshFriends()
	end
end

function TeleportController.setup(root: Frame): ()
	if started then
		return
	end
	started = true

	Instances.sweepGenerated(root)

	const options = Instances.expectScrollingFrame(root, "OptionsHolder")
	const firstButton = Instances.expectButton(options, "World1Button")
	const firstMenu = Instances.expectScrollingFrame(root, "World1Menu")
	const buttonTemplate = firstButton:Clone()
	const menuTemplate = firstMenu:Clone()
	const cardTemplates = readCardTemplates(firstMenu)

	hideAuthoredWorlds(root, options)

	const panels: { GuiObject } = {}
	const function openPanel(panel: GuiObject, button: GuiButton): ()
		for _, otherPanel in panels do
			if otherPanel ~= panel then
				otherPanel.Visible = false
			end
		end
		MenuUI.openFrame(panel, button, true)
	end

	local firstPanel: GuiObject? = nil
	local firstTab: GuiButton? = nil
	for worldIndex, world in TeleportRequirements.getWorlds() do
		const buttonName = `World{worldIndex}Button`
		findOrClone(options, buttonName, buttonTemplate)
		const button = Instances.expectButton(options, buttonName)
		button.LayoutOrder = worldIndex
		button.Visible = true
		Instances.setButtonText(button, world.name)

		const menuName = `World{worldIndex}Menu`
		findOrClone(root, menuName, menuTemplate)
		const menu = Instances.expectScrollingFrame(root, menuName)
		menu.Visible = worldIndex == 1
		table.insert(panels, menu)
		trove:Add(button.Activated:Connect(function()
			openPanel(menu, button)
		end))
		bindHover(button)
		populateWorld(menu, world, cardTemplates)
		if worldIndex == 1 then
			firstPanel, firstTab = menu, button
		end
	end
	if firstPanel ~= nil and firstTab ~= nil then
		MenuUI.selectFrame(firstPanel, firstTab, true)
	end

	buttonTemplate:Destroy()
	menuTemplate:Destroy()

	setupServers(root, options, panels, openPanel)
	setupLagFreeBox(root)
	setupPersonalServerToggle(root)

	const lagFreeChanged = LagFree.changed()
	if lagFreeChanged ~= nil then
		trove:Add(lagFreeChanged:Connect(sayLagFree))
	end
	sayLagFree()

	trove:Add(localPlayer.AttributeChanged:Connect(function(name)
		if BADGE_ATTRIBUTES[name] == true then
			refreshCards()
		end
	end))

	refreshCards()
end

function TeleportController.destroy(): ()
	if not started then
		return
	end
	started = false
	playerData = nil
	refreshFriends = nil
	loadingFriends = false
	friendsLoadedAt = -math.huge
	personalServerMode = false
	lagFreeBox = nil
	table.clear(cards)
	friendTrove:Clean()
	trove:Clean()
	PersonalServerSettings.destroy()
end

return TeleportController
