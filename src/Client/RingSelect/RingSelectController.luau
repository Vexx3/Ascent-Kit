const LogService = game:GetService("LogService")
const Players = game:GetService("Players")
const StarterGui = game:GetService("StarterGui")
const UserInputService = game:GetService("UserInputService")

const AccountData = require("@Shared/Accounts/AccountData")
const AccountTypes = require("@Shared/Accounts/AccountTypes")
const AreaCards = require("@Client/RingSelect/AreaCards")
const AreaLocks = require("@Client/RingSelect/AreaLocks")
const AreaProgress = require("@Client/RingSelect/AreaProgress")
const BlinkClient = require("@SharedNetwork/BlinkClient")
const ConfigTypes = require("@Shared/ConfigTypes")
const Formatting = require("@Shared/Formatting")
const Instances = require("@Shared/Instances")
const MenuUI = require("@Client/UI/Components/MenuUI")
const MessagesConfig = require("@Config/Messages")
const ProfileWatch = require("@Shared/Accounts/ProfileWatch")
const RingCamera = require("@Client/RingSelect/RingCamera")
const RingCoreGui = require("@Client/RingSelect/RingCoreGui")
const RingLayout = require("@Shared/RingSelect/RingLayout")
const RingLighting = require("@Client/RingSelect/RingLighting")
const RingLists = require("@Client/RingSelect/RingLists")
const RingLoading = require("@Client/RingSelect/RingLoading")
const RingSelectConfig = require("@Config/RingSelect")
const RingSettings = require("@Client/RingSelect/RingSettings")
const RingSounds = require("@Client/RingSelect/RingSounds")
const RingTransition = require("@Client/RingSelect/RingTransition")
const Screens = require("@Client/UI/Screens")
const Tags = require("@Shared/Tags")
const TeleportRequirements = require("@Shared/Teleport/TeleportRequirements")
const TextFit = require("@Client/UI/TextFit")
const Theme = require("@Client/UI/Theme")
const Trove = require("@Packages/trove")

type Area = ConfigTypes.TeleportArea
type PlayerData = AccountTypes.PlayerData
type World = ConfigTypes.TeleportWorld

type Refs = {
	gui: ScreenGui,
	list: ScrollingFrame,
	template: Frame,
	worldLabel: TextLabel,
	leftButton: GuiButton,
	rightButton: GuiButton,
	playButton: GuiButton,
	progress: AreaProgress.Refs,
	locks: AreaLocks.Refs,
	totalBeaten: TextLabel,
}

const PLAYER_DATA_WAIT_TIMEOUT = 120
const SCREEN_WAIT_TIMEOUT = 10

const COMPLETION_ROOTS = {
	"completedTowers",
	"completedAjTowers",
	"completedTowerRushes",
	"elo",
}

const BADGE_ATTRIBUTES: { [string]: true? } = {}
for _, badgeId in TeleportRequirements.badgeIds() do
	BADGE_ATTRIBUTES[TeleportRequirements.badgeAttribute(badgeId)] = true
end

const localPlayer = Players.LocalPlayer
const trove = Trove.new()
const rowTrove = Trove.new()

local worlds: { World } = {}
local rows: { AreaCards.Row } = {}

local worldIndex = 1
local cardIndex = 1
local onSub = false

local refs: Refs? = nil
local playerData: PlayerData? = nil
local shownAreaId: string? = nil
local started = false
local switchingWorlds = false

const RingSelectController = {}

const function currentWorld(): World?
	return worlds[worldIndex]
end

const function currentArea(): Area?
	const row = rows[cardIndex]
	return if row ~= nil then RingLayout.selected(row.card, onSub) else nil
end

const function updateTotal(screen: Refs): ()
	const beaten, total = RingLayout.totalProgress(playerData)
	screen.totalBeaten.Text = Formatting.fill(
		MessagesConfig.ringSelect.totalBeaten,
		{ Beaten = tostring(beaten), Total = tostring(total) }
	)
end

const function refresh(immediate: boolean?): ()
	const screen = refs
	if screen == nil then
		return
	end

	const world = currentWorld()
	const area = currentArea()
	screen.worldLabel.Text = if world ~= nil then world.name else ""
	screen.leftButton.Visible = #worlds > 1
	screen.rightButton.Visible = #worlds > 1

	AreaCards.highlight(rows, cardIndex, onSub)
	AreaCards.scrollTo(screen.list, rows, cardIndex)
	if world ~= nil then
		AreaCards.showStanding(rows, playerData, function(shown)
			return playerData ~= nil and AreaLocks.reason(playerData, world, shown) ~= nil
		end)
	end

	if world == nil or area == nil then
		AreaProgress.apply(screen.progress, "", playerData)
		AreaLocks.apply(screen.locks, nil)
		Instances.setTag(screen.playButton, Tags.locked, false)
		Instances.setButtonText(screen.playButton, MessagesConfig.ringSelect.noAreas)
		return
	end

	AreaProgress.apply(screen.progress, area.id, playerData)

	const reason = AreaLocks.reason(playerData, world, area)
	AreaLocks.apply(screen.locks, AreaLocks.progress(playerData, world, area))
	Instances.setTag(screen.playButton, Tags.locked, playerData ~= nil and reason ~= nil)
	Instances.setButtonText(
		screen.playButton,
		if playerData == nil
			then MessagesConfig.ringSelect.waiting
			elseif reason ~= nil then MessagesConfig.ringSelect.locked
			else MessagesConfig.ringSelect.play
	)

	if area.id ~= shownAreaId then
		if shownAreaId ~= nil and immediate ~= true then
			RingSounds.playSwitch()
		end
		shownAreaId = area.id
	end
	RingCamera.show(area.id, immediate)
	RingLighting.apply(area.id, immediate)
end

const function rebuildWorld(immediate: boolean?): ()
	const screen = refs
	if screen == nil then
		return
	end

	rowTrove:Clean()
	const world = currentWorld()
	rows = if world ~= nil
		then AreaCards.build(screen.list, screen.template, world, function(index, sub)
			cardIndex = index
			onSub = sub
			refresh()
		end)
		else {}

	for _, row in rows do
		rowTrove:Add(row.frame)
	end

	cardIndex = math.clamp(cardIndex, 1, math.max(#rows, 1))
	onSub = false
	refresh(immediate)
end

const function stepWorldAsync(delta: number): ()
	if switchingWorlds then
		return
	end

	const count = math.max(#worlds, 1)
	const target = (worldIndex - 1 + delta) % count + 1
	if target == worldIndex then
		return
	end

	switchingWorlds = true
	RingSounds.playSwitch()
	RingTransition.coverAsync()
	worldIndex = target
	cardIndex = 1
	rebuildWorld(true)
	RingTransition.holdAsync()
	RingTransition.revealAsync()
	switchingWorlds = false
end

const function stepWorld(delta: number): ()
	task.spawn(stepWorldAsync, delta)
end

const function stepArea(delta: number): ()
	const target = math.clamp(cardIndex + delta, 1, math.max(#rows, 1))
	if target == cardIndex then
		return
	end
	cardIndex = target
	onSub = false
	refresh()
end

const function setSub(wantSub: boolean): ()
	const row = rows[cardIndex]
	if row == nil or onSub == wantSub then
		return
	end
	if wantSub and row.card.sub == nil then
		return
	end
	onSub = wantSub
	refresh()
end

const function play(): ()
	const screen = refs
	const world = currentWorld()
	const area = currentArea()
	if screen == nil or world == nil or area == nil then
		return
	end

	if AreaLocks.reason(playerData, world, area) ~= nil then
		MenuUI.playError()
		AreaLocks.apply(screen.locks, AreaLocks.progress(playerData, world, area))
		return
	end

	BlinkClient.RequestPlaceTeleport.Fire(world.id, area.id)
end

const function bindKeys(): ()
	const keys = RingSelectConfig.keys
	const actions: { [string]: () -> () } = {}

	const function bind(names: { string }, action: () -> ()): ()
		for _, name in names do
			if Enum.KeyCode:FromName(name) == nil then
				warn(
					`Config > RingSelect: "{name}" is not an Enum.KeyCode name, so nothing is bound to it.`
				)
				continue
			end
			if actions[name] ~= nil then
				warn(`Config > RingSelect: "{name}" drives two actions, and the first one wins.`)
				continue
			end
			actions[name] = action
		end
	end

	bind(keys.worldBack, function()
		stepWorld(-1)
	end)
	bind(keys.worldForward, function()
		stepWorld(1)
	end)
	bind(keys.areaBack, function()
		stepArea(-1)
	end)
	bind(keys.areaForward, function()
		stepArea(1)
	end)
	bind(keys.selectMain, function()
		setSub(false)
	end)
	bind(keys.selectSub, function()
		setSub(true)
	end)
	bind(keys.play, function()
		RingSounds.playButton()
		play()
	end)

	trove:Add(UserInputService.InputBegan:Connect(function(input, processed)
		if processed or RingLoading.isBusy() then
			return
		end
		const action = actions[input.KeyCode.Name]
		if action ~= nil then
			action()
		end
	end))
end

const function applyPlayerData(data: PlayerData): ()
	playerData = data
	if const screen = refs then
		updateTotal(screen)
	end
	refresh()
end

const function loadAsync(): ()
	const Data = AccountData.Client
	if Data.WaitForData(PLAYER_DATA_WAIT_TIMEOUT) then
		trove:Add(Data.settings.ringSelectDetailedProgress.Observe(function(detailed)
			RingSettings.applySaved(detailed == true)
		end) :: Trove.Trackable)
		trove:Add(
			Data.settings.musicVolume.Observe(RingSettings.applySavedVolume) :: Trove.Trackable
		)
		trove:Add(Data.settings.uiScale.Observe(Theme.setScale) :: Trove.Trackable)
		trove:Add(Data.settings.reduceMotion.Observe(Theme.setReducedMotion) :: Trove.Trackable)
		trove:Add(ProfileWatch.group(Data, COMPLETION_ROOTS, function()
			applyPlayerData((Data.Get() :: unknown) :: PlayerData)
		end) :: Trove.Trackable)
	else
		LogService:Warn("Ring Select: player data never arrived, so every ring reads as locked.")
	end

	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	RingLoading.finishAsync()
end

--[=[
	The screen, copied into PlayerGui here: with `CharacterAutoLoads` off Roblox
	never copies StarterGui, and with it on a second copy would draw twice.
]=]
const function screenAsync(): ScreenGui?
	if Players.CharacterAutoLoads then
		return Screens.waitForAsync("RingSelect")
	end

	const playerGui = Screens.playerGuiAsync()
	const existing = playerGui:FindFirstChild("RingSelect")
	if existing ~= nil and existing:IsA("ScreenGui") then
		return existing
	end

	const template = StarterGui:WaitForChild("RingSelect", SCREEN_WAIT_TIMEOUT)
	if template == nil or not template:IsA("ScreenGui") then
		return nil
	end

	const copy = template:Clone()
	copy.Parent = playerGui
	return copy
end

const function readRefsAsync(): Refs?
	const screen = screenAsync()
	if screen == nil then
		warn("Ring Select: this place has no StarterGui > RingSelect, so there is nothing to draw.")
		return nil
	end

	const leftBar = Instances.expectFrame(screen, "LeftBar", true)
	const logo = screen:FindFirstChild("Logo", true)
	if logo ~= nil and logo:IsA("ImageLabel") and logo.Image == "" then
		logo.Visible = false
	end
	const list = Instances.expectScrollingFrame(leftBar, "AreaList")

	return {
		gui = screen,
		list = list,
		template = Instances.expectFrame(list, "AreaFrame"),
		worldLabel = Instances.expectLabel(leftBar, "WorldLabel"),
		leftButton = Instances.expectButton(leftBar, "LeftButton"),
		rightButton = Instances.expectButton(leftBar, "RightButton"),
		playButton = Instances.expectButton(leftBar, "PlayButton"),
		progress = AreaProgress.read(Instances.expectFrame(screen, "TopRightBar")),
		locks = AreaLocks.read(screen),
		totalBeaten = Instances.expectLabel(screen, "TotalBeaten"),
	}
end

function RingSelectController.startAsync(): ()
	if started then
		return
	end
	started = true

	const screen = readRefsAsync()
	if screen == nil then
		return
	end
	refs = screen

	worlds = TeleportRequirements.getWorlds()
	if #worlds == 0 then
		warn("Ring Select: Config > Worlds has no playable World, so the list is empty.")
	end

	task.spawn(Theme.startAsync, { "RingSelect" })
	TextFit.start()
	trove:Add(screen.leftButton.Activated:Connect(function()
		stepWorld(-1)
	end))
	trove:Add(screen.rightButton.Activated:Connect(function()
		stepWorld(1)
	end))
	trove:Add(screen.playButton.Activated:Connect(play))

	trove:Add(localPlayer.AttributeChanged:Connect(function(name)
		if BADGE_ATTRIBUTES[name] == true then
			refresh()
		end
	end))

	trove:Add(BlinkClient.ClientNotification.On(function(message, _, kind)
		if kind == "Error" then
			MenuUI.playError()
		end
		RingLoading.waitAsync()
		if RingLists.showMessage(message) then
			return
		end
		AreaLocks.flash(screen.locks, message)
	end) :: Trove.Trackable)
	trove:Add(BlinkClient.TeleportProgress.On(function(notice)
		if notice.stage == "Starting" then
			RingLoading.showTeleport(notice.destination)
		else
			RingLoading.teleportFailedAsync()
		end
	end) :: Trove.Trackable)

	MenuUI.start()
	RingLists.setup(Instances.expectFrame(screen.gui, "TopRightBar"), {
		playerData = function()
			return playerData
		end,
		destination = function()
			return currentWorld(), currentArea()
		end,
		notify = function(message)
			MenuUI.playError()
			AreaLocks.flash(screen.locks, message)
		end,
	})
	RingSettings.start(screen.gui, function(detailed)
		AreaProgress.setDetailed(screen.progress, detailed)
	end)

	RingSounds.start(screen.gui)
	bindKeys()
	RingCoreGui.start()
	RingTransition.start(screen.gui)
	RingCamera.start()
	RingLighting.start()
	updateTotal(screen)
	rebuildWorld(true)

	RingLoading.show(screen.gui)
	trove:Add(task.defer(loadAsync))
end

function RingSelectController.destroy(): ()
	trove:Clean()
	rowTrove:Clean()
	AreaProgress.destroy()
	RingCamera.destroy()
	RingCoreGui.destroy()
	RingLighting.destroy()
	RingLists.destroy()
	RingLoading.destroy()
	RingSettings.destroy()
	RingSounds.destroy()
	RingTransition.destroy()
	rows = {}
	shownAreaId = nil
	refs = nil
	playerData = nil
	started = false
end

return RingSelectController
