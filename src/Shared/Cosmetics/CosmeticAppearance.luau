const LogService = game:GetService("LogService")

const ConfigTypes = require("@Shared/ConfigTypes")

type CosmeticCategory = ConfigTypes.CosmeticCategory
type Placement = {
	bodyPart: string?,
	attachmentName: string?,
	attachment0Name: string?,
	attachment1Name: string?,
	position0: Vector3?,
	position1: Vector3?,
}

const CHARACTER_COSMETICS_FOLDER = "EquippedCosmetics"
const COSMETIC_ID_ATTRIBUTE = "AscentCosmeticId"
const COSMETIC_CATEGORY_ATTRIBUTE = "AscentCosmeticCategory"
const COSMETIC_TEMPLATE_ATTRIBUTE = "AscentCosmeticTemplateName"
const DEFAULT_BODY_PART = "HumanoidRootPart"
const DEFAULT_TRAIL_ATTACHMENT0 = "AscentTrailTop"
const DEFAULT_TRAIL_ATTACHMENT1 = "AscentTrailBottom"
const DEFAULT_AURA_ATTACHMENT = "AscentAura"

const CosmeticAppearance = {}

const function findExactCharacterBodyPart(character: Model, bodyPartName: string): BasePart?
	const bodyPart = character:FindFirstChild(bodyPartName)
	return if bodyPart ~= nil and bodyPart:IsA("BasePart") then bodyPart else nil
end

const function findCharacterBodyPart(character: Model, bodyPartName: string?): BasePart?
	const preferred = findExactCharacterBodyPart(character, bodyPartName or DEFAULT_BODY_PART)
	if preferred ~= nil then
		return preferred
	end

	const defaultPart = character:FindFirstChild(DEFAULT_BODY_PART)
		or character:FindFirstChild("Torso")
		or character:FindFirstChild("UpperTorso")

	if defaultPart ~= nil and defaultPart:IsA("BasePart") then
		return defaultPart
	end

	return nil
end

const function getCharacterCosmeticsFolder(character: Model): Folder
	const folder = character:FindFirstChild(CHARACTER_COSMETICS_FOLDER)
	if folder ~= nil and folder:IsA("Folder") then
		return folder
	end

	const newFolder = Instance.new("Folder")
	newFolder.Name = CHARACTER_COSMETICS_FOLDER
	newFolder.Parent = character
	return newFolder
end

const function getOrCreateAttachment(
	part: BasePart,
	attachmentName: string,
	position: Vector3
): Attachment
	const existing = part:FindFirstChild(attachmentName)
	if existing ~= nil and existing:IsA("Attachment") then
		return existing
	end

	const attachment = Instance.new("Attachment")
	attachment.Name = attachmentName
	attachment.Position = position
	attachment.Parent = part
	return attachment
end

const function forEachInstance(root: Instance, callback: (Instance) -> ()): ()
	callback(root)
	for _, descendant in root:GetDescendants() do
		callback(descendant)
	end
end

const function markCosmeticInstance(
	instance: Instance,
	category: CosmeticCategory,
	cosmeticId: string,
	templateName: string
): ()
	instance:SetAttribute(COSMETIC_CATEGORY_ATTRIBUTE, category)
	instance:SetAttribute(COSMETIC_ID_ATTRIBUTE, cosmeticId)
	instance:SetAttribute(COSMETIC_TEMPLATE_ATTRIBUTE, templateName)
end

const function markCosmeticTree(
	root: Instance,
	category: CosmeticCategory,
	cosmeticId: string,
	templateName: string
): ()
	forEachInstance(root, function(instance: Instance)
		markCosmeticInstance(instance, category, cosmeticId, templateName)
	end)
end

function CosmeticAppearance.removeCategoryFromCharacter(
	character: Model,
	category: CosmeticCategory
): ()
	const toDestroy: { Instance } = {}

	for _, descendant in character:GetDescendants() do
		if descendant:GetAttribute(COSMETIC_CATEGORY_ATTRIBUTE) == category then
			table.insert(toDestroy, descendant)
		end
	end

	for _, instance in toDestroy do
		instance:Destroy()
	end
end

const function configureTrailAttachments(root: Instance, bodyPart: BasePart, item: Placement): ()
	const attachment0 = getOrCreateAttachment(
		bodyPart,
		item.attachment0Name or DEFAULT_TRAIL_ATTACHMENT0,
		item.position0 or Vector3.new(0, 1, 0)
	)
	const attachment1 = getOrCreateAttachment(
		bodyPart,
		item.attachment1Name or DEFAULT_TRAIL_ATTACHMENT1,
		item.position1 or Vector3.new(0, -1, 0)
	)

	forEachInstance(root, function(instance: Instance)
		if instance:IsA("Trail") then
			instance.Attachment0 = instance.Attachment0 or attachment0
			instance.Attachment1 = instance.Attachment1 or attachment1
		end
	end)
end

const function isAuraEffect(instance: Instance): boolean
	return instance:IsA("ParticleEmitter")
		or instance:IsA("Fire")
		or instance:IsA("Smoke")
		or instance:IsA("Sparkles")
		or instance:IsA("Beam")
		or instance:IsA("Trail")
		or instance:IsA("PointLight")
		or instance:IsA("SpotLight")
		or instance:IsA("SurfaceLight")
		or instance:IsA("BillboardGui")
		or instance:IsA("SurfaceGui")
end

const function canBeAuraBodyPartContainer(instance: Instance): boolean
	return instance:IsA("BasePart") or instance:IsA("Folder") or instance:IsA("Model")
end

const function hasAuraBodyPartContainers(root: Instance, character: Model): boolean
	for _, descendant in root:GetDescendants() do
		if
			canBeAuraBodyPartContainer(descendant)
			and findExactCharacterBodyPart(character, descendant.Name) ~= nil
		then
			return true
		end
	end

	return false
end

const function prepareAuraPart(part: BasePart): ()
	part.Anchored = false
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
end

const function weldAuraPart(part: BasePart, targetPart: BasePart): ()
	prepareAuraPart(part)

	const weld = Instance.new("WeldConstraint")
	weld.Part0 = targetPart
	weld.Part1 = part
	weld.Parent = part
end

const function moveAuraPart(
	part: BasePart,
	targetPart: BasePart,
	sourcePart: BasePart?,
	cosmeticsFolder: Folder
): ()
	const relativeCFrame = if sourcePart ~= nil
		then sourcePart.CFrame:ToObjectSpace(part.CFrame)
		else CFrame.identity

	part.CFrame = targetPart.CFrame * relativeCFrame
	part.Parent = cosmeticsFolder
	weldAuraPart(part, targetPart)
end

const function moveAuraModel(
	model: Model,
	targetPart: BasePart,
	sourcePart: BasePart?,
	cosmeticsFolder: Folder
): ()
	const relativeCFrame = if sourcePart ~= nil
		then sourcePart.CFrame:ToObjectSpace(model:GetPivot())
		else CFrame.identity

	model:PivotTo(targetPart.CFrame * relativeCFrame)
	model.Parent = cosmeticsFolder

	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			weldAuraPart(descendant, targetPart)
		end
	end
end

local applyAuraObject: (Instance, BasePart, BasePart?, Folder) -> boolean

const function applyAuraContainerChildren(
	container: Instance,
	targetPart: BasePart,
	sourcePart: BasePart?,
	cosmeticsFolder: Folder
): boolean
	local applied = false

	for _, child in container:GetChildren() do
		applied = applyAuraObject(child, targetPart, sourcePart, cosmeticsFolder) or applied
	end

	return applied
end

applyAuraObject = function(
	instance: Instance,
	targetPart: BasePart,
	sourcePart: BasePart?,
	cosmeticsFolder: Folder
): boolean
	if
		instance:IsA("Attachment")
		or isAuraEffect(instance)
		or instance:IsA("Decal")
		or instance:IsA("Texture")
	then
		instance.Parent = targetPart
		return true
	elseif instance:IsA("BasePart") then
		moveAuraPart(instance, targetPart, sourcePart, cosmeticsFolder)
		return true
	elseif instance:IsA("Model") then
		moveAuraModel(instance, targetPart, sourcePart, cosmeticsFolder)
		return true
	elseif instance:IsA("Folder") then
		return applyAuraContainerChildren(instance, targetPart, sourcePart, cosmeticsFolder)
	end

	return false
end

function CosmeticAppearance.dressTrail(
	character: Model,
	cosmeticId: string,
	template: Instance,
	item: Placement,
	who: string
): boolean
	const templateName = template.Name
	const bodyPart = findCharacterBodyPart(character, item.bodyPart)
	if bodyPart == nil then
		LogService:Warn(
			'Trail cosmetic "{cosmetic}" could not find a character body part for {who}.',
			{ cosmetic = cosmeticId, who = who }
		)
		return false
	end

	const clone = template:Clone()
	markCosmeticTree(clone, "Trails", cosmeticId, templateName)
	configureTrailAttachments(clone, bodyPart, item)

	if clone:IsA("Attachment") then
		clone.Parent = bodyPart
	else
		clone.Parent = getCharacterCosmeticsFolder(character)
	end

	return true
end

const function applyAuraTemplateToCharacter(
	template: Instance,
	character: Model,
	cosmeticId: string,
	item: Placement
): boolean
	const bodyPart = findCharacterBodyPart(character, item.bodyPart)
	if bodyPart == nil then
		LogService:Warn(
			'Aura cosmetic "{cosmetic}" could not find a character body part.',
			{ cosmetic = cosmeticId }
		)
		return false
	end

	const clone = template:Clone()
	markCosmeticTree(clone, "Auras", cosmeticId, template.Name)

	const cosmeticsFolder = getCharacterCosmeticsFolder(character)

	if clone:IsA("BasePart") then
		moveAuraPart(clone, bodyPart, nil, cosmeticsFolder)
		return true
	end

	const fitsToBodyParts = hasAuraBodyPartContainers(clone, character)
	if clone:IsA("Model") and not fitsToBodyParts then
		moveAuraModel(clone, bodyPart, nil, cosmeticsFolder)
		return true
	end

	local applied = false
	if fitsToBodyParts then
		for _, descendant in clone:GetDescendants() do
			if not canBeAuraBodyPartContainer(descendant) then
				continue
			end

			const targetPart = findExactCharacterBodyPart(character, descendant.Name)
			if targetPart == nil then
				continue
			end

			const sourcePart = if descendant:IsA("BasePart") then descendant else nil
			applied = applyAuraContainerChildren(
				descendant,
				targetPart,
				sourcePart,
				cosmeticsFolder
			) or applied
		end
	else
		applied = applyAuraContainerChildren(clone, bodyPart, nil, cosmeticsFolder)
	end

	clone:Destroy()
	return applied
end

function CosmeticAppearance.dressAura(
	character: Model,
	cosmeticId: string,
	template: Instance,
	item: Placement,
	who: string
): boolean
	const templateName = template.Name
	if template:IsA("Folder") or template:IsA("Model") or template:IsA("BasePart") then
		return applyAuraTemplateToCharacter(template, character, cosmeticId, item)
	end

	const bodyPart = findCharacterBodyPart(character, item.bodyPart)
	if bodyPart == nil then
		LogService:Warn(
			'Aura cosmetic "{cosmetic}" could not find a character body part for {who}.',
			{ cosmetic = cosmeticId, who = who }
		)
		return false
	end

	const clone = template:Clone()
	markCosmeticTree(clone, "Auras", cosmeticId, templateName)

	if clone:IsA("Attachment") then
		clone.Parent = bodyPart
	elseif isAuraEffect(clone) then
		clone.Parent = getOrCreateAttachment(
			bodyPart,
			item.attachmentName or DEFAULT_AURA_ATTACHMENT,
			Vector3.zero
		)
	else
		clone.Parent = getCharacterCosmeticsFolder(character)
	end

	return true
end

return CosmeticAppearance
