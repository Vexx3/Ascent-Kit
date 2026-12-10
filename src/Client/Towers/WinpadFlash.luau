const Players = game:GetService("Players")
const Workspace = game:GetService("Workspace")

const PlayerAttributes = require("@Shared/PlayerAttributes")
const ProjectConfig = require("@Config/Project")

const MATERIALS = Enum.Material:GetEnumItems()

const padsByTower: { [Instance]: { BasePart }? } = {}
local started = false

const WinpadFlash = {}

const function isWinpad(instance: Instance): boolean
	return instance.Name == "WinPad" and instance:IsA("BasePart")
end

const function padsOf(folder: Instance): { BasePart }
	const pads = padsByTower[folder]
	if pads ~= nil then
		return pads
	end
	const found: { BasePart } = {}
	for _, pad in folder:QueryDescendants("BasePart#WinPad") do
		table.insert(found, pad :: BasePart)
	end
	folder.DescendantAdded:Connect(function(descendant)
		if isWinpad(descendant) then
			table.insert(found, descendant :: BasePart)
		end
	end)
	folder.DescendantRemoving:Connect(function(descendant)
		if const index = table.find(found, descendant :: BasePart) then
			table.remove(found, index)
		end
	end)
	folder.Destroying:Once(function()
		padsByTower[folder] = nil
	end)
	padsByTower[folder] = found
	return found
end

const function flash(towers: Instance): ()
	const flashed: { [string]: boolean } = {}
	for _, player in Players:GetPlayers() do
		const acronym = PlayerAttributes.currentTower(player)
		const folder = if acronym ~= nil and not flashed[acronym]
			then towers:FindFirstChild(acronym)
			else nil
		if acronym == nil or folder == nil then
			continue
		end
		flashed[acronym] = true
		for _, pad in padsOf(folder) do
			if ProjectConfig.winpadsChangeColor then
				pad.Color = Color3.fromHSV(math.random(0, 100) / 100, 1, 1)
			end
			if ProjectConfig.winpadsChangeMaterial then
				pad.Material = MATERIALS[math.random(1, #MATERIALS)]
			end
		end
	end
end

function WinpadFlash.start(): ()
	if started or not (ProjectConfig.winpadsChangeColor or ProjectConfig.winpadsChangeMaterial) then
		return
	end
	started = true
	task.spawn(function()
		while true do
			task.wait(ProjectConfig.winpadInterval)
			if const towers = Workspace:FindFirstChild("Towers") then
				flash(towers)
			end
		end
	end)
end

return WinpadFlash
