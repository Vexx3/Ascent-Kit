const ServerStorage = game:GetService("ServerStorage")

const SHOP_ITEMS_FOLDER = "TicketShopItems"
const TOOLS_FOLDER = "Tools"
const COSMETICS_FOLDER = "Cosmetics"
const COMPLETION_TOOLS_FOLDER = "CompletionTools"

const ItemAssets = {}

const function folderIn(parent: Instance, name: string, create: boolean?): Folder?
	if const existing = parent:FindFirstChild(name) then
		return if existing:IsA("Folder") then existing else nil
	end
	if create ~= true then
		return nil
	end

	const folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

const function shopItemsRoot(create: boolean?): Folder?
	return folderIn(ServerStorage, SHOP_ITEMS_FOLDER, create)
end

function ItemAssets.toolsFolder(create: boolean?): Folder?
	const root = shopItemsRoot(create)
	return if root ~= nil then folderIn(root, TOOLS_FOLDER, create) else nil
end

function ItemAssets.cosmeticFolder(category: string, create: boolean?): Folder?
	const root = folderIn(ServerStorage, COSMETICS_FOLDER, create)
	return if root ~= nil then folderIn(root, category, create) else nil
end

function ItemAssets.completionRoot(create: boolean?): Folder?
	return folderIn(ServerStorage, COMPLETION_TOOLS_FOLDER, create)
end

function ItemAssets.findTool(toolName: string): Tool?
	const tools = ItemAssets.toolsFolder()
	const found = if tools ~= nil then tools:FindFirstChild(toolName) else nil
	return if found ~= nil and found:IsA("Tool") then found else nil
end

function ItemAssets.findCosmetic(category: string, templateName: string): Instance?
	const folder = ItemAssets.cosmeticFolder(category)
	return if folder ~= nil then folder:FindFirstChild(templateName) else nil
end

function ItemAssets.looseTools(): { Tool }
	const loose: { Tool } = {}
	const root = shopItemsRoot()
	if root == nil then
		return loose
	end

	for _, child in root:GetChildren() do
		if child:IsA("Tool") then
			table.insert(loose, child)
		end
	end
	return loose
end

return ItemAssets
