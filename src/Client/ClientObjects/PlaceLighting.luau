const Lighting = game:GetService("Lighting")

const Framework = require("@Client/ClientObjects/Framework")
const Instances = require("@Shared/Instances")

const EXTRA_PROPERTIES: { [string]: { string } } = {
	Sky = { "CelestialBodiesShown" },
}

local started = false

const PlaceLighting = {}

const function isActive(instance: Instance): boolean
	if instance:IsA("PostEffect") then
		return instance.Enabled
	end
	return true
end

const function propertiesFor(className: string, defaults: { [string]: unknown }): { string }
	const properties = {}
	for property in defaults do
		table.insert(properties, property)
	end

	const extra = EXTRA_PROPERTIES[className]
	if extra ~= nil then
		for _, property in extra do
			table.insert(properties, property)
		end
	end
	return properties
end

--[=[
	Copies `source`'s values for `properties` onto `target` and reports what it
	moved. Guarded per property: the list is the framework's, and a Roblox
	release that renames one must cost that property rather than all lighting.
]=]
const function copyProperties(
	source: Instance,
	target: Instance,
	properties: { string }
): { [string]: unknown }
	const copied: { [string]: unknown } = {}
	for _, property in properties do
		const read, value = Instances.readProperty(source, property)
		if read and Instances.writeProperty(target, property, value) then
			copied[property] = value
		end
	end
	return copied
end

const function adoptClass(className: string, defaults: { [string]: unknown }): ()
	const managed = Lighting:FindFirstChild(`LC{className}`)
	if managed == nil then
		return
	end

	if next(defaults) == nil then
		-- Init skips a class whose `LC` name is taken and never registers an
		-- instance for it, leaving its lighting changers erroring. Nothing out
		-- here can repair that.
		warn(
			`Lighting already contained an "LC{className}"; lighting changers cannot drive {className} in this place.`
		)
		return
	end

	const duplicates: { Instance } = {}
	for _, child in Lighting:GetChildren() do
		if child ~= managed and child.ClassName == className and isActive(child) then
			table.insert(duplicates, child)
		end
	end
	if #duplicates == 0 then
		return
	end

	for property, value in
		copyProperties(duplicates[1], managed, propertiesFor(className, defaults))
	do
		defaults[property] = value
	end
	for _, duplicate in duplicates do
		duplicate:Destroy()
	end
end

function PlaceLighting.start(): ()
	if started then
		return
	end
	started = true

	for className, defaults in Framework.LightingManager.Templates.PlaceDefault do
		adoptClass(className, defaults)
	end
end

return PlaceLighting
