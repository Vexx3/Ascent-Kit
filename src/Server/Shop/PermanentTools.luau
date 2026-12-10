const ServerStorage = game:GetService("ServerStorage")

const TEMPLATES_FOLDER = "TicketShopItems"
const TOOLS_FOLDER = "Tools"
const GRANT_ID_ATTRIBUTE = "AscentPermanentToolId"
const GRANT_SOURCE_ATTRIBUTE = "AscentPermanentToolSource"
const TEMPLATE_ATTRIBUTE = "AscentPermanentToolTemplate"

const PermanentTools = {}

const function hasTool(container: Instance?, grantId: string, toolName: string): boolean
	if container == nil then
		return false
	end

	for _, child in container:GetChildren() do
		if
			child:IsA("Tool")
			and (child.Name == toolName or child:GetAttribute(GRANT_ID_ATTRIBUTE) == grantId)
		then
			return true
		end
	end

	return false
end

const function cloneTo(
	container: Instance?,
	template: Tool,
	grantId: string,
	source: string
): boolean
	if container == nil then
		return false
	end

	const copy = template:Clone()
	copy:SetAttribute(GRANT_ID_ATTRIBUTE, grantId)
	copy:SetAttribute(GRANT_SOURCE_ATTRIBUTE, source)
	copy:SetAttribute(TEMPLATE_ATTRIBUTE, template.Name)
	copy.Parent = container

	return true
end

function PermanentTools.findToolTemplate(toolName: string): Tool?
	const folder = ServerStorage:FindFirstChild(TEMPLATES_FOLDER)
	const tools = if folder ~= nil then folder:FindFirstChild(TOOLS_FOLDER) else nil
	if tools == nil or not tools:IsA("Folder") then
		return nil
	end

	const template = tools:FindFirstChild(toolName)
	return if template ~= nil and template:IsA("Tool") then template else nil
end

function PermanentTools.grant(
	player: Player,
	template: Tool,
	grantId: string,
	source: string
): boolean
	assert(grantId ~= "", "grantId cannot be empty")
	assert(source ~= "", "source cannot be empty")

	const toolName = template.Name
	const backpack = player:FindFirstChildOfClass("Backpack")
	const starterGear = player:FindFirstChild("StarterGear")
	const character = player.Character

	local granted = false
	if not hasTool(starterGear, grantId, toolName) then
		granted = cloneTo(starterGear, template, grantId, source) or granted
	end

	if not hasTool(backpack, grantId, toolName) and not hasTool(character, grantId, toolName) then
		granted = cloneTo(backpack, template, grantId, source) or granted
	end

	return granted
		or hasTool(starterGear, grantId, toolName)
		or hasTool(backpack, grantId, toolName)
end

function PermanentTools.revoke(player: Player, grantId: string): number
	local removed = 0
	const containers: { Instance? } = {
		player:FindFirstChild("StarterGear"),
		player:FindFirstChildOfClass("Backpack"),
		player.Character,
	}
	for _, container in containers do
		for _, child in container:GetChildren() do
			if child:IsA("Tool") and child:GetAttribute(GRANT_ID_ATTRIBUTE) == grantId then
				child:Destroy()
				removed += 1
			end
		end
	end
	return removed
end

return PermanentTools
