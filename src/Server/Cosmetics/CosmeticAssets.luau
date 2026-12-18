const ServerStorage = game:GetService("ServerStorage")

const ConfigTypes = require("@Shared/ConfigTypes")
const CosmeticAppearance = require("@Shared/Cosmetics/CosmeticAppearance")

type CosmeticCategory = ConfigTypes.CosmeticCategory
type CosmeticItem = ConfigTypes.CosmeticItem

const COSMETICS_FOLDER = "Cosmetics"
const TRAILS_FOLDER = "Trails"
const AURAS_FOLDER = "Auras"
const CosmeticAssets = {}

const function getCosmeticsFolder(): Folder?
	const folder = ServerStorage:FindFirstChild(COSMETICS_FOLDER)
	if folder ~= nil and folder:IsA("Folder") then
		return folder
	end

	return nil
end

function CosmeticAssets.categoryFolder(category: CosmeticCategory): Folder?
	const root = getCosmeticsFolder()
	const folderName = if category == "Trails" then TRAILS_FOLDER else AURAS_FOLDER
	const folder = if root ~= nil then root:FindFirstChild(folderName) else nil
	if folder ~= nil and folder:IsA("Folder") then
		return folder
	end

	return nil
end

function CosmeticAssets.findTemplate(category: CosmeticCategory, templateName: string): Instance?
	const folder = CosmeticAssets.categoryFolder(category)
	return if folder ~= nil then folder:FindFirstChild(templateName) else nil
end

function CosmeticAssets.apply(
	character: Model,
	category: CosmeticCategory,
	cosmeticId: string,
	item: CosmeticItem
): boolean
	const templateName = item.template or cosmeticId
	const template = CosmeticAssets.findTemplate(category, templateName)
	if template == nil then
		warn(`Cosmetic "{cosmeticId}" is missing template "{templateName}".`)
		return false
	end
	return if category == "Trails"
		then CosmeticAppearance.dressTrail(character, cosmeticId, template, item, character.Name)
		else CosmeticAppearance.dressAura(
			character,
			cosmeticId,
			template,
			item,
			character.Name
		)
end

return CosmeticAssets
