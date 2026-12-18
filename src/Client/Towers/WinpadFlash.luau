const CollectionService = game:GetService("CollectionService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const Workspace = game:GetService("Workspace")

const PlayerAttributes = require("@Shared/PlayerAttributes")
const ProjectConfig = require("@Config/Project")

const Tags = require("@Shared/Tags")

const MATERIALS = Enum.Material:GetEnumItems()

local started = false

const WinpadFlash = {}

const function addParticlesAsync(): ()
	const template = ReplicatedStorage:WaitForChild("WinpadParticles", 15)
	if template == nil or not template:IsA("ParticleEmitter") then
		return
	end
	const function attach(pad: Instance): ()
		if pad:IsA("BasePart") and not pad:FindFirstChild(template.Name) then
			template:Clone().Parent = pad
		end
	end
	CollectionService:GetInstanceAddedSignal(Tags.winpad):Connect(attach)
	for _, pad in CollectionService:GetTagged(Tags.winpad) do
		attach(pad)
	end
end

const function flash(towers: Instance): ()
	const occupied: { [string]: boolean } = {}
	for _, player in Players:GetPlayers() do
		if const acronym = PlayerAttributes.currentTower(player) then
			occupied[acronym] = true
		end
	end
	for _, pad in CollectionService:GetTagged(Tags.winpad) do
		if not pad:IsA("BasePart") then
			continue
		end
		local tower = pad.Parent
		while tower ~= nil and tower.Parent ~= towers do
			tower = tower.Parent
		end
		if tower == nil or not occupied[tower.Name] then
			continue
		end
		if ProjectConfig.winpadsChangeColor then
			pad.Color = Color3.fromHSV(math.random(0, 100) / 100, 1, 1)
		end
		if ProjectConfig.winpadsChangeMaterial then
			pad.Material = MATERIALS[math.random(1, #MATERIALS)]
		end
	end
end

function WinpadFlash.start(): ()
	if started then
		return
	end
	started = true
	task.spawn(addParticlesAsync)
	if not (ProjectConfig.winpadsChangeColor or ProjectConfig.winpadsChangeMaterial) then
		return
	end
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
