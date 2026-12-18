const Workspace = game:GetService("Workspace")

const ConfigTypes = require("@Shared/ConfigTypes")
const CosmeticAppearance = require("@Shared/Cosmetics/CosmeticAppearance")
const InstanceDelivery = require("@Shared/InstanceDelivery")
const Trove = require("@Packages/trove")

const PreviewRig = {}

const function sanitize(rig: Model): ()
	for _, descendant in rig:GetDescendants() do
		if descendant:IsA("BaseScript") then
			descendant.Enabled = false
		elseif descendant:IsA("BasePart") then
			descendant.Anchored = descendant.Name == "HumanoidRootPart"
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
		end
	end
end

const function wearPlayerAppearanceAsync(rig: Model, character: Model?): ()
	if character == nil then
		return
	end
	const source = character:FindFirstChildOfClass("Humanoid")
	const target = rig:FindFirstChildOfClass("Humanoid")
	if source == nil or target == nil then
		return
	end

	const read, description = pcall(function()
		return source:GetAppliedDescription()
	end)
	if not read then
		return
	end

	pcall(function()
		target:ApplyDescriptionAsync(description)
	end)
	description:Destroy()
end

function PreviewRig.buildAsync(
	player: Player,
	source: Model,
	asset: Instance,
	category: ConfigTypes.CosmeticCategory,
	cosmeticId: string,
	trove: Trove.Trove,
	isCurrent: () -> boolean
): Model?
	const template = asset:GetChildren()[1]
	if
		template == nil
		or not source.Archivable
		or source:FindFirstChild("HumanoidRootPart") == nil
	then
		return nil
	end
	const rig = trove:Clone(source) :: Model
	rig.Name = "AscentPreviewRig"
	sanitize(rig)
	-- ApplyDescriptionAsync requires a parent. Keep the model out of the scene until it is ready.
	rig.Parent = asset.Parent
	wearPlayerAppearanceAsync(rig, player.Character)
	if not isCurrent() or template.Parent ~= asset then
		return nil
	end
	const humanoid = rig:FindFirstChildOfClass("Humanoid")
	if humanoid ~= nil then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end

	const placement = {
		bodyPart = asset:GetAttribute("BodyPart") :: string?,
		attachmentName = asset:GetAttribute("AttachmentName") :: string?,
		attachment0Name = asset:GetAttribute("Attachment0Name") :: string?,
		attachment1Name = asset:GetAttribute("Attachment1Name") :: string?,
		position0 = asset:GetAttribute("Position0") :: Vector3?,
		position1 = asset:GetAttribute("Position1") :: Vector3?,
	}
	const dressed = if category == "Trails"
		then CosmeticAppearance.dressTrail(rig, cosmeticId, template, placement, player.Name)
		else CosmeticAppearance.dressAura(rig, cosmeticId, template, placement, player.Name)
	if not dressed then
		return nil
	end
	InstanceDelivery.resume(rig)
	sanitize(rig)
	rig:PivotTo(source:GetPivot())
	rig.Parent = Workspace
	return rig
end

return PreviewRig
