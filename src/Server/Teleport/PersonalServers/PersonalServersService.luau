const HttpService = game:GetService("HttpService")
const LogService = game:GetService("LogService")
const Players = game:GetService("Players")

const AccountData = require("@Shared/Accounts/AccountData")
const BlinkServer = require("@ServerNetwork/BlinkServer")
const ConfigTypes = require("@Shared/ConfigTypes")
const Cooldown = require("@Server/Cooldown")
const EconomyFeatures = require("@Shared/Shop/EconomyFeatures")
const Formatting = require("@Shared/Formatting")
const LagFree = require("@Shared/Teleport/LagFree")
const LagFreeService = require("@Server/Teleport/PersonalServers/LagFreeService")
const MessagesConfig = require("@Config/Messages")
const PersonalServerCode = require("@Shared/Teleport/PersonalServerCode")
const ServerCodes = require("@Server/Teleport/PersonalServers/ServerCodes")
const ShutdownService = require("@Server/Shutdown/ShutdownService")
const TeleportService = require("@Server/Teleport/TeleportService")
const WorldsConfig = require("@Config/Worlds")

type Record = ServerCodes.Record
type Area = ConfigTypes.TeleportArea
type World = ConfigTypes.TeleportWorld
type SettingsResult = BlinkServer.PersonalServerSettingsResult
type SettingsState = BlinkServer.PersonalServerSettingsState
type LastPersonalServer = BlinkServer.LastPersonalServer

const GRACE_PERIOD = math.max(1, math.floor(WorldsConfig.personalServers.ownerLeaveGracePeriod))
const REFRESH_INTERVAL = math.max(30, math.min(300, math.floor(GRACE_PERIOD / 2)))
const ACTIVE_CODE_LIFETIME = math.max(15 * 60, GRACE_PERIOD + REFRESH_INTERVAL * 2)
const GRACE_PERIOD_TEXT = Formatting.formatCooldown(GRACE_PERIOD)
const SETTINGS_REQUEST_COOLDOWN = 1
const LAST_SERVER_REUSE = 5

const Data = AccountData.Server

const settingsBusyPlayers: { [Player]: boolean? } = {}
const settingsRequests = Cooldown.every(SETTINGS_REQUEST_COOLDOWN)
type LastServerLookup = { at: number?, answer: LastPersonalServer? }
const lastServerAnswers: { [Player]: LastServerLookup? } = {}
local codeBusy = false

local activeCode: string? = nil
local activeServer: Record? = nil
local ownerLeaveRevision = 0
local started = false

const passName = EconomyFeatures.personalServersPass()

const PersonalServersService = {}

const function getState(player: Player, _data: nil?): SettingsState
	const record = activeServer
	const code = activeCode
	const inPersonalServer = record ~= nil
		and TeleportService.isReservedServer()
		and record.privateServerId == game.PrivateServerId
	const isOwner = inPersonalServer and record ~= nil and player.UserId == record.ownerUserId
	const sharingEnabled = inPersonalServer
		and record ~= nil
		and record.sharingEnabled
		and code ~= nil

	return {
		inPersonalServer = inPersonalServer,
		isOwner = isOwner,
		sharingEnabled = sharingEnabled,
		code = if isOwner and sharingEnabled then code else nil,
	}
end

const function makeResult(player: Player, success: boolean, message: string): SettingsResult
	return {
		success = success,
		message = message,
		state = getState(player, nil),
	}
end

const function sendState(player: Player): ()
	if player.Parent == Players then
		BlinkServer.PersonalServerSettingsStateUpdate.Fire(player, getState(player, nil))
	end
end

const function broadcastState(): ()
	for _, player in Players:GetPlayers() do
		sendState(player)
	end
end

-- All mutations of this server's shared code use the same gate, including
-- background renewals and shutdown. A pending renewal must finish before a
-- rotation can revoke its code.
const function withCodeLockAsync(callback: () -> ()): ()
	while codeBusy do
		task.wait()
	end
	codeBusy = true
	local problem = "Unknown error"
	const success = xpcall(callback, function(message: unknown): string
		problem = debug.traceback(tostring(message), 2)
		return problem
	end)
	codeBusy = false
	if not success then
		error(problem, 0)
	end
end

const function refreshCodeLockedAsync(expiration: number): ()
	const code = activeCode
	const record = activeServer
	if code == nil or record == nil or not record.sharingEnabled then
		return
	end
	if ServerCodes.updateExistingAsync(code, record, expiration, true) == "Missing" then
		record.sharingEnabled = false
		activeCode = nil
		broadcastState()
	end
end

const function refreshCodeAsync(expiration: number): ()
	withCodeLockAsync(function()
		refreshCodeLockedAsync(expiration)
	end)
end

const function sameTowers(left: { string }?, right: { string }): boolean
	const leftTowers = left or {}
	if #leftTowers ~= #right then
		return false
	end
	for _, name in right do
		if table.find(leftTowers, name) == nil then
			return false
		end
	end
	return true
end

const function createAsync(player: Player, world: World, area: Area, typed: { string }): ()
	const free = EconomyFeatures.personalServersFree()
	const pass = passName
	if not free and pass == nil then
		TeleportService.notifyError(player, MessagesConfig.personalServers.notEnabled)
		return
	end
	if Data.GetState(player) ~= "Ready" then
		TeleportService.notifyError(player, MessagesConfig.teleports.dataStillLoading)
		return
	end
	if not free and not Data.Owns(player, pass :: string) then
		TeleportService.notifyError(player, MessagesConfig.personalServers.passRequired)
		return
	end
	if not TeleportService.canEnter(player, world, area) then
		return
	end
	-- Read again rather than trusted: the client checked the same list.
	const towers, problem = LagFree.choose(typed, area)
	if towers == nil then
		TeleportService.notifyError(player, problem or MessagesConfig.personalServers.createFailed)
		return
	end

	if
		activeServer ~= nil
		and activeServer.ownerUserId == player.UserId
		and activeServer.placeId == area.placeId
		and sameTowers(LagFreeService.towers(), towers)
	then
		sendState(player)
		TeleportService.notifyError(player, MessagesConfig.personalServers.alreadyInside)
		return
	end

	TeleportService.notify(player, MessagesConfig.personalServers.creating)
	-- The first teleport to a new ReservedServerId makes the server, and the
	-- server's game.PrivateServerId is that same ID.
	const privateServerId = HttpService:GenerateGUID(false)
	-- Saved before anyone is sent, since the new server reads it as it starts.
	-- Without it the server would have every tower, which is not what was asked.
	if
		#towers > 0
		and not ServerCodes.saveTowersAsync(privateServerId, towers, ACTIVE_CODE_LIFETIME)
	then
		const lagFreeMessages = MessagesConfig.lagFree
		TeleportService.notifyError(
			player,
			if lagFreeMessages ~= nil
				then lagFreeMessages.failed
				else MessagesConfig.personalServers.createFailed
		)
		return
	end

	const record: Record = {
		privateServerId = privateServerId,
		placeId = area.placeId,
		worldId = world.id,
		areaId = area.id,
		ownerUserId = player.UserId,
		sharingEnabled = false,
	}
	const code = ServerCodes.claimAsync(record, ACTIVE_CODE_LIFETIME)
	if code == nil then
		TeleportService.notifyError(player, MessagesConfig.personalServers.codeCreateFailed)
		return
	end

	const options = Instance.new("TeleportOptions")
	options.ReservedServerId = record.privateServerId
	options:SetTeleportData({
		personalServerCode = code,
		personalServerOwnerUserId = player.UserId,
	})
	TeleportService.teleportAsync(player, area.placeId, options, function()
		ServerCodes.removeAsync(code, record)
	end, nil, area.name)
end

const function joinAsync(player: Player, submittedCode: string): ()
	const code = PersonalServerCode.normalize(submittedCode)
	if code == nil then
		TeleportService.notifyError(
			player,
			Formatting.fill(
				MessagesConfig.teleportMenu.invalidCode,
				{ Length = tostring(PersonalServerCode.length) }
			)
		)
		return
	end

	const record = ServerCodes.readAsync(code)
	if record == nil then
		TeleportService.notifyError(player, MessagesConfig.personalServers.codeInvalid)
		return
	end
	if not record.sharingEnabled then
		TeleportService.notifyError(player, MessagesConfig.personalServers.codeJoinsClosed)
		return
	end
	if record.closesAt ~= nil and record.closesAt <= os.time() then
		TeleportService.notifyError(player, MessagesConfig.personalServers.codeExpired)
		return
	end
	if game.PrivateServerId ~= "" and game.PrivateServerId == record.privateServerId then
		TeleportService.notifyError(player, MessagesConfig.personalServers.alreadyInThatServer)
		return
	end

	const world, area = TeleportService.findDestination(player, record.worldId, record.areaId)
	if world == nil or area == nil or area.placeId ~= record.placeId then
		TeleportService.notifyError(player, MessagesConfig.personalServers.destinationGone)
		return
	end
	if not TeleportService.canEnter(player, world, area) then
		return
	end

	const options = Instance.new("TeleportOptions")
	options.ReservedServerId = record.privateServerId
	options:SetTeleportData({
		personalServerCode = code,
		personalServerOwnerUserId = record.ownerUserId,
	})
	TeleportService.teleportAsync(player, record.placeId, options, nil, nil, area.name)
end

const function closeLockedAsync(record: Record): ()
	if activeServer ~= record then
		return
	end
	const code = activeCode
	-- Cleared first so BindToClose cannot refresh a code just closed.
	activeServer = nil
	activeCode = nil
	TeleportService.setReservedServerId(nil)
	ownerLeaveRevision += 1
	ServerCodes.removeOwnerAsync(record)
	if code ~= nil then
		ServerCodes.removeAsync(code, record)
	end

	for _, player in Players:GetPlayers() do
		task.spawn(function()
			TeleportService.teleportAsync(player, WorldsConfig.hubPlaceId, nil, function()
				if player.Parent == Players then
					player:Kick(MessagesConfig.personalServers.ownerLeftKick)
				end
			end)
		end)
	end
end

const function scheduleClose(record: Record): ()
	ownerLeaveRevision += 1
	const revision = ownerLeaveRevision
	const closesAt = record.closesAt or os.time()
	ShutdownService.announce(closesAt, MessagesConfig.personalServers.ownerLeftKick)
	task.delay(math.max(0, closesAt - os.time()), function()
		withCodeLockAsync(function()
			if
				ownerLeaveRevision ~= revision
				or Players:GetPlayerByUserId(record.ownerUserId) ~= nil
			then
				return
			end
			closeLockedAsync(record)
		end)
	end)
end

const function startGraceLocked(record: Record): ()
	const code = activeCode

	record.closesAt = os.time() + GRACE_PERIOD
	if code ~= nil and record.sharingEnabled then
		task.spawn(refreshCodeAsync, GRACE_PERIOD)
	end
	ServerCodes.saveOwnerAsync(record, GRACE_PERIOD)
	for _, remainingPlayer in Players:GetPlayers() do
		if remainingPlayer.UserId ~= record.ownerUserId then
			TeleportService.notify(
				remainingPlayer,
				Formatting.fill(
					MessagesConfig.personalServers.ownerLeft,
					{ Time = GRACE_PERIOD_TEXT }
				),
				8
			)
		end
	end

	scheduleClose(record)
	broadcastState()
end

const function markOwnerPresentLocked(player: Player): ()
	const record = activeServer
	const code = activeCode
	if record == nil or player.UserId ~= record.ownerUserId or player.Parent ~= Players then
		return
	end

	ownerLeaveRevision += 1
	const closesAt = record.closesAt
	if closesAt ~= nil then
		ShutdownService.cancel(closesAt)
		ServerCodes.removeOwnerAsync(record)
		for _, other in Players:GetPlayers() do
			if other ~= player then
				TeleportService.notify(other, MessagesConfig.personalServers.ownerReturned)
			end
		end
	end
	record.closesAt = nil
	if code ~= nil then
		if record.sharingEnabled then
			task.spawn(refreshCodeAsync, ACTIVE_CODE_LIFETIME)
		else
			activeCode = nil
			task.spawn(ServerCodes.removeAsync, code, record)
		end
	end
	broadcastState()
end

const function markOwnerPresent(player: Player): ()
	withCodeLockAsync(function()
		markOwnerPresentLocked(player)
	end)
end

const function inspectArrivalAsync(player: Player): ()
	if not TeleportService.isReservedServer() then
		return
	end
	if activeServer ~= nil then
		if player.UserId == activeServer.ownerUserId then
			markOwnerPresent(player)
		else
			sendState(player)
		end
		return
	end

	const teleportData = player:GetJoinData().TeleportData
	if typeof(teleportData) ~= "table" then
		return
	end

	const values = (teleportData :: unknown) :: { [string]: unknown }
	const sentCode = values.personalServerCode
	const ownerUserId = values.personalServerOwnerUserId
	if type(ownerUserId) ~= "number" then
		return
	end

	const code = if type(sentCode) == "string" then sentCode else nil
	local record: Record? = nil
	if code ~= nil then
		record = ServerCodes.readAsync(code)
	elseif values.personalServerRejoin == true and ownerUserId == player.UserId then
		record = ServerCodes.readOwnerAsync(ownerUserId)
	end
	if
		record == nil
		or record.ownerUserId ~= ownerUserId
		or record.placeId ~= game.PlaceId
		or record.privateServerId ~= game.PrivateServerId
	then
		return
	end

	const arrival = record
	withCodeLockAsync(function()
		const current = activeServer
		if current ~= nil then
			if player.UserId == current.ownerUserId then
				markOwnerPresentLocked(player)
			else
				sendState(player)
			end
			return
		end
		activeServer = arrival
		activeCode = code
		TeleportService.setReservedServerId(arrival.privateServerId)
		const owner = Players:GetPlayerByUserId(arrival.ownerUserId)
		if owner ~= nil then
			markOwnerPresentLocked(owner)
		elseif arrival.closesAt ~= nil then
			scheduleClose(arrival)
			sendState(player)
		else
			startGraceLocked(arrival)
		end
	end)
end

const function ownerLeft(player: Player): ()
	withCodeLockAsync(function()
		const record = activeServer
		if record ~= nil and record.closesAt == nil and player.UserId == record.ownerUserId then
			const present = Players:GetPlayerByUserId(player.UserId)
			if present == nil or present == player then
				startGraceLocked(record)
			end
		end
	end)
end

const function getOwnedServer(player: Player): Record?
	const record = activeServer
	if
		record == nil
		or not TeleportService.isReservedServer()
		or record.privateServerId ~= game.PrivateServerId
		or player.UserId ~= record.ownerUserId
	then
		return nil
	end
	return record
end

const function setSharingAsync(player: Player, enabled: boolean): SettingsResult
	const record = getOwnedServer(player)
	if record == nil then
		return makeResult(player, false, MessagesConfig.personalServers.notTheOwner)
	end

	const currentCode = activeCode
	if enabled and record.sharingEnabled and currentCode ~= nil then
		return makeResult(player, true, MessagesConfig.personalServers.sharingAlreadyOn)
	elseif not enabled and not record.sharingEnabled and currentCode == nil then
		return makeResult(player, true, MessagesConfig.personalServers.sharingAlreadyOff)
	end

	if enabled then
		if currentCode ~= nil then
			activeCode = nil
			task.spawn(ServerCodes.removeAsync, currentCode, record)
		end

		record.sharingEnabled = true
		const code = ServerCodes.claimAsync(record, ACTIVE_CODE_LIFETIME)
		if code == nil then
			record.sharingEnabled = false
			return makeResult(player, false, MessagesConfig.personalServers.sharingEnableFailed)
		end

		activeCode = code
		broadcastState()
		return makeResult(player, true, MessagesConfig.personalServers.sharingEnabled)
	end

	record.sharingEnabled = false
	if currentCode ~= nil then
		if
			ServerCodes.updateExistingAsync(currentCode, record, ACTIVE_CODE_LIFETIME, true)
			== "Failed"
		then
			record.sharingEnabled = true
			return makeResult(player, false, MessagesConfig.personalServers.sharingDisableFailed)
		end
		activeCode = nil
		task.spawn(ServerCodes.removeAsync, currentCode, record)
	end

	broadcastState()
	return makeResult(player, true, MessagesConfig.personalServers.sharingDisabled)
end

const function regenerateCodeAsync(player: Player, _data: nil?): SettingsResult
	const record = getOwnedServer(player)
	const currentCode = activeCode
	if record == nil then
		return makeResult(player, false, MessagesConfig.personalServers.notTheOwnerCode)
	end
	if not record.sharingEnabled or currentCode == nil then
		return makeResult(player, false, MessagesConfig.personalServers.sharingRequiredForCode)
	end

	record.sharingEnabled = false
	const revoked = ServerCodes.updateExistingAsync(currentCode, record, ACTIVE_CODE_LIFETIME, true)
	if revoked == "Failed" then
		record.sharingEnabled = true
		return makeResult(player, false, MessagesConfig.personalServers.codeRegenerateFailed)
	end

	record.sharingEnabled = true
	const nextCode = ServerCodes.claimAsync(record, ACTIVE_CODE_LIFETIME)
	if nextCode ~= nil then
		activeCode = nextCode
		task.spawn(ServerCodes.removeAsync, currentCode, record)
		broadcastState()
		return makeResult(player, true, MessagesConfig.personalServers.codeRegenerated)
	end

	if
		revoked == "Updated"
		and ServerCodes.updateExistingAsync(currentCode, record, ACTIVE_CODE_LIFETIME, false)
			== "Updated"
	then
		return makeResult(player, false, MessagesConfig.personalServers.codeStillActive)
	end

	record.sharingEnabled = false
	activeCode = nil
	broadcastState()
	return makeResult(player, false, MessagesConfig.personalServers.codeRegenerateDisabledSharing)
end

const function runSettingsRequest(player: Player, callback: () -> SettingsResult): SettingsResult
	if settingsBusyPlayers[player] == true then
		return makeResult(player, false, MessagesConfig.personalServers.changeInProgress)
	end
	if not settingsRequests.allow(player) then
		return makeResult(player, false, MessagesConfig.personalServers.changeTooSoon)
	end

	settingsBusyPlayers[player] = true
	local result: SettingsResult? = nil
	local errorMessage = "Unknown error"
	const success = xpcall(function()
		withCodeLockAsync(function()
			result = callback()
		end)
	end, function(message: unknown): string
		errorMessage = debug.traceback(tostring(message), 2)
		return errorMessage
	end)
	settingsBusyPlayers[player] = nil

	if not success or result == nil then
		LogService:Warn(
			"Personal server settings request failed for {player}: {reason}",
			{ player = player.Name, userId = player.UserId, reason = tostring(errorMessage) }
		)
		return makeResult(player, false, MessagesConfig.personalServers.changeFailed)
	end
	return result
end

const function rejoinLastAsync(player: Player): ()
	const record = ServerCodes.readOwnerAsync(player.UserId)
	if record == nil then
		TeleportService.notifyError(player, MessagesConfig.personalServers.lastServerGone)
		return
	end
	const world, area = TeleportService.findDestination(player, record.worldId, record.areaId)
	if world == nil or area == nil then
		return
	end
	if area.placeId ~= record.placeId then
		TeleportService.notifyError(player, MessagesConfig.personalServers.destinationGone)
		return
	end
	if not TeleportService.canEnter(player, world, area) then
		return
	end

	const options = Instance.new("TeleportOptions")
	options.ReservedServerId = record.privateServerId
	options:SetTeleportData({
		personalServerOwnerUserId = player.UserId,
		personalServerRejoin = true,
	})
	TeleportService.teleportAsync(player, record.placeId, options, nil, nil, area.name)
end

const function getLastServer(player: Player): LastPersonalServer?
	if player.Parent ~= Players then
		return nil
	end
	const cached = lastServerAnswers[player]
	if cached ~= nil and (cached.at == nil or os.clock() - cached.at < LAST_SERVER_REUSE) then
		return cached.answer
	end
	-- An entry without a completion time holds the previous answer during the read.
	const lookup: LastServerLookup = { answer = if cached ~= nil then cached.answer else nil }
	lastServerAnswers[player] = lookup
	const record = ServerCodes.readOwnerAsync(player.UserId)
	lookup.at = os.clock()
	lookup.answer = if record ~= nil
		then { worldId = record.worldId, areaId = record.areaId }
		else nil
	return if player.Parent == Players then lookup.answer else nil
end

function PersonalServersService.start(): ()
	if started or not EconomyFeatures.personalServersEnabled() then
		return
	end
	started = true

	BlinkServer.RequestPersonalServer.On(function(player, worldId, areaId, towers)
		TeleportService.runRequest(player, function()
			const world, area = TeleportService.findDestination(player, worldId, areaId)
			if world ~= nil and area ~= nil then
				createAsync(player, world, area, towers)
			end
		end)
	end)
	BlinkServer.JoinPersonalServer.On(function(player, code)
		TeleportService.runRequest(player, function()
			joinAsync(player, code)
		end)
	end)
	BlinkServer.GetPersonalServerSettingsState.On(getState)
	BlinkServer.GetLastPersonalServer.On(getLastServer)
	BlinkServer.RejoinLastPersonalServer.On(function(player)
		TeleportService.runRequest(player, function()
			rejoinLastAsync(player)
		end)
	end)
	BlinkServer.SetPersonalServerSharing.On(function(player, enabled)
		return runSettingsRequest(player, function()
			return setSharingAsync(player, enabled)
		end)
	end)
	BlinkServer.RegeneratePersonalServerCode.On(function(player)
		return runSettingsRequest(player, function()
			return regenerateCodeAsync(player, nil)
		end)
	end)

	Players.PlayerAdded:Connect(function(player)
		if activeServer ~= nil and player.UserId == activeServer.ownerUserId then
			markOwnerPresent(player)
		else
			task.spawn(inspectArrivalAsync, player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		settingsBusyPlayers[player] = nil
		lastServerAnswers[player] = nil
		ownerLeft(player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(inspectArrivalAsync, player)
	end

	task.spawn(function()
		while started do
			task.wait(REFRESH_INTERVAL)
			LagFreeService.refreshAsync(ACTIVE_CODE_LIFETIME)
			const record = activeServer
			if record ~= nil and Players:GetPlayerByUserId(record.ownerUserId) ~= nil then
				refreshCodeAsync(ACTIVE_CODE_LIFETIME)
			end
		end
	end)

	game:BindToClose(function()
		LagFreeService.refreshAsync(ACTIVE_CODE_LIFETIME)
		withCodeLockAsync(function()
			if activeServer ~= nil then
				activeServer.closesAt = activeServer.closesAt or (os.time() + GRACE_PERIOD)
				refreshCodeLockedAsync(GRACE_PERIOD)
			end
		end)
	end)
end

return PersonalServersService
