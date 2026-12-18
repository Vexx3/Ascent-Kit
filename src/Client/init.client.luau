const LogService = game:GetService("LogService")
const StarterGui = game:GetService("StarterGui")

const AccountData = require("@Shared/Accounts/AccountData")
const AccountTypes = require("@Shared/Accounts/AccountTypes")
const AllJumpsController = require("@Client/Towers/AllJumps/AllJumpsController")
const BackpackFilters = require("@Client/BackpackFilters")
const BackpackLayout = require("@Client/BackpackLayout")
const CameraTransparency = require("@Client/Settings/CameraTransparency")
const Chat = require("@Client/Chat")
const CommandsController = require("@Client/Commands/CommandsController")
const ConfigTypes = require("@Shared/ConfigTypes")
const CosmeticsVisibility = require("@Client/Cosmetics/CosmeticsVisibility")
const DiscordPresence = require("@Client/DiscordPresence")
const EditUILayoutController = require("@Client/EditUILayout/EditUILayoutController")
const Events = require("@Client/Events")
const EverpresentLoader = require("@Client/ClientObjects/EverpresentLoader")
const FlipIndication = require("@Client/Settings/FlipIndication")
const FpsCap = require("@Client/Settings/FpsCap")
const Framework = require("@Client/ClientObjects/Framework")
const HudController = require("@Client/Towers/Hud/HudController")
const InputActions = require("@Client/Settings/InputActions")
const InvisiblePlayers = require("@Client/Settings/InvisiblePlayers")
const KeyOverlay = require("@Client/Settings/KeyOverlay")
const LegacyObjects = require("@Client/ClientObjects/LegacyObjects")
const LoadingScreen = require("@Client/Towers/Hud/LoadingScreen")
const MenuController = require("@Client/Menu/MenuController")
const MessagesConfig = require("@Config/Messages")
const MobileDPad = require("@Client/Settings/MobileDPad")
const ModifiersController = require("@Client/Modifiers/ModifiersController")
const PlaceLighting = require("@Client/ClientObjects/PlaceLighting")
const ProfileWatch = require("@Shared/Accounts/ProfileWatch")
const ProjectConfig = require("@Config/Project")
const ResetButton = require("@Client/Towers/ResetButton")
const RunController = require("@Client/Towers/RunController")
const TextFit = require("@Client/UI/TextFit")
const Theme = require("@Client/UI/Theme")
const TowerDisplay = require("@Client/Towers/TowerDisplay")
const TowerSigns = require("@Client/Towers/TowerSigns")
const TowerWarning = require("@Client/Towers/TowerWarning")
const WinpadFlash = require("@Client/Towers/WinpadFlash")

require("@Vendor/purse")

type SavedBackpackFilters = { groups: { string }, disabled: { string }, excepted: { string } }

const PLAYER_DATA_WARN_INTERVAL = 60

const ECONOMY_ROOTS = { "tickets", "ownedShopItems" }
const COSMETIC_ROOTS = { "ownedCosmetics", "completedTowers" }
const SAVED_RUN_ROOTS = { "savedRuns", "allJumps" }
const COMPLETION_ROOTS = {
	"towers",
	"allJumps",
	"completedTowers",
	"completedAjTowers",
	"towerStats",
	"completedTowerRushes",
	"towerRushStats",
	"elo",
}

const function startFramework(): ()
	Framework.CharacterManager:Init()
	Framework.FlipManager:Init()
	Framework.LightingManager:Init()
	Framework.ClientObjectManager:Init()
	Framework.GuiManager:Init()
	-- After Init, never before: it is the instances Init has just made that get
	-- handed the lighting this place was built with.
	PlaceLighting.start()
end

const function startControllersAsync(): ()
	Events.start()
	CameraTransparency.startAsync()
	Chat.start()
	TowerDisplay.start()
	TowerSigns.start()
	WinpadFlash.start()
	LegacyObjects.start()
	CosmeticsVisibility.start()
	InvisiblePlayers.start()
	FlipIndication.start()
	if ProjectConfig.allJumpsEnabled or ProjectConfig.practiceEnabled then
		AllJumpsController.start()
	end
	ResetButton.start()
	-- Before the menu, which resolves instances a place may rename and so is the
	-- one that can fail on a well-formed place; a menu problem costs the menu.
	RunController.startAsync()
	TowerWarning.start()
	ModifiersController.start()
	MenuController.startAsync()
end

const function connectPlayerData(): ()
	task.spawn(function()
		const Data = AccountData.Client
		while not Data.WaitForData(PLAYER_DATA_WARN_INTERVAL) do
			LogService:Warn("Player data is still loading.")
		end

		Events.dataReady:Fire()

		-- One observer per part of the profile: Scribe's root observer re-runs
		-- every listener on any write, so a ticket rebuilt the backpack.
		Data.backpackSlots.Observe(BackpackLayout.load)
		Data.uiLayout.Observe(EditUILayoutController.load)

		Data.backpackFilters.Observe(function(filters)
			BackpackFilters.load((filters :: unknown) :: SavedBackpackFilters)
		end)

		Data.settings.Observe(function(raw)
			const settings = (raw :: unknown) :: ConfigTypes.Settings
			RunController.applySettings(settings)
			AllJumpsController.applySettings(settings)
			MobileDPad.apply(settings.mobileDPad)
			FpsCap.applySettings(settings)
			TowerDisplay.applySettings(settings)
			KeyOverlay.setEnabled(settings.keyOverlay == true)
			Theme.applySettings(settings)
			MenuController.applySettings(settings)
		end)

		LoadingScreen.setStage("PlayerData", nil)

		ProfileWatch.group(Data, ECONOMY_ROOTS, function()
			MenuController.applyEconomy(Data.tickets.Get(), Data.ownedShopItems.Get())
		end)
		ProfileWatch.group(Data, COSMETIC_ROOTS, MenuController.applyCosmetics)
		Data.equippedCosmetics.Observe(MenuController.applyEquippedCosmetics)
		ProfileWatch.group(Data, SAVED_RUN_ROOTS, function()
			MenuController.applySavedRuns(Data.savedRuns.Get(), Data.allJumps.Get())
		end)
		ProfileWatch.group(Data, COMPLETION_ROOTS, function()
			const data = (Data.Get() :: unknown) :: AccountTypes.PlayerData
			TowerSigns.updateCompletedTowers(data)
			MenuController.applyCompletions(data)
			HudController.applyCompletions(data)
		end)
	end)
end

StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.EmotesMenu, false)
task.spawn(DiscordPresence.startAsync, "Area")
task.spawn(Theme.startAsync, { "MainMenu", "HUD", "TowerGUI" })
TextFit.start()
task.spawn(KeyOverlay.startAsync)
HudController.startAsync()
LoadingScreen.setStage("PlayerData", MessagesConfig.loading.playerData)
EditUILayoutController.startAsync()

startFramework()
task.defer(EverpresentLoader.startAsync)
InputActions.startAsync()
FpsCap.start()
CommandsController.start()
startControllersAsync()
connectPlayerData()
