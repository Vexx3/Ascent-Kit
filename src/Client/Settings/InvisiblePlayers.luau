const Players = game:GetService("Players")
const RunService = game:GetService("RunService")

const ConfigTypes = require("@Shared/ConfigTypes")
const CosmeticsVisibility = require("@Client/Cosmetics/CosmeticsVisibility")
const ProjectConfig = require("@Config/Project")
const Trove = require("@Packages/trove")

type InvisiblePlayerMode = ConfigTypes.InvisiblePlayerMode

const NEAR_HIDE_STUDS = ProjectConfig.hidePlayersNearDistance

const localPlayer = Players.LocalPlayer
const trove = Trove.new()
local currentMode: InvisiblePlayerMode = "Off"
local started = false
local friendRefresh: thread? = nil

const function rootPosition(player: Player): Vector3?
	const character = player.Character
	const root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
	return if root ~= nil and root:IsA("BasePart") then root.Position else nil
end

const function applyToPlayer(player: Player): ()
	if player == localPlayer then
		CosmeticsVisibility.setPlayerHidden(player, currentMode == "You")
		return
	end
	CosmeticsVisibility.setPlayerHidden(player, currentMode == "Everyone Else")
end

const function refreshFriends(): ()
	if friendRefresh ~= nil then
		task.cancel(friendRefresh)
		friendRefresh = nil
	end
	if currentMode ~= "Not Friended" then
		return
	end

	friendRefresh = task.defer(function()
		const success, friends = pcall(function(): { Player }
			return localPlayer:GetFriendsInServerAsync()
		end)
		friendRefresh = nil
		if success then
			const inServer: { [Player]: boolean } = {}
			for _, friend in friends do
				inServer[friend] = true
			end
			for _, other in Players:GetPlayers() do
				if other ~= localPlayer then
					CosmeticsVisibility.setPlayerHidden(other, not inServer[other])
				end
			end
		end
	end)
end

const function updateNearPlayers(): ()
	const origin = rootPosition(localPlayer)
	for _, player in Players:GetPlayers() do
		if player ~= localPlayer then
			const position = rootPosition(player)
			const nearby = origin ~= nil
				and position ~= nil
				and (origin - position).Magnitude <= NEAR_HIDE_STUDS
			CosmeticsVisibility.setPlayerHidden(player, nearby)
		end
	end
end

const function refreshMode(): ()
	trove:Clean()
	for _, player in Players:GetPlayers() do
		applyToPlayer(player)
	end
	refreshFriends()
	if currentMode == "Near" then
		updateNearPlayers()
		local elapsed = 0
		trove:Add(RunService.Heartbeat:Connect(function(deltaTime)
			elapsed += deltaTime
			if elapsed >= 0.1 then
				elapsed = 0
				updateNearPlayers()
			end
		end))
	elseif currentMode == "Not Friended" then
		trove:Add(Players.PlayerAdded:Connect(refreshFriends))
	elseif currentMode == "Everyone Else" then
		trove:Add(Players.PlayerAdded:Connect(applyToPlayer))
	end
end

const InvisiblePlayers = {}

function InvisiblePlayers.applyMode(value: unknown): ()
	local mode: InvisiblePlayerMode = "Off"
	if value == "Not Friended" or value == "Everyone Else" or value == "Near" or value == "You" then
		mode = value
	end
	if mode == currentMode then
		return
	end
	currentMode = mode
	if started then
		refreshMode()
	end
end

function InvisiblePlayers.start(): ()
	if started then
		return
	end
	started = true
	refreshMode()
end

function InvisiblePlayers.destroy(): ()
	started = false
	currentMode = "Off"
	refreshMode()
end

return InvisiblePlayers
