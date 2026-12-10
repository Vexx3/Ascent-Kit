const DataStoreService = game:GetService("DataStoreService")
const LogService = game:GetService("LogService")
const Players = game:GetService("Players")

const AccountData = require("@Shared/Accounts/AccountData")
const AccountTypes = require("@Shared/Accounts/AccountTypes")
const BlinkServer = require("@ServerNetwork/BlinkServer")
const ClientInput = require("@Shared/ClientInput")
const Cooldown = require("@Server/Cooldown")
const CosmeticsService = require("@Server/Cosmetics/CosmeticsService")
const EloConfig = require("@Config/Elo")
const Events = require("@Server/Events")
const GamePasses = require("@Server/Shop/GamePasses")
const LeaderboardsService = require("@Server/Leaderboards/LeaderboardsService")
const MessagesConfig = require("@Config/Messages")
const Migrations = require("@Shared/Accounts/Migrations")
const ProjectConfig = require("@Config/Project")
const Scribe = require("@Packages/scribe")
const ShopService = require("@Server/Shop/ShopService")
const Signal = require("@Packages/signal")
const Tickets = require("@Server/Shop/Tickets")
const TowerTools = require("@Server/Towers/TowerTools")
const Trove = require("@Packages/trove")

type PlayerAccessor = AccountData.PlayerAccessor
type Counter = typeof(((nil :: unknown) :: PlayerAccessor).towers)
type CompletionData = AccountTypes.CompletionData
type TowerStat = AccountTypes.TowerStat

const COMPLETION_CACHE_SECONDS = 60
const COMPLETION_CACHE_LIMIT = 200
const GET_BUDGET_RESERVE = 20
const Data = AccountData.Server

type CachedCompletions = { data: CompletionData?, at: number }

const playerTroves: { [Player]: Trove.Trove? } = {}
const completionRequests = Cooldown.burst(10, 60)
const completionCache: { [number]: CachedCompletions? } = {}
const reading: { [number]: Signal.Signal<CompletionData?>? } = {}
const cachedUsers: { number } = {}
local nextEviction = 1
local started = false

const function number(value: unknown): number
	return if type(value) == "number" and not math.isnan(value) then value else 0
end

const function stringList(value: unknown): { string }
	const list: { string } = {}
	if type(value) == "table" then
		for _, item in value :: { unknown } do
			if type(item) == "string" then
				table.insert(list, item)
			end
		end
	end
	return list
end

const function statMap(value: unknown): { [string]: TowerStat }
	const stats: { [string]: TowerStat } = {}
	if type(value) ~= "table" then
		return stats
	end
	for key, stat in value :: { [unknown]: unknown } do
		if type(key) == "string" and type(stat) == "table" then
			const fields = stat :: { [string]: unknown }
			stats[key] = {
				attempts = number(fields.attempts),
				wins = number(fields.wins),
				allJumpsWins = number(fields.allJumpsWins),
				totalTimeSpent = number(fields.totalTimeSpent),
				bestWinTime = number(fields.bestWinTime),
				bestAjWinTime = number(fields.bestAjWinTime),
			}
		end
	end
	return stats
end

const function savedElo(value: unknown): number
	return math.clamp(math.floor(number(value)), 0, 2 ^ 32 - 1)
end

const function completionData(saved: { [string]: unknown }): CompletionData
	return {
		completedTowers = stringList(saved.completedTowers),
		completedAjTowers = stringList(saved.completedAjTowers),
		towerStats = statMap(saved.towerStats),
		completedTowerRushes = stringList(saved.completedTowerRushes),
		towerRushStats = statMap(saved.towerRushStats),
		elo = savedElo(saved.elo),
	}
end

const function offlineCompletionsAsync(userId: number): CompletionData?
	const saved = Data.GetOffline(userId)
	if saved == nil then
		return nil
	end
	Migrations.fromProfileServiceKit(saved)
	return completionData(saved)
end

const function requestCompletionsAsync(player: Player, targetUserId: number): CompletionData?
	if not ClientInput.isFinite(targetUserId) or targetUserId < 1 or targetUserId % 1 ~= 0 then
		return nil
	end

	const target = Players:GetPlayerByUserId(targetUserId)
	if target ~= nil and Data.GetState(target) == "Ready" then
		const data = Data.Get(target)
		return completionData({
			completedTowers = data.completedTowers.Get(),
			completedAjTowers = data.completedAjTowers.Get(),
			towerStats = data.towerStats.Get(),
			completedTowerRushes = data.completedTowerRushes.Get(),
			towerRushStats = data.towerRushStats.Get(),
			elo = data.elo.Get(),
		})
	end

	const cached = completionCache[targetUserId]
	if cached ~= nil and os.clock() - cached.at < COMPLETION_CACHE_SECONDS then
		return cached.data
	end
	if not completionRequests.allow(player) then
		return nil
	end
	const pending = reading[targetUserId]
	if pending ~= nil then
		return pending:Wait()
	end
	const budget =
		DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.GetAsync)
	if budget < GET_BUDGET_RESERVE then
		return nil
	end

	const finished = Signal.new() :: Signal.Signal<CompletionData?>
	reading[targetUserId] = finished
	const ok, data = pcall(offlineCompletionsAsync, targetUserId)
	if ok then
		if completionCache[targetUserId] == nil then
			const oldest = cachedUsers[nextEviction]
			if oldest ~= nil then
				completionCache[oldest] = nil
			end
			cachedUsers[nextEviction] = targetUserId
			nextEviction = nextEviction % COMPLETION_CACHE_LIMIT + 1
		end
		completionCache[targetUserId] = { data = data, at = os.clock() }
	end
	reading[targetUserId] = nil
	finished:Fire(if ok then data else nil)
	finished:Destroy()
	if not ok then
		error(data)
	end
	return data
end

const function addLeaderstat(
	folder: Folder,
	name: string,
	field: Counter,
	playerTrove: Trove.Trove
): ()
	const stat = Instance.new("IntValue")
	stat.Name = name
	stat.Parent = folder

	playerTrove:Add(field.Observe(function(value: number)
		stat.Value = value
	end) :: Trove.Trackable)
end

const function createLeaderstats(player: Player, data: PlayerAccessor, playerTrove: Trove.Trove): ()
	local leaderstats = player:FindFirstChild("leaderstats")
	if leaderstats == nil or not leaderstats:IsA("Folder") then
		const folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		folder.Parent = player
		leaderstats = folder
	end
	const folder = leaderstats :: Folder

	addLeaderstat(folder, ProjectConfig.towerWordPlural, data.towers, playerTrove)

	if EloConfig.enabled ~= false and EloConfig.leaderstat.enabled then
		addLeaderstat(folder, EloConfig.leaderstat.name, data.elo, playerTrove)
	end

	if ProjectConfig.allJumpsEnabled then
		addLeaderstat(folder, MessagesConfig.allJumpsLeaderstat, data.allJumps, playerTrove)
	end
end

const function loadPlayerAsync(player: Player): ()
	if playerTroves[player] ~= nil then
		return
	end

	const data, reason = AccountData.waitForDataAsync(player)
	if data == nil or player.Parent == nil then
		if reason ~= nil and reason ~= Scribe.Reason.PlayerLeft then
			LogService:Warn(
				"Player data did not become ready for {player}: {reason}",
				{ player = player.Name, userId = player.UserId, reason = tostring(reason) }
			)
		end
		return
	end

	const playerTrove = Trove.new()
	playerTroves[player] = playerTrove
	createLeaderstats(player, data, playerTrove)
	GamePasses.watch(player, playerTrove)
	ShopService.applyOwnedGrants(player)
	Tickets.sendCooldowns(player)
	CosmeticsService.applyEquipped(player)
	TowerTools.giveAllCompletedTowerTools(player)
	LeaderboardsService.syncPlayer(player)
	Events.playerDataReady:Fire(player)
end

const function unloadPlayer(player: Player): ()
	const playerTrove = playerTroves[player]
	if playerTrove ~= nil then
		playerTrove:Destroy()
		playerTroves[player] = nil
	end
end

const AccountLifecycle = {}

function AccountLifecycle.start(): ()
	if started then
		return
	end
	started = true

	Players.PlayerAdded:Connect(function(player)
		task.spawn(loadPlayerAsync, player)
	end)
	Players.PlayerRemoving:Connect(unloadPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(loadPlayerAsync, player)
	end

	BlinkServer.GetCompletionData.On(requestCompletionsAsync)
end

return AccountLifecycle
