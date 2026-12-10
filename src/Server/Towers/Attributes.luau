const Attributes = {}

function Attributes.getInt(instance: Instance, name: string): number?
	const child = instance:FindFirstChild(name)
	if child ~= nil and child:IsA("IntValue") then
		return child.Value
	end
	const value = instance:GetAttribute(name)
	return if typeof(value) == "number" then value else nil
end

function Attributes.getString(instance: Instance, name: string): string?
	const child = instance:FindFirstChild(name)
	if child ~= nil and child:IsA("StringValue") then
		return child.Value
	end
	const value = instance:GetAttribute(name)
	return if typeof(value) == "string" then value else nil
end

function Attributes.getBoolean(instance: Instance, name: string): boolean?
	const child = instance:FindFirstChild(name)
	if child ~= nil and child:IsA("BoolValue") then
		return child.Value
	end
	const value = instance:GetAttribute(name)
	return if typeof(value) == "boolean" then value else nil
end

return Attributes
