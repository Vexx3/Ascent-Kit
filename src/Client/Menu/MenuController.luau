const Players = game:GetService("Players")
const TweenService = game:GetService("TweenService")
const UserInputService = game:GetService("UserInputService")

const AccountTypes = require("@Shared/Accounts/AccountTypes")
const AllJumpsPanel = require("@Client/Towers/AllJumps/AllJumpsPanel")
const BlinkClient = require("@SharedNetwork/BlinkClient")
const CompletionsController = require("@Client/Towers/Completions/CompletionsController")
const ConfigTypes = require("@Shared/ConfigTypes")
const Confirmations = require("@Client/Settings/Confirmations")
const CosmeticPreview = require("@Client/Cosmetics/CosmeticPreview")
const CosmeticTypes = require("@Shared/Cosmetics/CosmeticTypes")
const CosmeticsMenu = require("@Client/Cosmetics/CosmeticsMenu")
const CreditsController = require("@Client/Credits/CreditsController")
const EconomyFeatures = require("@Shared/Shop/EconomyFeatures")
const EditUILayoutController = require("@Client/EditUILayout/EditUILayoutController")
const Formatting = require("@Shared/Formatting")
const InputActions = require("@Client/Settings/InputActions")
const Instances = require("@Shared/Instances")
const LeaderboardsController = require("@Client/Leaderboards/LeaderboardsController")
const MenuUI = require("@Client/UI/Components/MenuUI")
const MessagesConfig = require("@Config/Messages")
const ModifierRules = require("@Shared/Modifiers/ModifierRules")
const ModifiersMenu = require("@Client/Modifiers/ModifiersMenu")
const Notification = require("@Client/UI/Components/Notification")
const PlayerAttributes = require("@Shared/PlayerAttributes")
const ProjectConfig = require("@Config/Project")
const PromptDialog = require("@Client/UI/Components/PromptDialog")
const RunController = require("@Client/Towers/RunController")
const SavedRunSlots = require("@Shared/SavedRuns/SavedRunSlots")
const SavedRunsController = require("@Client/SavedRuns/SavedRunsController")
const Screens = require("@Client/UI/Screens")
const SettingsController = require("@Client/Settings/Menu/SettingsController")
const SettingsTabs = require("@Client/Settings/Menu/SettingsTabs")
const ShopController = require("@Client/Shop/ShopController")
const Spectate = require("@Client/Towers/Spectate")
const Tags = require("@Shared/Tags")
const TeleportController = require("@Client/Teleport/TeleportController")
const Theme = require("@Client/UI/Theme")
const TicketsDisplay = require("@Client/Shop/TicketsDisplay")
const TowerTypes = require("@Shared/Towers/TowerTypes")
const Trove = require("@Packages/trove")
const WarnOnce = require("@Client/UI/WarnOnce")

type PlayerData = AccountTypes.PlayerData
type Settings = ConfigTypes.Settings
type MenuAction = "Exit" | "Restart" | "ResetObjects" | "AllJumps" | "Practice" | "Rejoin" | "Hub"
const BUTTON_ACTIONS: { [string]: MenuAction } = {
	ExitButton = "Exit",
	RestartButton = "Restart",
	ResetCOs = "ResetObjects",
	AllJumpButton = "AllJumps",
	PracticeButton = "Practice",
	RejoinButton = "Rejoin",
	HubButton = "Hub",
}
const MODE_BUTTONS: { [string]: TowerTypes.PlayerMode } = {
	AllJumpButton = "AllJumps",
	PracticeButton = "Practice",
}
const TILE_DRIFT = TweenInfo.new(20, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1)
type MenuRefs = {
	gui: ScreenGui,
	hud: ScreenGui,
	main: Frame,
	buttonsHolder: Frame,
	stopPreviewButton: GuiButton?,
	menuButton: GuiButton?,
	closeButton: GuiButton?,
	spectateButton: GuiButton?,
	buttons: Frame,
	menus: Frame,
	completions: Frame?,
	cosmetics: GuiObject?,
	leaderboards: GuiObject?,
	modifiers: GuiObject?,
	savedRuns: GuiObject?,
	shop: Frame?,
	settings: Frame?,
	teleport: Frame?,
	restartButton: GuiButton?,
	exitButton: GuiButton?,
	resetObjectsButton: GuiButton?,
	placeVersionLabel: TextLabel?,
}

const localPlayer = Players.LocalPlayer
const trove = Trove.new()
local started = false
local openedOnce = false
local inTower = false

const warnMissing = WarnOnce.forPrefix("MenuController:")

const function menuFrame(menus: Frame, name: string): Frame?
	const child = menus:FindFirstChild(name)
	if child == nil then
		warnMissing(name, `{menus:GetFullName()} has no {name}, so that menu does nothing.`)
		return nil
	end
	if not child:IsA("Frame") then
		warnMissing(name, `{child:GetFullName()} must be a Frame, so that menu does nothing.`)
		return nil
	end
	return child
end

const function setupMenu(name: string, setup: () -> ()): ()
	xpcall(setup, function(problem)
		warn(`MenuController: the {name} menu is off for this session -- {tostring(problem)}`)
		warn(debug.traceback(nil, 2))
	end)
end

const function menuButtonOrWarn(root: Instance, name: string): GuiButton?
	const button = Instances.findButton(root, name)
	if button == nil then
		warnMissing(name, `{root:GetFullName()} has no GuiButton named {name}.`)
	end
	return button
end

const function resolveRefsAsync(): MenuRefs
	const gui = Screens.waitForAsync("MainMenu")
	assert(gui ~= nil, "PlayerGui.MainMenu must exist and be a ScreenGui")
	const hud = Screens.waitForAsync("HUD")
	assert(hud ~= nil, "PlayerGui.HUD must exist and be a ScreenGui")

	const buttonHolder = Instances.expectFrame(hud, "ButtonsHolder")
	const main = Instances.expectFrame(gui, "Main")
	const buttons = Instances.expectFrame(main, "ButtonsContainer")
	const menus = Instances.expectFrame(main, "MenusContainer")

	return {
		gui = gui,
		hud = hud,
		main = main,
		buttonsHolder = buttonHolder,
		stopPreviewButton = Instances.findButton(gui, "StopPreview", true),
		menuButton = menuButtonOrWarn(buttonHolder, "MenuButton"),
		closeButton = Instances.findButton(main, "CloseButton"),
		spectateButton = Instances.findButton(buttonHolder, "SpectateButton"),
		buttons = buttons,
		menus = menus,
		completions = menuFrame(menus, "CompletionsMenu"),
		cosmetics = Instances.findGuiObject(menus, "CosmeticsMenu"),
		leaderboards = Instances.findGuiObject(menus, "LeaderboardsMenu"),
		modifiers = Instances.findGuiObject(menus, "ModifiersMenu"),
		savedRuns = Instances.findGuiObject(menus, "SavedRunsMenu"),
		shop = menuFrame(menus, "ShopMenu"),
		settings = menuFrame(menus, "SettingsMenu"),
		teleport = menuFrame(menus, "TeleportMenu"),
		restartButton = Instances.findButton(buttons, "RestartButton", true),
		exitButton = Instances.findButton(buttons, "ExitButton", true),
		resetObjectsButton = Instances.findButton(buttons, "ResetCOs", true),
		placeVersionLabel = Instances.findLabel(hud, "PlaceVersionLabel", true)
			or Instances.findLabel(main, "PlaceVersionLabel", true),
	}
end

const function matchSpectatorTextSize(refs: MenuRefs): ()
	const version = refs.placeVersionLabel
	const label = Instances.findLabel(refs.hud, "SpectatorsLabel", true)
	if version == nil or label == nil then
		return
	end
	const styled = version:GetStyled("TextSize")
	label.TextSize = if type(styled) == "number" then styled else version.TextSize
	label.TextScaled = false
	label.AutomaticSize = Enum.AutomaticSize.XY
end

const function updateGroups(refs: MenuRefs): ()
	for _, group in refs.buttons:GetDescendants() do
		if not group:IsA("GuiObject") or string.match(group.Name, "Group$") == nil then
			continue
		end
		local anyShown = false
		for _, child in group:GetChildren() do
			if child:IsA("GuiButton") and child.Visible then
				anyShown = true
				break
			end
		end
		group.Visible = anyShown
	end
end

const function canResetObjects(): boolean
	return inTower and PlayerAttributes.runMode(localPlayer) ~= "Normal"
end

const function updateTowerControls(refs: MenuRefs, nowInTower: boolean): ()
	inTower = nowInTower
	if refs.restartButton ~= nil then
		refs.restartButton.Visible = nowInTower
	end
	if refs.exitButton ~= nil then
		refs.exitButton.Visible = nowInTower
	end
	if refs.resetObjectsButton ~= nil then
		refs.resetObjectsButton.Visible = canResetObjects()
	end
	const mode = PlayerAttributes.runMode(localPlayer)
	for buttonName, buttonMode in MODE_BUTTONS do
		const button = Instances.findButton(refs.buttons, buttonName, true)
		if button ~= nil then
			button.Visible = nowInTower
				and (
					buttonMode ~= "Practice"
					or PlayerAttributes.currentTowerRush(localPlayer) == nil
				)
			Instances.setTag(button, Tags.active, mode == buttonMode)
		end
	end
	updateGroups(refs)
end

const function runAction(refs: MenuRefs, action: MenuAction): ()
	if action == "Exit" then
		BlinkClient.RequestExitTower.Fire()
	elseif action == "Restart" then
		BlinkClient.RequestRestart.Fire()
	elseif action == "ResetObjects" then
		BlinkClient.RequestResetClientObjects.Fire()
	elseif action == "AllJumps" then
		BlinkClient.SetAllJumpsMode.Fire(PlayerAttributes.runMode(localPlayer) ~= "AllJumps")
	elseif action == "Practice" then
		BlinkClient.SetPracticeMode.Fire(PlayerAttributes.runMode(localPlayer) ~= "Practice")
	elseif action == "Rejoin" then
		BlinkClient.RequestRejoin.Fire()
	else
		BlinkClient.RequestReturnToHub.Fire()
	end
	MenuUI.setVisible(refs.main, false)
end

const function bindAction(refs: MenuRefs, button: GuiButton, action: MenuAction): ()
	trove:Add(button.Activated:Connect(function()
		MenuUI.playClick()
		const confirmations = MessagesConfig.confirmations
		const mode = PlayerAttributes.runMode(localPlayer)
		const leavingMode = (action == "Practice" and mode == "Practice")
			or (action == "AllJumps" and mode == "AllJumps")
		const modeQuestion = if confirmations == nil or not inTower
			then nil
			elseif leavingMode then confirmations.modeOff
			elseif action == "Practice" then confirmations.practiceOn or {
				title = confirmations.modeOn.title,
				body = "You keep your position and timer. This attempt can no longer earn a win.",
				confirm = confirmations.modeOn.confirm,
			}
			else confirmations.modeOn
		const question = if confirmations == nil
			then nil
			elseif action == "Restart" then confirmations.restart
			elseif action == "Exit" then confirmations.exit
			elseif action == "Rejoin" then confirmations.rejoin
			elseif action == "Hub" then confirmations.hub
			elseif action == "Practice" or action == "AllJumps" then modeQuestion
			else nil
		if confirmations == nil or question == nil or not Confirmations.enabled() then
			runAction(refs, action)
			return
		end
		const words =
			{ TowerWord = ProjectConfig.towerWord, Mode = Instances.getButtonText(button) }
		const asked = PromptDialog.show({
			title = Formatting.fill(question.title, words),
			body = Formatting.fill(question.body, words),
			confirm = question.confirm,
			cancel = confirmations.cancel,
			danger = true,
			onAnswer = function(confirmed)
				if confirmed then
					runAction(refs, action)
				end
			end,
		})
		if not asked then
			runAction(refs, action)
		end
	end))
end

const function applyTowerWord(refs: MenuRefs): ()
	const word = ProjectConfig.towerWord
	const exitButton = refs.exitButton
	if exitButton ~= nil then
		Instances.setButtonText(
			exitButton,
			Formatting.fill(MessagesConfig.towers.exit, { TowerWord = word })
		)
	end

	const settings = refs.settings
	const loadingRow = if settings ~= nil
		then settings:FindFirstChild("LoadingBehavior", true)
		else nil
	const loadingLabel = if loadingRow ~= nil
		then loadingRow:FindFirstChild("SettingsName")
		else nil
	if loadingLabel ~= nil and loadingLabel:IsA("TextLabel") then
		loadingLabel.Text =
			Formatting.fill(MessagesConfig.settingsMenu.loadingBehavior, { TowerWord = word })
	end
end

const function bindMenuButtons(refs: MenuRefs): ()
	for _, descendant in refs.main:GetDescendants() do
		if not descendant:IsA("GuiButton") then
			continue
		end
		const action: MenuAction? = BUTTON_ACTIONS[descendant.Name]
		if action == nil and not descendant:IsDescendantOf(refs.buttons) then
			continue
		end

		const prefix = string.gsub(descendant.Name, "Button", "")
		const target = refs.menus:FindFirstChild(prefix .. "Menu", true)
		if action ~= nil then
			bindAction(refs, descendant, action)
			if target ~= nil and target:IsA("GuiObject") then
				target.Visible = false
			end
		elseif target ~= nil and target:IsA("GuiObject") then
			trove:Add(descendant.Activated:Connect(function()
				MenuUI.openFrame(target, descendant, false)
			end))
		else
			trove:Add(descendant.Activated:Connect(MenuUI.playClick))
		end
		trove:Add(descendant.MouseEnter:Connect(MenuUI.playHover))
	end
end

const function bindMenuToggle(refs: MenuRefs): () -> ()
	const shopButton = Instances.findButton(refs.buttons, "ShopButton", true)
	const shop = refs.shop
	const function toggleMenu(): ()
		const visible = MenuUI.toggle(refs.main)
		if visible and not openedOnce and shop ~= nil and shopButton ~= nil then
			MenuUI.openFrame(shop, shopButton, false)
			openedOnce = true
		else
			MenuUI.playClick()
		end
	end
	const menuButton = refs.menuButton
	if menuButton ~= nil then
		trove:Add(InputActions.bindButton("ToggleMenu", menuButton, toggleMenu) :: Trove.Trackable)
	end

	const closeButton = refs.closeButton
	if closeButton ~= nil then
		trove:Add(closeButton.Activated:Connect(function()
			MenuUI.playClick()
			MenuUI.setVisible(refs.main, false)
		end))
	end
	return toggleMenu
end

const function bindTileBackground(menus: Frame): ()
	const tiles = Instances.findImage(menus, "TileBackground")
	if tiles == nil or tiles.ScaleType ~= Enum.ScaleType.Tile or not menus.ClipsDescendants then
		return
	end
	const tileSize = tiles.TileSize
	if tileSize.X.Scale ~= 0 or tileSize.Y.Scale ~= 0 then
		return
	end

	const position = tiles.Position
	const size = tiles.Size
	const offset = UDim2.fromOffset(tileSize.X.Offset, tileSize.Y.Offset)
	-- Leave an extra tile behind the clipping edge, then repeat at the same phase.
	tiles.Size = size + offset
	const tween = TweenService:Create(tiles, TILE_DRIFT, { Position = position - offset })
	local visible = false
	const function updateMotion(): ()
		if visible and not Theme.reducedMotion() then
			tween:Play()
		else
			tween:Pause()
		end
	end
	MenuUI.observeVisibility(trove, tiles, function(shown)
		visible = shown
		updateMotion()
	end)
	trove:Add(Theme.motionChanged:Connect(updateMotion))
	trove:Add(function()
		tween:Cancel()
		tween:Destroy()
		tiles.Position = position
		tiles.Size = size
	end)
end

const function bindKey(actionName: InputActions.ActionName, run: () -> ()): ()
	trove:Add(InputActions.get(actionName).Pressed:Connect(function()
		if
			UserInputService:GetFocusedTextBox() == nil
			and not EditUILayoutController.isEditing()
			and not CosmeticPreview.isActive()
		then
			run()
		end
	end))
end

const function removeMode(refs: MenuRefs, buttonName: string, menuName: string): ()
	const button = refs.buttons:FindFirstChild(buttonName, true)
	if button ~= nil then
		button:Destroy()
	end
	const menu = refs.menus:FindFirstChild(menuName)
	if menu ~= nil then
		menu:Destroy()
	end
end

const function removeDisabledModes(refs: MenuRefs): ()
	if not ProjectConfig.allJumpsEnabled then
		removeMode(refs, "AllJumpButton", "AllJumpMenu")
	end
	if not (ProjectConfig.allJumpsEnabled or ProjectConfig.practiceEnabled) then
		const mobileFrame = refs.hud:FindFirstChild("AllJumpsMobileFrame", true)
		if mobileFrame ~= nil then
			mobileFrame:Destroy()
		end
	end
	if not ProjectConfig.practiceEnabled then
		removeMode(refs, "PracticeButton", "PracticeMenu")
	end
	if not EconomyFeatures.shopEnabled() then
		removeMode(refs, "ShopButton", "ShopMenu")
	end
	if not EconomyFeatures.cosmeticsEnabled() then
		removeMode(refs, "CosmeticsButton", "CosmeticsMenu")
	end
	if SavedRunSlots.config() == nil then
		removeMode(refs, "SavedRunsButton", "SavedRunsMenu")
		refs.savedRuns = nil
	end
	if not ModifierRules.enabled() then
		removeMode(refs, "ModifiersButton", "ModifiersMenu")
		refs.modifiers = nil
	end
	if ProjectConfig.leaderboardsEnabled == false then
		removeMode(refs, "LeaderboardsButton", "LeaderboardsMenu")
		refs.leaderboards = nil
	end
	updateGroups(refs)
end

const function setupMenusAsync(refs: MenuRefs): ()
	const teleport = refs.teleport
	if teleport ~= nil then
		setupMenu("teleport", function()
			TeleportController.setup(teleport)
		end)
	end
	CosmeticPreview.setup({
		main = refs.main,
		stopButton = refs.stopPreviewButton,
	})
	if EconomyFeatures.shopEnabled() then
		setupMenu("shop", function()
			ShopController.setup(refs.shop)
		end)
	end
	if EconomyFeatures.ticketsEnabled() then
		setupMenu("tickets", TicketsDisplay.setupAsync)
	end
	setupMenu("spectate", function()
		Spectate.setup(refs.hud)
	end)
	setupMenu("checkpoints", function()
		AllJumpsPanel.setup(refs.hud, refs.buttonsHolder)
	end)
	const completions = refs.completions
	if completions ~= nil then
		setupMenu("completions", function()
			CompletionsController.setup(completions)
		end)
	end
	if EconomyFeatures.cosmeticsEnabled() then
		setupMenu("cosmetics", function()
			CosmeticsMenu.setup(refs.cosmetics)
		end)
	end
	const leaderboards = refs.leaderboards
	if leaderboards ~= nil then
		setupMenu("leaderboards", function()
			LeaderboardsController.setup(leaderboards)
		end)
	end
	const savedRuns = refs.savedRuns
	if savedRuns ~= nil then
		setupMenu("saved runs", function()
			SavedRunsController.setup(savedRuns)
		end)
	end
	const modifiers = refs.modifiers
	if modifiers ~= nil then
		setupMenu("modifiers", function()
			ModifiersMenu.setup(modifiers)
		end)
	end
	const settingsMenu = refs.settings
	if settingsMenu ~= nil then
		setupMenu("settings", function()
			SettingsTabs.setup(settingsMenu)
		end)
	end
	const credits = Instances.findGuiObject(refs.menus, "CreditsMenu")
	if credits ~= nil then
		setupMenu("credits", function()
			CreditsController.setup(credits, refs.buttons)
		end)
	end
end

const function bindHudButtons(refs: MenuRefs, toggleMenu: () -> ()): ()
	const spectateButton = refs.spectateButton
	const spectateFrame = Instances.findGuiObject(refs.hud, "SpectateFrame", true)
	const function toggleSpectate(): ()
		MenuUI.playClick()
		AllJumpsPanel.close()
		Spectate.toggle()
	end
	if spectateButton ~= nil then
		trove:Add(
			InputActions.bindButton("ToggleSpectate", spectateButton, toggleSpectate) :: Trove.Trackable
		)
		if spectateFrame ~= nil then
			const function syncSpectating(): ()
				Instances.setTag(spectateButton, Tags.active, spectateFrame.Visible)
			end
			trove:Add(spectateFrame:GetPropertyChangedSignal("Visible"):Connect(syncSpectating))
			syncSpectating()
		end
	end
	const function toggleCheckpoints(): ()
		if AllJumpsPanel.toggle() == true and spectateFrame ~= nil and spectateFrame.Visible then
			Spectate.toggle()
		end
	end
	const checkpointButton = Instances.findButton(refs.buttonsHolder, "AJMenuButton")
	if checkpointButton ~= nil then
		trove:Add(
			InputActions.bindButton("ToggleCheckpoints", checkpointButton, toggleCheckpoints) :: Trove.Trackable
		)
	end
	const restartButton = Instances.findButton(refs.hud, "RestartButton")
	if restartButton ~= nil then
		trove:Add(RunController.bindRestartButton(restartButton) :: Trove.Trackable)
	end

	bindKey("ToggleMenu", toggleMenu)
	bindKey("ToggleSpectate", toggleSpectate)
	bindKey("ToggleCheckpoints", toggleCheckpoints)
	bindKey("ResetObjects", function()
		if canResetObjects() then
			BlinkClient.RequestResetClientObjects.Fire()
		end
	end)
end

const MenuController = {}

function MenuController.applySettings(settings: Settings): ()
	SettingsController.applySettings(settings)
	SettingsTabs.applySettings(settings)
	AllJumpsPanel.applySettings(settings)
end

function MenuController.applyEconomy(tickets: number, ownedShopItems: { string }): ()
	if EconomyFeatures.shopEnabled() then
		ShopController.applyPlayerData(tickets, ownedShopItems)
	end
	if EconomyFeatures.ticketsEnabled() then
		TicketsDisplay.updateTickets(tickets)
	end
end

function MenuController.applyCosmetics(): ()
	if EconomyFeatures.cosmeticsEnabled() then
		CosmeticsMenu.applyPlayerData()
	end
end

function MenuController.applyEquippedCosmetics(equipped: CosmeticTypes.EquippedCosmetics): ()
	if EconomyFeatures.cosmeticsEnabled() then
		CosmeticsMenu.applyEquipped(equipped)
	end
end

function MenuController.applyCompletions(data: PlayerData): ()
	CompletionsController.update(data)
	TeleportController.applyPlayerData(data)
	LeaderboardsController.applyPlayerData(data)
end

function MenuController.applySavedRuns(
	runs: { [number]: AccountTypes.SavedRun },
	allJumps: number
): ()
	SavedRunsController.applyPlayerData(runs, allJumps)
end

function MenuController.startAsync(): ()
	if started then
		return
	end
	started = true
	const refs = resolveRefsAsync()
	matchSpectatorTextSize(refs)
	removeDisabledModes(refs)
	applyTowerWord(refs)
	MenuUI.start()
	bindTileBackground(refs.menus)

	bindMenuButtons(refs)
	const toggleMenu = bindMenuToggle(refs)
	const function syncTowerControls(): ()
		updateTowerControls(refs, PlayerAttributes.currentTower(localPlayer) ~= nil)
	end
	trove:Add(PlayerAttributes.changed(localPlayer, "CurrentTower"):Connect(syncTowerControls))
	trove:Add(PlayerAttributes.changed(localPlayer, "RunMode"):Connect(syncTowerControls))
	trove:Add(PlayerAttributes.changed(localPlayer, "CurrentTowerRush"):Connect(syncTowerControls))
	syncTowerControls()
	setupMenusAsync(refs)
	bindHudButtons(refs, toggleMenu)

	trove:Add(BlinkClient.LoadTower.On(function()
		CosmeticPreview.stop()
		updateTowerControls(refs, true)
	end) :: Trove.Trackable)
	trove:Add(BlinkClient.UnloadTower.On(function()
		CosmeticPreview.stop()
		updateTowerControls(refs, false)
	end) :: Trove.Trackable)
	trove:Add(BlinkClient.ClientNotification.On(Notification.show) :: Trove.Trackable)

	trove:Add(BlinkClient.UpdatePlaceVersion.On(function(placeVersion: number, outdated: boolean)
		const label = refs.placeVersionLabel
		if label == nil then
			return
		end
		label.Text = Formatting.fill(
			if outdated
				then MessagesConfig.settingsMenu.placeVersionOutdated
				else MessagesConfig.settingsMenu.placeVersion,
			{ Version = tostring(placeVersion) }
		)
	end) :: Trove.Trackable)
end

function MenuController.destroy(): ()
	if not started then
		return
	end
	started = false
	CosmeticPreview.destroy()
	ShopController.destroy()
	CompletionsController.destroy()
	LeaderboardsController.destroy()
	SavedRunsController.destroy()
	ModifiersMenu.destroy()
	CosmeticsMenu.destroy()
	Spectate.destroy()
	AllJumpsPanel.destroy()
	SettingsTabs.destroy()
	TeleportController.destroy()
	trove:Clean()
	MenuUI.destroy()
end

return MenuController
