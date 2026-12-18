const Players = game:GetService("Players")
const RunService = game:GetService("RunService")

const AccountData = require("@Shared/Accounts/AccountData")
const AccountTypes = require("@Shared/Accounts/AccountTypes")
const BlinkClient = require("@SharedNetwork/BlinkClient")
const Details = require("@Client/Towers/Completions/Details")
const Formatting = require("@Shared/Formatting")
const Instances = require("@Shared/Instances")
const List = require("@Client/Towers/Completions/List")
const MenuUI = require("@Client/UI/Components/MenuUI")
const MessagesConfig = require("@Config/Messages")
const Tags = require("@Shared/Tags")
const TicketCooldowns = require("@Client/Towers/Completions/TicketCooldowns")
const Trove = require("@Packages/trove")

type CompletionData = AccountTypes.CompletionData
type SortMode = List.SortMode

type Controls = {
	areaButton: GuiButton,
	difficultyButton: GuiButton,
	usernameBox: TextBox,
	lookupButton: GuiButton,
}

type Notice = {
	frame: Frame,
	info: TextLabel,
	closeButton: GuiButton,
}

const LOOKUP_TIMEOUT = 15

const CompletionsController = {}
const player = Players.LocalPlayer
const trove = Trove.new()

local renderer: List.Renderer? = nil
local controls: Controls? = nil
local notice: Notice? = nil
local detailsScrim: GuiObject? = nil
local defaultPlayerButton: GuiButton? = nil
local cachedData: CompletionData? = nil
local localCompletionData: CompletionData? = nil
local currentSortMode: SortMode = "Areas"
local viewingUserId = player.UserId
local viewingUserName = player.Name
local extended = false
local started = false
local lookingUp: string? = nil
local waitingForLocalData = false
local visible = false
local needsRender = false

const function getUserIdFromUsernameAsync(username: string): number?
	const success, userId = pcall(function()
		return Players:GetUserIdFromNameAsync(username)
	end)
	return if success then userId else nil
end

const function showNotification(message: string, canClose: boolean): ()
	const current = notice
	if current == nil then
		return
	end

	current.info.Text = message
	current.closeButton.Visible = canClose
	current.frame.Visible = true
	if canClose then
		MenuUI.playError()
	end
end

const function hideNotification(): ()
	if notice ~= nil then
		notice.frame.Visible = false
	end
end

const function updateSortVisuals(): ()
	const current = controls
	if current == nil then
		return
	end

	Instances.setTag(current.areaButton, Tags.selected, currentSortMode == "Areas")
	Instances.setTag(current.difficultyButton, Tags.selected, currentSortMode == "Difficulties")
end

const function refresh(): ()
	needsRender = not visible
	if needsRender then
		return
	end
	if defaultPlayerButton ~= nil then
		defaultPlayerButton.Visible = viewingUserId ~= player.UserId
	end

	const data = cachedData
	const activeRenderer = renderer
	if data == nil or activeRenderer == nil then
		return
	end

	activeRenderer.render(data, currentSortMode, extended, viewingUserName, viewingUserId)
end

const function returnToLocalPlayer(): ()
	lookingUp = nil
	viewingUserId = player.UserId
	viewingUserName = player.Name
	cachedData = localCompletionData
	waitingForLocalData = cachedData == nil
	if controls ~= nil then
		controls.usernameBox.Text = ""
	end
	if detailsScrim ~= nil then
		detailsScrim.Visible = false
	end
	hideNotification()
	refresh()
	if cachedData == nil then
		showNotification(MessagesConfig.completions.loadingOwn, false)
	end
end

const function loadPlayerCompletionsAsync(username: string): ()
	const targetId = getUserIdFromUsernameAsync(username)
	if lookingUp ~= username then
		return
	end

	local success, data = true, nil
	if targetId ~= nil and targetId ~= player.UserId and targetId ~= viewingUserId then
		success, data = pcall(function()
			return BlinkClient.GetCompletionData.Invoke(targetId)
		end)
		if lookingUp ~= username then
			return
		end
	end
	lookingUp = nil

	if targetId == nil then
		showNotification(
			Formatting.fill(MessagesConfig.completions.noSuchPlayer, { Name = username }),
			true
		)
	elseif targetId == player.UserId then
		returnToLocalPlayer()
	elseif targetId == viewingUserId then
		hideNotification()
		refresh()
	elseif not success then
		showNotification(MessagesConfig.completions.failed, true)
	elseif data == nil then
		showNotification(
			Formatting.fill(MessagesConfig.completions.noData, { Name = username }),
			true
		)
	else
		viewingUserId = targetId
		viewingUserName = username
		cachedData = data
		if detailsScrim ~= nil then
			detailsScrim.Visible = false
		end
		hideNotification()
		refresh()
	end
end

function CompletionsController.update(data: CompletionData): ()
	localCompletionData = data
	if viewingUserId ~= player.UserId then
		return
	end

	cachedData = data
	if waitingForLocalData then
		waitingForLocalData = false
		hideNotification()
	end
	refresh()
end

const function bindSortButtons(activeControls: Controls): ()
	const function sortBy(mode: SortMode): ()
		MenuUI.playClick()
		if mode == currentSortMode then
			return
		end
		currentSortMode = mode
		updateSortVisuals()
		refresh()
	end
	trove:Add(activeControls.areaButton.Activated:Connect(function()
		sortBy("Areas")
	end))
	trove:Add(activeControls.difficultyButton.Activated:Connect(function()
		sortBy("Difficulties")
	end))
end

const function bindLookup(activeControls: Controls): ()
	const function lookUp(): ()
		waitingForLocalData = false
		const username = Formatting.trim(activeControls.usernameBox.Text)
		if username == "" or string.lower(username) == string.lower(player.Name) then
			returnToLocalPlayer()
			return
		end

		showNotification(MessagesConfig.completions.loading, false)
		lookingUp = username
		task.spawn(loadPlayerCompletionsAsync, username)
		task.delay(LOOKUP_TIMEOUT, function()
			if lookingUp == username then
				lookingUp = nil
				showNotification(MessagesConfig.completions.failed, true)
			end
		end)
	end
	trove:Add(activeControls.lookupButton.Activated:Connect(function()
		MenuUI.playClick()
		lookUp()
	end))
	trove:Add(activeControls.usernameBox.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			lookUp()
		end
	end))
end

function CompletionsController.setExtended(enabled: boolean): ()
	if enabled == extended then
		return
	end
	extended = enabled
	refresh()
end

function CompletionsController.setup(menuFrame: Frame): ()
	if started then
		return
	end
	started = true
	TicketCooldowns.start()

	const header = Instances.expectFrame(menuFrame, "Header")
	const activeControls: Controls = {
		areaButton = Instances.expectButton(header, "AreaButton", true),
		difficultyButton = Instances.expectButton(header, "DifficultyButton", true),
		usernameBox = Instances.expectTextBox(header, "UsernameBox", true),
		lookupButton = Instances.expectButton(header, "LookupButton", true),
	}
	activeControls.usernameBox.ClearTextOnFocus = false
	const noticeFrame = Instances.expectFrame(menuFrame, "NotificationFrame")
	const activeNotice: Notice = {
		frame = noticeFrame,
		info = Instances.expectLabel(noticeFrame, "InfoLabel"),
		closeButton = Instances.expectButton(noticeFrame, "CloseButton"),
	}
	const scrim = Instances.expectFrame(menuFrame, "DetailsScrim")
	const details = Instances.expectScrollingFrame(scrim, "DetailsFrame")
	const activeRenderer = List.new(menuFrame)

	controls = activeControls
	notice = activeNotice
	detailsScrim = scrim
	trove:Add(Details.fit(details) :: Trove.Trackable)
	renderer = activeRenderer
	const defaultButton = header:FindFirstChild("DefaultPlayer")
	if defaultButton ~= nil and defaultButton:IsA("GuiButton") then
		defaultPlayerButton = defaultButton
		defaultButton.Visible = false
		trove:Add(defaultButton.Activated:Connect(returnToLocalPlayer))
	end

	bindSortButtons(activeControls)

	trove:Add(AccountData.Client.OnLeaderboard:Connect(function(name)
		if name == "Elo" and visible then
			activeRenderer.updateElo()
		end
	end))

	bindLookup(activeControls)

	trove:Add(activeNotice.closeButton.Activated:Connect(function()
		noticeFrame.Visible = false
	end))

	trove:Add(Instances.expectButton(details, "Close", true).Activated:Connect(function()
		MenuUI.playClick()
		scrim.Visible = false
	end))

	const animations = trove:Extend()
	updateSortVisuals()
	needsRender = true
	MenuUI.observeVisibility(trove, menuFrame, function(shown)
		visible = shown
		animations:Clean()
		if not shown then
			return
		end
		if needsRender then
			refresh()
		else
			activeRenderer.updateElo()
		end
		animations:Add(RunService.Heartbeat:Connect(function()
			activeRenderer.updateRainbow()
			activeRenderer.updateCooldown()
		end))
	end)
end

function CompletionsController.destroy(): ()
	if not started then
		return
	end
	started = false
	visible = false
	needsRender = false
	lookingUp = nil
	if defaultPlayerButton ~= nil then
		defaultPlayerButton.Visible = false
	end

	trove:Clean()
	if renderer ~= nil then
		renderer.destroy()
	end

	renderer = nil
	controls = nil
	notice = nil
	detailsScrim = nil
	defaultPlayerButton = nil
	cachedData = nil
	localCompletionData = nil
	waitingForLocalData = false
	currentSortMode = "Areas"
	viewingUserId = player.UserId
	viewingUserName = player.Name
end

return CompletionsController
