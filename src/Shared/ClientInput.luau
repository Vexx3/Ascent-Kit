--[=[
	Reading what a client sent. Blink guarantees a message's shape, not its
	contents, and Scribe does not bound a whole-table write, so these checks
	guard saved data. Watch for NaN: it passes every range check.
]=]

const MOUSE_BUTTONS: { [string]: boolean } =
	{ MouseButton1 = true, MouseButton2 = true, MouseButton3 = true }

const ClientInput = {}

function ClientInput.isFinite(value: unknown): boolean
	return type(value) == "number" and math.isfinite(value)
end

function ClientInput.name(value: unknown, maxLength: number): string?
	if type(value) ~= "string" or value == "" or #value > maxLength then
		return nil
	end
	return value
end

function ClientInput.clamped(value: unknown, minimum: number, maximum: number): number?
	if not ClientInput.isFinite(value) then
		return nil
	end
	return math.clamp(value :: number, minimum, maximum)
end

function ClientInput.wholeInRange(value: unknown, minimum: number, maximum: number): number?
	if not ClientInput.isFinite(value) then
		return nil
	end
	const number = value :: number
	if number % 1 ~= 0 or number < minimum or number > maximum then
		return nil
	end
	return number
end

function ClientInput.keyCode(value: unknown): string?
	if type(value) ~= "string" or Enum.KeyCode:FromName(value) == nil then
		return nil
	end
	return value
end

function ClientInput.binding(value: unknown): string?
	if type(value) == "string" and MOUSE_BUTTONS[value] then
		return value
	end
	return ClientInput.keyCode(value)
end

function ClientInput.names(list: { string }, maxEntries: number, maxLength: number): { string }
	const clean: { string } = {}
	for _, value in list do
		if #clean >= maxEntries then
			break
		end
		const name = ClientInput.name(value, maxLength)
		if name ~= nil then
			table.insert(clean, name)
		end
	end
	return clean
end

return ClientInput
