const ServerStorage = game:GetService("ServerStorage")
const Workspace = game:GetService("Workspace")

const AccountLifecycle = require("@Server/Accounts/AccountLifecycle")
const AllJumps = require("@Server/Towers/AllJumps")
const AnnouncementsService = require("@Server/Announcements/AnnouncementsService")
const AreaBadges = require("@Server/Teleport/AreaBadges")
const AreaGate = require("@Server/Teleport/AreaGate")
const AssetChecks = require("@Server/AssetChecks")
const Backpack = require("@Server/Backpack")
const CollisionGroups = require("@Server/Towers/CollisionGroups")
const Commands = require("@Server/Commands")
const ConfigChecks = require("@Server/ConfigChecks")
const CosmeticsService = require("@Server/Cosmetics/CosmeticsService")
const DataIntegrity = require("@Server/Accounts/DataIntegrity")
const EconomyFeatures = require("@Shared/Shop/EconomyFeatures")
const EditUILayoutService = require("@Server/EditUILayout/EditUILayoutService")
const Events = require("@Server/Events")
const FarMessages = require("@Server/Towers/FarMessages")
const Friends = require("@Server/Teleport/Friends")
const GamePasses = require("@Server/Shop/GamePasses")
const Gifting = require("@Server/Shop/Gifting")
const GoalBadges = require("@Server/Towers/GoalBadges")
const Godmode = require("@Server/Towers/Godmode")
const KitVersion = require("@Shared/KitVersion")
const LagFreeService = require("@Server/Teleport/PersonalServers/LagFreeService")
const LeaderboardsService = require("@Server/Leaderboards/LeaderboardsService")
const ModifiersService = require("@Server/Modifiers/ModifiersService")
const Navigation = require("@Server/Towers/Navigation")
const NetworkDefaults = require("@Server/NetworkDefaults")
const PersonalServersService = require("@Server/Teleport/PersonalServers/PersonalServersService")
const PlaceVersion = require("@Server/Shutdown/PlaceVersion")
const PlayerLifecycle = require("@Server/Accounts/PlayerLifecycle")
const ProjectConfig = require("@Config/Project")
const SavedRunsService = require("@Server/SavedRuns/SavedRunsService")
const SettingsService = require("@Server/Settings/SettingsService")
const ShopService = require("@Server/Shop/ShopService")
const ShutdownService = require("@Server/Shutdown/ShutdownService")
const Spectate = require("@Server/Towers/Spectate")
const TeleportService = require("@Server/Teleport/TeleportService")
const TestTower = require("@Server/Towers/TestTower")
const Timer = require("@Server/Towers/Timer")
const TowerRegistry = require("@Server/Towers/TowerRegistry")
const TowerRemotes = require("@Server/Towers/TowerRemotes")
const TowerTools = require("@Server/Towers/TowerTools")
const TowerWarnings = require("@Server/Towers/TowerWarnings")
const Winpads = require("@Server/Towers/Winpads")

game:SetAttribute("AscentVersion", KitVersion.version)
game:SetAttribute("AscentReleaseChannel", KitVersion.channel)
print(`Ascent {KitVersion.version} ({KitVersion.channel})`)

-- Before any feature claims its messages: every message a client can send gets
-- a listener that drops it, and each feature below replaces the ones it owns.
NetworkDefaults.start()

if ServerStorage:FindFirstChild("EverpresentCOs") == nil then
	const towersFolder = Workspace:FindFirstChild("Towers")
	const legacyFolder = if towersFolder ~= nil
		then towersFolder:FindFirstChild("EverpresentCOs")
		else nil
	if legacyFolder ~= nil then
		legacyFolder.Parent = ServerStorage
	else
		const everpresentFolder = Instance.new("Folder")
		everpresentFolder.Name = "EverpresentCOs"
		everpresentFolder.Parent = ServerStorage
	end
end

Commands.start()

ConfigChecks.start()

-- A lag free personal server takes out the towers it was not asked for, and
-- their portals, before anything below can find them.
if EconomyFeatures.personalServersEnabled() then
	LagFreeService.startAsync()
end
-- Before anything that asks about a tower.
TowerRegistry.start()
TowerTools.start()
Godmode.start()
CollisionGroups.start()
TowerRemotes.start()
-- Studio only, and before any player's data can be ready: it waits for the first.
TestTower.start()

if EconomyFeatures.cosmeticsEnabled() then
	CosmeticsService.start()
end
if EconomyFeatures.shopEnabled() then
	ShopService.start()
end
GamePasses.start()
Gifting.start()
if ProjectConfig.allJumpsEnabled or ProjectConfig.practiceEnabled then
	AllJumps.start()
end

Backpack.start()
EditUILayoutService.start()
Spectate.start()
AnnouncementsService.start()
FarMessages.start()

PlaceVersion.start()
ShutdownService.start()

-- Before anyone can join, so a refused write during the first load is reported
-- rather than being the one that got away.
DataIntegrity.start()

PlayerLifecycle.startAsync()
SavedRunsService.start()
GoalBadges.start()
AccountLifecycle.start()
SettingsService.start()
Timer.start()

Navigation.start()
TeleportService.start()
AreaBadges.start()
AreaGate.start()
PersonalServersService.start()
Friends.start()
Winpads.start()
TowerWarnings.start()
LeaderboardsService.start()
ModifiersService.start()

AssetChecks.start()

Events.markStarted()
