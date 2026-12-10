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

const others: { Player } = {}
const roots: { [Player]: BasePart? } = {}
const watching: { [Player]: Trove.Trove? } = {}

const function trackCharacter(player: Player, character: Model): ()
	const root = character:FindFirstChild("HumanoidRootPart")
	if root ~= nil and root:IsA("BasePart") then
		roots[player] = root
		return
	end
	-- A character replicates a piece at a time, so the root is not always there
	-- the moment CharacterAdded fires.
	task.spawn(function()
		const awaited = character:WaitForChild("HumanoidRootPart", 10)
		if awaited ~= nil and awaited:IsA("BasePart") and player.Character == character then
			roots[player] = awaited
		end
	end)
end

const function trackPlayer(player: Player): ()
	if watching[player] ~= nil then
		return
	end
	if player ~= localPlayer then
		table.insert(others, player)
	end
	const connections = trove:Extend()
	watching[player] = connections
	connections:Add(player.CharacterAdded:Connect(function(character)
		trackCharacter(player, character)
	end))
	connections:Add(player.CharacterRemoving:Connect(function()
		roots[player] = nil
	end))
	if const character = player.Character then
		trackCharacter(player, character)
	end
end

const function untrackPlayer(player: Player): ()
	const connections = watching[player]
	if connections ~= nil then
		watching[player] = nil
		trove:Remove(connections)
	end
	if const index = table.find(others, player) then
		table.remove(others, index)
	end
	roots[player] = nil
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
			for _, other in others do
				CosmeticsVisibility.setPlayerHidden(other, not inServer[other])
			end
		end
	end)
end

const function updateNearPlayers(): ()
	if currentMode ~= "Near" then
		return
	end
	const localRoot = roots[localPlayer]
	const localPosition = if localRoot ~= nil then localRoot.Position else nil
	for _, player in others do
		const otherRoot = roots[player]
		CosmeticsVisibility.setPlayerHidden(
			player,
			localPosition ~= nil
				and otherRoot ~= nil
				and (localPosition - otherRoot.Position).Magnitude <= NEAR_HIDE_STUDS
		)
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
	for _, player in Players:GetPlayers() do
		applyToPlayer(player)
	end
	refreshFriends()
	updateNearPlayers()
end

function InvisiblePlayers.start(): ()
	if started then
		return
	end
	started = true
	trove:Add(Players.PlayerAdded:Connect(function(player)
		trackPlayer(player)
		applyToPlayer(player)
		refreshFriends()
	end))
	trove:Add(Players.PlayerRemoving:Connect(untrackPlayer))
	local elapsed = 0
	trove:Add(RunService.Heartbeat:Connect(function(deltaTime)
		elapsed += deltaTime
		if elapsed >= 0.1 then
			elapsed = 0
			updateNearPlayers()
		end
	end))
	for _, player in Players:GetPlayers() do
		trackPlayer(player)
		applyToPlayer(player)
	end
	refreshFriends()
end

function InvisiblePlayers.destroy(): ()
	started = false
	table.clear(others)
	table.clear(roots)
	table.clear(watching)
	trove:Clean()
	currentMode = "Off"
	refreshFriends()
	for _, player in Players:GetPlayers() do
		CosmeticsVisibility.setPlayerHidden(player, false)
	end
end

return InvisiblePlayers
