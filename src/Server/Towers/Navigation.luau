const Workspace = game:GetService("Workspace")

const PlayerCharacter = require("@Shared/Accounts/PlayerCharacter")
const PlayerLifecycle = require("@Server/Accounts/PlayerLifecycle")
const PlayerTeams = require("@Server/Accounts/PlayerTeams")
const Portals = require("@Shared/Towers/Portals")
const SessionStore = require("@Server/Accounts/SessionStore")
const Touch = require("@Shared/Towers/Touch")
const TowerRegistry = require("@Server/Towers/TowerRegistry")
const TowerRush = require("@Server/Towers/TowerRush")
const TowerTypes = require("@Shared/Towers/TowerTypes")

type PlayerInfo = TowerTypes.PlayerInfo

local started = false

const function canEnterTower(session: PlayerInfo, targetTower: string?): boolean
	if session.isLoadingTower or session.touchEventBusy or session.currentTowerRush ~= "" then
		return false
	end

	if
		session.currentTower ~= ""
		and targetTower ~= nil
		and session.currentTower ~= targetTower
	then
		return false
	end

	return true
end

const function setupPortal(portalPart: BasePart, markers: Folder?): string?
	const towerPortal = portalPart:FindFirstChild("TowerPortal")
	if towerPortal ~= nil and towerPortal:IsA("StringValue") then
		Touch.registerPlayerTouch(portalPart, function(player)
			const session = SessionStore.get(player)
			if session == nil then
				return
			end
			if session.currentTower == towerPortal.Value and session.currentTowerRush == "" then
				PlayerLifecycle.restartTowerAsync(player, false)
			elseif canEnterTower(session, towerPortal.Value) then
				TowerRegistry.loadForPlayerAsync(player, towerPortal.Value)
			end
		end)
		return towerPortal.Value
	end

	const towerRushValue = portalPart:FindFirstChild("TowerRush")
	if towerRushValue ~= nil and towerRushValue:IsA("StringValue") then
		Touch.registerPlayerTouch(portalPart, function(player)
			const session = SessionStore.get(player)
			if session ~= nil and canEnterTower(session, nil) then
				TowerRush.loadTowerRushAsync(session, towerRushValue.Value)
			end
		end)
		return towerRushValue.Value
	end

	const lobbyTeleporter = portalPart:FindFirstChild("LobbyTeleporter")
	if lobbyTeleporter == nil or not lobbyTeleporter:IsA("StringValue") then
		warn(
			`{portalPart:GetFullName()} is in Workspace > Portals but is not a portal: it needs a `
				.. "StringValue inside named TowerPortal, TowerRush or LobbyTeleporter, holding the "
				.. "tower, the rush, or the marker in Workspace > Markers it leads to."
		)
		return nil
	end

	const target = if markers ~= nil
		then markers:FindFirstChild(lobbyTeleporter.Value, true)
		else nil
	if target == nil or not target:IsA("BasePart") then
		warn(
			`Could not set up teleporter "{portalPart:GetFullName()}": target must be a marker BasePart`
		)
		return nil
	end

	const targetPart = target :: BasePart
	Touch.registerPlayerTouch(portalPart, function(player)
		const session = SessionStore.get(player)
		if session == nil or session.touchEventBusy then
			return
		end

		SessionStore.setTouchBusy(player, true)
		PlayerCharacter.teleportToPartAsync(player, targetPart)
		SessionStore.setTouchBusy(player, false)
	end)
	return nil
end

const function setupMarker(marker: BasePart, markers: Folder?): ()
	if marker.Name ~= "LobbyTP" then
		return
	end

	const spawnLocation = if markers ~= nil
		then markers:FindFirstChild("SpawnLocation", true)
		else nil
	if spawnLocation == nil or not spawnLocation:IsA("BasePart") then
		error("Could not initialize LobbyTP because Markers has no SpawnLocation BasePart")
	end

	Touch.registerPlayerTouch(marker, function(player)
		const session = SessionStore.get(player)
		if session == nil then
			return
		end

		player.Team = PlayerTeams.start
		PlayerCharacter.teleportToPartAsync(player, spawnLocation)
	end)
end

const Navigation = {}

function Navigation.start(): ()
	if started then
		return
	end
	started = true

	const markersInstance = Workspace:FindFirstChild("Markers")
	const markers = if markersInstance ~= nil and markersInstance:IsA("Folder")
		then markersInstance
		else nil
	const portals = Workspace:FindFirstChild("Portals")

	const targets: { string } = {}
	if portals ~= nil and portals:IsA("Folder") then
		for _, child in portals:GetChildren() do
			const target = if child:IsA("BasePart") then setupPortal(child, markers) else nil
			if target ~= nil and target ~= "" and table.find(targets, target) == nil then
				table.insert(targets, target)
			end
		end
	end
	Portals.publish(targets)

	if markers ~= nil then
		for _, child in markers:GetChildren() do
			if child:IsA("BasePart") then
				setupMarker(child, markers)
			end
		end
	end
end

return Navigation
