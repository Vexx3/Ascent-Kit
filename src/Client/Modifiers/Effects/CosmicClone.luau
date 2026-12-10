const Players = game:GetService("Players")
const RunService = game:GetService("RunService")
const Workspace = game:GetService("Workspace")

const ConfigTypes = require("@Shared/ConfigTypes")
const EachCharacter = require("@Client/Modifiers/EachCharacter")
const Framework = require("@Client/ClientObjects/Framework")

type Settings = ConfigTypes.ModifierSettings

type Sample = {
	at: number,
	cframes: { CFrame },
}

type Copy = {
	model: Model,
	parts: { BasePart },
	behind: number,
	shown: boolean,
}

const APPEARANCE_TIMEOUT = 3

const localPlayer = Players.LocalPlayer

const CosmicClone = {}

const function pathOf(instance: Instance, root: Instance): string
	const names: { string } = {}
	local current: Instance? = instance
	while current ~= nil and current ~= root do
		table.insert(names, 1, current.Name)
		current = current.Parent
	end
	return table.concat(names, "/")
end

const function keeps(instance: Instance): boolean
	return instance:IsA("BasePart")
		or instance:IsA("DataModelMesh")
		or instance:IsA("Attachment")
		or instance:IsA("Accessory")
		or instance:IsA("Model")
		or instance:IsA("Folder")
		or instance:IsA("Tool")
end

const function paint(part: BasePart, color: Color3): ()
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Massless = true
	if part.Transparency >= 1 then
		return
	end
	part.Material = Enum.Material.ForceField
	part.Color = color
	if part:IsA("MeshPart") then
		part.TextureID = ""
	end
	for _, child in part:GetChildren() do
		if child:IsA("SpecialMesh") then
			child.TextureId = ""
		end
	end
end

const function copyOf(character: Model, color: Color3): (Model?, { BasePart }, { BasePart })
	const archivable = character.Archivable
	character.Archivable = true
	const model: Model? = character:Clone()
	character.Archivable = archivable
	if model == nil then
		return nil, {}, {}
	end

	for _, descendant in model:GetDescendants() do
		if not keeps(descendant) then
			descendant:Destroy()
		end
	end

	const copies: { [string]: { BasePart } } = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			const path = pathOf(descendant, model)
			const list = copies[path] or {}
			copies[path] = list
			table.insert(list, descendant)
		end
	end

	const sources: { BasePart } = {}
	const parts: { BasePart } = {}
	for _, descendant in character:GetDescendants() do
		if not descendant:IsA("BasePart") then
			continue
		end
		const list = copies[pathOf(descendant, character)]
		const copy = if list ~= nil then table.remove(list, 1) else nil
		if copy ~= nil then
			paint(copy, color)
			table.insert(sources, descendant)
			table.insert(parts, copy)
		end
	end

	model.Name = "CosmicClone"
	return model, sources, parts
end

const function sampleAt(samples: { Sample }, low: number, high: number, at: number): Sample?
	local found: Sample? = nil
	while low <= high do
		const middle = (low + high) // 2
		const sample = samples[middle]
		if sample.at <= at then
			found = sample
			low = middle + 1
		else
			high = middle - 1
		end
	end
	return found
end

const function waitForAppearanceAsync(): ()
	const giveUp = os.clock() + APPEARANCE_TIMEOUT
	while not localPlayer:HasAppearanceLoaded() and os.clock() < giveUp do
		task.wait(0.1)
	end
end

function CosmicClone.start(settings: Settings): () -> ()
	const count = math.clamp(math.floor(settings.count or 3), 1, 10)
	const delay = math.max(settings.delay or 2, 0.25)
	const reach = math.max(settings.reach or 3, 0)
	const damage = math.max(settings.damage or 50, 0)
	const hitCooldown = math.max(settings.hitCooldown or 1, 0)
	const color = settings.color or Color3.fromRGB(150, 90, 255)
	const longest = count * delay

	return EachCharacter.bind(function(character, trove)
		const root = character:WaitForChild("HumanoidRootPart", 5)
		if root == nil or not root:IsA("BasePart") then
			return
		end
		waitForAppearanceAsync()

		local sources: { BasePart } = {}
		const copies: { Copy } = {}
		for index = 1, count do
			const model, from, parts = copyOf(character, color)
			if model == nil then
				return
			end
			trove:Add(model)
			sources = from
			table.insert(
				copies,
				{ model = model, parts = parts, behind = index * delay, shown = false }
			)
		end
		const found = table.find(sources, root)
		if found == nil then
			return
		end
		const rootIndex: number = found

		const samples: { Sample } = {}
		local first, last = 1, 0
		local nextHit = 0
		trove:Add(RunService.PostSimulation:Connect(function()
			const now = os.clock()
			local expired: Sample? = nil
			while first < last and samples[first + 1].at < now - longest do
				expired = samples[first]
				samples[first] = nil
				first += 1
			end
			const latest: Sample = expired or { at = now, cframes = {} }
			latest.at = now
			for index, part in sources do
				latest.cframes[index] = part.CFrame
			end
			last += 1
			samples[last] = latest

			for _, copy in copies do
				const sample = sampleAt(samples, first, last, now - copy.behind)
				if sample == nil then
					continue
				end
				if not copy.shown then
					copy.shown = true
					copy.model.Parent = Workspace
				end
				Workspace:BulkMoveTo(
					copy.parts,
					sample.cframes,
					Enum.BulkMoveMode.FireCFrameChanged
				)

				const at = sample.cframes[rootIndex]
				if now >= nextHit and (at.Position - root.Position).Magnitude < reach then
					nextHit = now + hitCooldown
					Framework.CharacterManager:Damage(damage)
				end
			end
		end))
	end)
end

return CosmicClone
