const Tags = require("@Shared/Tags")

const function valueOf(name: string): Instance?
	const handle = script:GetAttribute(name)
	return if typeof(handle) == "InstanceHandle" then handle:Get() else nil
end

const repo = valueOf("Repository")
const context = valueOf("Context")

-- dynamic require: the module is picked at run time out of the tower's own
-- content, so it cannot be named here.
const requireModule = require :: (ModuleScript) -> unknown

if context == nil then
	return
end

local body: ModuleScript? = nil

if context:IsA("StringValue") then
	const repoScript = if repo ~= nil
		then repo:FindFirstChild((context :: StringValue).Value)
		else nil

	if repoScript ~= nil and repoScript:IsA("ModuleScript") then
		const instance = repoScript:Clone()
		instance.Name = `RepoScriptInstantiation_{instance.Name}`
		instance.Parent = context.Parent
		body = instance
	end
elseif context:IsA("ModuleScript") then
	body = context
elseif context:IsA("ObjectValue") and context:HasTag(Tags.objectPointer) then
	body = (context :: ObjectValue).Value :: ModuleScript
end

if body ~= nil then
	const loaded = requireModule(body)
	if type(loaded) == "function" then
		task.spawn(loaded :: () -> ())
	else
		warn(`ClientObject module {body:GetFullName()} must return a function`)
	end
end
