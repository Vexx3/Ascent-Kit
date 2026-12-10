const LogService = game:GetService("LogService")
const Players = game:GetService("Players")
const Workspace = game:GetService("Workspace")

const ConfigTypes = require("@Shared/ConfigTypes")
const Cooldown = require("@Server/Cooldown")
const CosmeticAssets = require("@Server/Cosmetics/CosmeticAssets")
const CosmeticUnlocks = require("@Server/Cosmetics/CosmeticUnlocks")
const EconomyFeatures = require("@Shared/Shop/EconomyFeatures")
const InstanceDelivery = require("@Shared/InstanceDelivery")

type CosmeticCategory = ConfigTypes.CosmeticCategory

const RIG_NAME = "Rig"
const REQUEST_COOLDOWN = 0.5

const PreviewRig = {}

const previews: { [Player]: Model? } = {}
const latestRequest: { [Player]: number? } = {}
const building: { [Player]: boolean? } = {}
const requests = Cooldown.every(REQUEST_COOLDOWN)
local warnedMissingRig = false
local started = false

function PreviewRig.clear(player: Player, requestId: number?): ()
	const latest = latestRequest[player] or 0
	if requestId ~= nil and requestId < latest then
		return
	end
	latestRequest[player] = requestId or latest + 1
	const existing = previews[player]
	previews[player] = nil
	if existing ~= nil then
		existing:Destroy()
	end
end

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

const function cloneRig(): Model?
	const source = Workspace:FindFirstChild(RIG_NAME)
	if source == nil or not source:IsA("Model") then
		if not warnedMissingRig then
			warnedMissingRig = true
			warn(
				`Cosmetic previews need a character Model called "{RIG_NAME}" in Workspace, and there is `
					.. "not one. The shop's Preview button will do nothing until there is."
			)
		end
		return nil
	end

	const root = source:FindFirstChild("HumanoidRootPart")
	if not source.Archivable or root == nil or not root:IsA("BasePart") then
		warn("Cosmetic preview Rig must be Archivable and contain a HumanoidRootPart.")
		return nil
	end
	const rig = source:Clone()

	const animate = rig:FindFirstChild("Animate")
	if animate ~= nil and animate:IsA("LocalScript") then
		animate.Enabled = false
	end

	sanitize(rig)

	const humanoid = rig:FindFirstChildOfClass("Humanoid")
	if humanoid ~= nil then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end

	return rig
end

const function wearPlayerAppearanceAsync(rig: Model, player: Player): ()
	const character = player.Character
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
	category: CosmeticCategory,
	cosmeticId: string,
	requestId: number
): InstanceDelivery.Descriptor?
	if
		player.Parent ~= Players
		or (category ~= "Trails" and category ~= "Auras")
		or #cosmeticId == 0
		or #cosmeticId > 64
		or requestId <= (latestRequest[player] or 0)
		or building[player]
		or not EconomyFeatures.cosmeticCategoryEnabled(category)
	then
		return nil
	end

	const item = CosmeticUnlocks.getCosmetic(category, cosmeticId)
	if item == nil or not requests.allow(player) then
		return nil
	end
	PreviewRig.clear(player, requestId)

	const inbox = InstanceDelivery.inbox(player)
	const rig = if inbox ~= nil then cloneRig() else nil
	if inbox == nil or rig == nil then
		return nil
	end

	-- Parented before it is dressed: ApplyDescriptionAsync refuses to run on a
	-- model that is not in the DataModel yet, and the failure is swallowed by
	-- the pcall into a grey mannequin with no explanation.
	rig.Name = `AscentPreviewRig{requestId}`
	previews[player] = rig
	building[player] = true
	rig.Parent = inbox

	const ok, dressed = pcall(function(): boolean
		wearPlayerAppearanceAsync(rig, player)
		if
			previews[player] ~= rig
			or latestRequest[player] ~= requestId
			or player.Parent ~= Players
		then
			return false
		end
		return if category == "Trails"
			then CosmeticAssets.dressTrail(rig, cosmeticId, item, `a preview for {player.Name}`)
			else CosmeticAssets.dressAura(rig, cosmeticId, item, `a preview for {player.Name}`)
	end)
	building[player] = nil

	if not ok or not dressed then
		if previews[player] == rig then
			previews[player] = nil
		end
		rig:Destroy()
		if not ok then
			LogService:Warn(
				"Cosmetic preview failed for {player}: {reason}",
				{ player = player.Name, userId = player.UserId, reason = tostring(dressed) }
			)
		end
		return nil
	end

	sanitize(rig)
	return InstanceDelivery.prepare(rig)
end

function PreviewRig.start(): ()
	if started then
		return
	end
	started = true

	Players.PlayerRemoving:Connect(function(player)
		PreviewRig.clear(player)
		latestRequest[player] = nil
	end)
end

return PreviewRig
