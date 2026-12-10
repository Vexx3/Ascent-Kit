const Lighting = game:GetService("Lighting")

const Framework = require("@Client/ClientObjects/Framework")
const Instances = require("@Shared/Instances")

const INSTANT = TweenInfo.new(0)

export type Snapshot = { [string]: { [string]: unknown } }

type Encoded = { [string]: { [string]: unknown } }

const CheckpointLighting = {}

const function instanceFor(className: string): Instance?
	if className == "Lighting" then
		return Lighting
	end
	return Lighting:FindFirstChild(`LC{className}`)
end

function CheckpointLighting.capture(): Snapshot
	const snapshot: Snapshot = {}
	for className, properties in Framework.LightingManager.Templates.PlaceDefault do
		const target = instanceFor(className)
		if target == nil then
			continue
		end
		const values: { [string]: unknown } = {}
		for property in properties do
			-- Guarded per property: the list is the framework's, and one Roblox
			-- renames must cost that property rather than the whole snapshot.
			const read, value = Instances.readProperty(target, property)
			if read then
				values[property] = value
			end
		end
		snapshot[className] = values
	end
	return snapshot
end

const function encodeValue(value: unknown): unknown
	if type(value) == "number" then
		return if math.isfinite(value) then value else nil
	elseif type(value) == "boolean" or type(value) == "string" then
		return value
	elseif typeof(value) == "Color3" then
		const color = value :: Color3
		return { c = { color.R, color.G, color.B } }
	elseif typeof(value) == "Vector3" then
		const vector = value :: Vector3
		return { v = { vector.X, vector.Y, vector.Z } }
	end
	return nil
end

const function threeNumbers(value: unknown): (number?, number?, number?)
	if type(value) ~= "table" then
		return nil, nil, nil
	end
	const list = value :: { unknown }
	const first = if type(list[1]) == "number" then list[1] :: number else nil
	const second = if type(list[2]) == "number" then list[2] :: number else nil
	const third = if type(list[3]) == "number" then list[3] :: number else nil
	return first, second, third
end

const function decodeValue(value: unknown): unknown
	if type(value) == "number" or type(value) == "boolean" or type(value) == "string" then
		return value
	end
	if type(value) ~= "table" then
		return nil
	end
	const wrapped = value :: { [string]: unknown }
	const r, g, b = threeNumbers(wrapped.c)
	if r ~= nil and g ~= nil and b ~= nil then
		return Color3.new(r, g, b)
	end
	const x, y, z = threeNumbers(wrapped.v)
	if x ~= nil and y ~= nil and z ~= nil then
		return Vector3.new(x, y, z)
	end
	return nil
end

function CheckpointLighting.encode(snapshot: Snapshot): Encoded
	const encoded: Encoded = {}
	for className, values in snapshot do
		const properties: { [string]: unknown } = {}
		for property, value in values do
			properties[property] = encodeValue(value)
		end
		encoded[className] = properties
	end
	return encoded
end

function CheckpointLighting.decode(encoded: unknown): Snapshot?
	if type(encoded) ~= "table" then
		return nil
	end
	const templates = Framework.LightingManager.Templates.PlaceDefault
	const snapshot: Snapshot = {}
	for className, values in encoded :: { [string]: unknown } do
		const known = templates[className]
		if known == nil or type(values) ~= "table" then
			continue
		end
		const properties: { [string]: unknown } = {}
		for property, value in values :: { [string]: unknown } do
			if known[property] ~= nil then
				properties[property] = decodeValue(value)
			end
		end
		snapshot[className] = properties
	end
	return snapshot
end

function CheckpointLighting.restore(snapshot: Snapshot): ()
	for className, values in snapshot do
		Framework.LightingManager:ChangeLighting({
			Type = className,
			Configuration = values,
			TweenInfo = INSTANT,
		})
	end
end

return CheckpointLighting
