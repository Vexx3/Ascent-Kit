const NumberInput = {}

export type Rules = {
	whole: boolean?,
	min: number?,
	max: number?,
	optional: boolean?,
}

function NumberInput.parse(text: string, rules: Rules): (boolean, number?, string?)
	const trimmed = string.match(text, "^%s*(.-)%s*$") or ""
	if trimmed == "" then
		if rules.optional == true then
			return true, nil, nil
		end
		return false, nil, "needs a number"
	end

	const value = tonumber(trimmed)
	if value == nil or not math.isfinite(value) then
		return false, nil, `"{trimmed}" is not a number`
	end
	if rules.whole == true and value % 1 ~= 0 then
		return false, nil, "must be a whole number"
	end
	if rules.min ~= nil and value < rules.min then
		return false, nil, `must be at least {rules.min}`
	end
	if rules.max ~= nil and value > rules.max then
		return false, nil, `must be at most {rules.max}`
	end
	return true, value, nil
end

function NumberInput.format(value: number?): string
	if value == nil then
		return ""
	end
	if value % 1 == 0 and math.abs(value) < 2 ^ 53 then
		return string.format("%d", value)
	end
	return tostring(value)
end

return NumberInput
