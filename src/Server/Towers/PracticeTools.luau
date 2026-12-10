const CollectionService = game:GetService("CollectionService")
const ServerStorage = game:GetService("ServerStorage")

const Tags = require("@Shared/Tags")

const PRACTICE_TAG = Tags.practiceTool

-- Carried as an attribute because a tool is free to rename itself --
-- Godmode says [ON] or [OFF] -- and the backpack still has to treat it as one
-- item. Read by Towers > Godmode and by Client > BackpackIdentity.
const TEMPLATE_NAME_ATTRIBUTE = "PracticeToolName"
const TOOLS_FOLDER = "PracticeTools"
const TOOL_NAMES = { "Noclip", "Heal", "Godmode" }

local templates: { Tool }? = nil
local warnedMissing = false

-- Looked up on first use: waiting at module scope for a folder a place might
-- not have would stall every server system that loads after this one.
const function getTemplates(): { Tool }
	if templates ~= nil then
		return templates
	end

	const found: { Tool } = {}
	if const folder = ServerStorage:FindFirstChild(TOOLS_FOLDER) then
		for _, toolName in TOOL_NAMES do
			const tool = folder:FindFirstChild(toolName)
			if tool ~= nil and tool:IsA("Tool") then
				table.insert(found, tool)
			end
		end
	end

	if #found < #TOOL_NAMES and not warnedMissing then
		warnedMissing = true
		warn(
			`Practice mode has no tools: ServerStorage.{TOOLS_FOLDER} needs {table.concat(
				TOOL_NAMES,
				" and "
			)}. ` .. "Practice mode still works, players just get no tools."
		)
	end

	templates = found
	return found
end

const PracticeTools = {}

function PracticeTools.remove(player: Player): ()
	const backpack = player:FindFirstChild("Backpack") :: Backpack?
	const starterGear = player:FindFirstChild("StarterGear") :: StarterGear?
	const character = player.Character

	const containers: { Instance? } = { backpack, starterGear, character }
	for _, container in containers do
		if container == nil then
			continue
		end
		for _, child in container:GetChildren() do
			if child:HasTag(PRACTICE_TAG) then
				child:Destroy()
			end
		end
	end
end

function PracticeTools.give(player: Player): ()
	PracticeTools.remove(player)

	const backpack = player:FindFirstChild("Backpack") :: Backpack?
	const starterGear = player:FindFirstChild("StarterGear") :: StarterGear?

	for _, template in getTemplates() do
		const backpackCopy = template:Clone()
		backpackCopy:SetAttribute(TEMPLATE_NAME_ATTRIBUTE, template.Name)
		backpackCopy:AddTag(PRACTICE_TAG)

		const starterCopy = template:Clone()
		starterCopy:SetAttribute(TEMPLATE_NAME_ATTRIBUTE, template.Name)
		starterCopy:AddTag(PRACTICE_TAG)

		if backpack ~= nil then
			backpackCopy.Parent = backpack
		else
			backpackCopy:Destroy()
		end

		if starterGear ~= nil then
			starterCopy.Parent = starterGear
		else
			starterCopy:Destroy()
		end
	end
end

function PracticeTools.tagged(): { Instance }
	return CollectionService:GetTagged(PRACTICE_TAG)
end

function PracticeTools.toolAdded(handler: (Instance) -> ()): RBXScriptConnection
	return CollectionService:GetInstanceAddedSignal(PRACTICE_TAG):Connect(handler)
end

return PracticeTools
