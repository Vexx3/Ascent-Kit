const Workspace = game:GetService("Workspace")

const ATTRIBUTE = "AscentPortalTargets"
const SEPARATOR = ","

const Portals = {}

function Portals.publish(targets: { string }): ()
	if const towers = Workspace:FindFirstChild("Towers") then
		towers:SetAttribute(ATTRIBUTE, table.concat(targets, SEPARATOR))
	end
end

function Portals.changed(): RBXScriptSignal?
	const towers = Workspace:FindFirstChild("Towers")
	return if towers ~= nil then towers:GetAttributeChangedSignal(ATTRIBUTE) else nil
end

function Portals.leadsTo(name: string): boolean
	const towers = Workspace:FindFirstChild("Towers")
	const value = if towers ~= nil then towers:GetAttribute(ATTRIBUTE) else nil
	return type(value) == "string" and table.find(string.split(value, SEPARATOR), name) ~= nil
end

return Portals
