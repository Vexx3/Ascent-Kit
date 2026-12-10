const RunService = game:GetService("RunService")
const ServerStorage = game:GetService("ServerStorage")
const StarterPack = game:GetService("StarterPack")

const AccountData = require("@Shared/Accounts/AccountData")
const PlayerState = require("@Server/Accounts/PlayerState")
const SessionStore = require("@Server/Accounts/SessionStore")
const Tags = require("@Shared/Tags")
const TowersConfig = require("@Config/Towers")

const COMPLETION_TOOLS_FOLDER = "CompletionTools"
const STARTER_PACK_STUDIO_FOLDER = "StarterPackStudio"

const TowerTools = {}
const Data = AccountData.Server
local started = false

const function getBoostName(item: Tool): string?
	const attribute = item:GetAttribute("BoostName")
	if type(attribute) == "string" and attribute ~= "" then
		return attribute
	end

	const legacy = item:FindFirstChild("BoostName")
	if legacy ~= nil and legacy:IsA("StringValue") and legacy.Value ~= "" then
		item:SetAttribute("BoostName", legacy.Value)
		warn(
			`Tool "{item.Name}" uses a legacy BoostName StringValue; use a BoostName attribute instead.`
		)
		return legacy.Value
	end

	if item:HasTag(Tags.boost) then
		return item.Name
	end

	return nil
end

const function isDebugItem(item: Tool): boolean
	return item:GetAttribute("DebugItem") == true
end

function TowerTools.handleToolEquipped(player: Player, item: Tool): ()
	const session = SessionStore.get(player)
	if session == nil or session.currentTower == "" then
		return
	end

	const debugItem = isDebugItem(item)
	if debugItem then
		SessionStore.update(player, { debugItemUsed = true })
	end

	const boostName = getBoostName(item)
	if boostName == nil or boostName == "" then
		if debugItem then
			PlayerState.refresh(player)
		end
		return
	end

	const updatedNames = table.clone(session.boostItemNames)
	updatedNames[item.Name] = boostName

	SessionStore.update(player, {
		boostItemUsed = true,
		boostItemNames = updatedNames,
	})

	PlayerState.refresh(player)

	if session.currentTowerRush ~= "" then
		const rush = TowersConfig.rushes[session.currentTowerRush]
		if rush ~= nil and rush.noBoosts then
			const character = player.Character
			const humanoid = if character ~= nil
				then character:FindFirstChildOfClass("Humanoid")
				else nil
			if humanoid ~= nil then
				humanoid.Health = 0
			end
		end
	end
end

const function findIn(container: Instance?, toolName: string): Instance?
	return if container ~= nil then container:FindFirstChild(toolName) else nil
end

function TowerTools.giveTowerTools(player: Player, towerAcronym: string): ()
	-- Found on each call: holding the folder from module scope means one created
	-- afterwards is never seen until the server restarts.
	const completionTools = ServerStorage:FindFirstChild(COMPLETION_TOOLS_FOLDER)
	if completionTools == nil then
		return
	end

	const towerFolder = completionTools:FindFirstChild(towerAcronym)
	if towerFolder == nil then
		return
	end

	const backpack = player:FindFirstChild("Backpack") :: Backpack?
	const starterGear = player:FindFirstChild("StarterGear") :: StarterGear?
	const character = player.Character

	for _, tool in towerFolder:GetChildren() do
		if not tool:IsA("Tool") then
			continue
		end

		const toolName = tool.Name
		const hasTool = findIn(backpack, toolName) ~= nil
			or findIn(character, toolName) ~= nil
			or findIn(starterGear, toolName) ~= nil

		if not hasTool then
			if starterGear ~= nil then
				tool:Clone().Parent = starterGear
			end
			if backpack ~= nil then
				tool:Clone().Parent = backpack
			end
		end
	end
end

function TowerTools.giveAllCompletedTowerTools(player: Player): ()
	if Data.GetState(player) ~= "Ready" then
		return
	end

	for _, acronym in Data.Get(player).completedTowers.Get() do
		TowerTools.giveTowerTools(player, acronym)
	end
end

function TowerTools.start(): ()
	if started then
		return
	end
	started = true

	const starterPackStudio = ServerStorage:FindFirstChild(STARTER_PACK_STUDIO_FOLDER)
	if RunService:IsStudio() and starterPackStudio ~= nil then
		for _, tool in starterPackStudio:GetChildren() do
			tool:SetAttribute("DebugItem", true)
			tool.Parent = StarterPack
		end
	end
end

return TowerTools
