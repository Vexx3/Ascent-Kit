const Players = game:GetService("Players")

const ConfigTypes = require("@Shared/ConfigTypes")
const Cooldown = require("@Server/Cooldown")
const CosmeticAssets = require("@Server/Cosmetics/CosmeticAssets")
const CosmeticUnlocks = require("@Server/Cosmetics/CosmeticUnlocks")
const EconomyFeatures = require("@Shared/Shop/EconomyFeatures")
const InstanceDelivery = require("@Shared/InstanceDelivery")

type CosmeticCategory = ConfigTypes.CosmeticCategory

const requests = Cooldown.every(0.5)
const previews: { [Player]: Folder? } = {}
const latestRequest: { [Player]: number? } = {}

const PreviewAssets = {}

function PreviewAssets.clear(player: Player, requestId: number): ()
	if requestId < (latestRequest[player] or 0) then
		return
	end
	latestRequest[player] = requestId
	const previous = previews[player]
	if previous ~= nil then
		previews[player] = nil
		previous:Destroy()
	end
end

function PreviewAssets.send(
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
		or not EconomyFeatures.cosmeticCategoryEnabled(category)
		or not requests.allow(player)
	then
		return nil
	end

	const item = CosmeticUnlocks.getCosmetic(category, cosmeticId)
	if item == nil then
		return nil
	end
	const template = CosmeticAssets.findTemplate(category, item.template or cosmeticId)
	if template == nil or not template.Archivable or template:IsA("LuaSourceContainer") then
		return nil
	end
	PreviewAssets.clear(player, requestId)
	const folder = Instance.new("Folder")
	folder.Name = `AscentPreview{requestId}`
	folder:SetAttribute("BodyPart", item.bodyPart)
	folder:SetAttribute("AttachmentName", item.attachmentName)
	folder:SetAttribute("Attachment0Name", item.attachment0Name)
	folder:SetAttribute("Attachment1Name", item.attachment1Name)
	folder:SetAttribute("Position0", item.position0)
	folder:SetAttribute("Position1", item.position1)

	const copy = template:Clone()
	for _, child in copy:GetDescendants() do
		if child:IsA("LuaSourceContainer") then
			child:Destroy()
		end
	end
	copy.Parent = folder
	const delivery = InstanceDelivery.send(player, folder)
	if delivery ~= nil then
		previews[player] = folder
	end
	return delivery
end

function PreviewAssets.start(): ()
	Players.PlayerRemoving:Connect(function(player)
		PreviewAssets.clear(player, latestRequest[player] or 0)
		latestRequest[player] = nil
	end)
end

return PreviewAssets
