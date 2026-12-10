const CheckpointPlaces = {}

const function keyOf(position: Vector3): string
	return string.format("%.1f,%.1f,%.1f", position.X, position.Y, position.Z)
end

function CheckpointPlaces.keys(positions: { Vector3 }, frame: CFrame): { string }
	const seen: { [string]: number } = {}
	const keys: { string } = {}
	for _, position in positions do
		const key = keyOf(frame:PointToObjectSpace(position))
		const count = (seen[key] or 0) + 1
		seen[key] = count
		table.insert(keys, if count > 1 then `{key}#{count}` else key)
	end
	return keys
end

function CheckpointPlaces.encodeCFrame(cframe: CFrame, frame: CFrame): { number }
	return { frame:ToObjectSpace(cframe):GetComponents() }
end

function CheckpointPlaces.decodeCFrame(value: unknown, frame: CFrame): CFrame?
	if type(value) ~= "table" then
		return nil
	end
	const list = value :: { unknown }
	const components: { number } = {}
	for index = 1, 12 do
		const component = list[index]
		if type(component) ~= "number" or not math.isfinite(component) then
			return nil
		end
		components[index] = component
	end
	-- Spelled out: the type checker cannot match an unpacked list to an overload.
	return frame
		* CFrame.new(
			components[1],
			components[2],
			components[3],
			components[4],
			components[5],
			components[6],
			components[7],
			components[8],
			components[9],
			components[10],
			components[11],
			components[12]
		)
end

function CheckpointPlaces.number(value: unknown): number?
	return if type(value) == "number" and math.isfinite(value) then value else nil
end

return CheckpointPlaces
