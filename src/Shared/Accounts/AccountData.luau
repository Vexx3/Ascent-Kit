const RunService = game:GetService("RunService")

const AccountTypes = require("@Shared/Accounts/AccountTypes")
const Areas = require("@Shared/Teleport/Areas")
const EconomyFeatures = require("@Shared/Shop/EconomyFeatures")
const EloProfile = require("@Shared/Accounts/EloProfile")
const GamePassesConfig = require("@Config/GamePasses")
const MessagesConfig = require("@Config/Messages")
const Migrations = require("@Shared/Accounts/Migrations")
const ProjectConfig = require("@Config/Project")
const Scribe = require("@Packages/scribe")
const Template = require("@Shared/Accounts/Template")

type DataStoreMode = "Live" | "Mock" | "NoSave"

const LOAD_RETRY_TIMEOUT = 60

const mode: DataStoreMode = if RunService:IsStudio()
	then ProjectConfig.dataStoreStudioMode :: DataStoreMode
	else "Live"
const dataStoreKey = if RunService:IsStudio()
	then ProjectConfig.dataStoreKeyStudio
	else ProjectConfig.dataStoreKey

const passes: { [string]: Scribe.PassConfig } = {}
const giftProducts: { [string]: Scribe.ProductConfig } = {}
for name, pass in GamePassesConfig do
	if EconomyFeatures.gamePassActive(pass) then
		passes[name] = { Id = pass.id, Category = "GamePass" }
		const giftProductId = EconomyFeatures.giftProductId(pass)
		if giftProductId ~= nil then
			giftProducts[`{name}Gift`] = { Id = giftProductId, Category = "Gift", Grants = name }
		end
	end
end

const function currentAreaName(): string
	for _, area in Areas.list() do
		if area.placeId == game.PlaceId then
			return area.name
		end
	end
	return "Unlisted"
end

const areaName = currentAreaName()

local writeOnLeave: ((player: Player) -> ())? = nil

const bundle = Scribe.new({
	Template = Template,
	ProfileStoreIndex = dataStoreKey,
	ProfileKeyPrefix = "Player_",
	Mode = mode,
	Passes = passes,
	Products = giftProducts,
	Migrations = Migrations.steps,

	-- A `StoreName` is registered by hand in the Creator Hub, so never rename
	-- one after release. Each board costs one of Scribe's twelve ordered reads
	-- a minute, which is why the per-tower fastest times are Server >
	-- Leaderboards'.
	Leaderboards = {
		Towers = {
			Stat = "towers",
			Limit = 100,
			Replicate = true,
			StoreName = "LB_Towers",
		},
		AllJumps = {
			Stat = "allJumps",
			Limit = 100,
			Replicate = true,
			StoreName = "LB_AllJumps",
		},
		Elo = {
			Stat = "elo",
			Limit = 100,
			Replicate = true,
			StoreName = "LB_Elo",
		},
	},
	Economy = {
		Currencies = {
			tickets = {
				Label = "Tickets",
				Fields = { "Area" },
				Resolve = function()
					return { Area = areaName }
				end,
			},
		},
	},

	OnPlayerInit = function(_, rawData)
		-- Before the Elo is worked out, because a tower still keyed by its full
		-- name is one the Elo cannot price.
		Migrations.repairTowerKeys(rawData)
		EloProfile.initialize(rawData)
	end,

	-- Runs before the final save, so what it writes is kept. Must not yield.
	OnPlayerLeaving = function(player)
		if writeOnLeave ~= nil then
			writeOnLeave(player)
		end
	end,

	LegacyImportFailureMessage = MessagesConfig.dataKicks.legacyImportFailed,
	MigrationFailureMessage = MessagesConfig.dataKicks.migrationFailed,
	VersionAheadMessage = MessagesConfig.dataKicks.versionAhead,
	SchemaFailureMessage = MessagesConfig.dataKicks.schemaMismatch,
	RateLimitedMessage = MessagesConfig.dataKicks.rateLimited,
	LoadFailureMessage = MessagesConfig.dataKicks.loadFailed,
	SessionStolenMessage = MessagesConfig.dataKicks.sessionStolen,
	SessionInterruptedMessage = MessagesConfig.dataKicks.sessionInterrupted,
	SessionEndMessage = MessagesConfig.dataKicks.sessionEnded,
	ErasingMessage = MessagesConfig.dataKicks.erasing,
})

export type NameSet = Scribe.SetOf<string>

export type PlayerAccessor = typeof(bundle.Server.Get((nil :: unknown) :: Player))

const AccountData = {
	--- Use this Scribe accessor in a server Script to load and update profiles.
	Server = bundle.Server,
	--- Use this accessor in a LocalScript to observe the local player's replicated fields.
	Client = bundle.Client,
	--- Studio uses the configured test mode. Published servers use Live.
	mode = mode,
}

--- Returns a read-only view of the loaded profile, or nil while the player is loading.
function AccountData.read(player: Player): AccountTypes.PlayerData?
	if bundle.Server.GetState(player) ~= "Ready" then
		return nil
	end
	return (bundle.Server.Get(player).Get() :: unknown) :: AccountTypes.PlayerData
end

function AccountData.onLeave(write: (player: Player) -> ()): ()
	writeOnLeave = write
end

--- Waits for a profile. If the first result is StillLoading, retries once before returning the failure reason.
function AccountData.waitForDataAsync(player: Player): (PlayerAccessor?, Scribe.LifecycleReason?)
	local data, reason = bundle.Server.WaitForData(player)
	if data == nil and reason == Scribe.Reason.StillLoading then
		data, reason = bundle.Server.WaitForData(player, LOAD_RETRY_TIMEOUT)
	end
	return data, reason
end

return AccountData
