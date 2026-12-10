const TEMPLATE_NAME_ATTRIBUTE = "PracticeToolName"

const BackpackIdentity = {}

function BackpackIdentity.keyFor(tool: Instance): string
	const template = tool:GetAttribute(TEMPLATE_NAME_ATTRIBUTE)
	return if type(template) == "string" then `Practice:{template}` else tool.Name
end

return BackpackIdentity
