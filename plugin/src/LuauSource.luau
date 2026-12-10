const LuauSource = {}

type Token = { text: string, value: string?, start: number, finish: number }
type Span = { start: number, finish: number }
type TableEntries = { insertAt: number, entries: { [string]: Span } }

const RESERVED: { [string]: boolean } = {}
for word in
	string.gmatch(
		"and break do else elseif end false for function if in local nil not or repeat return then true until while",
		"%S+"
	)
do
	RESERVED[word] = true
end

--[=[
	`key` as Luau source for a table key: bare where it can be, quoted where it
	cannot. A bare `ToH:AC` stops the file parsing, breaking every Config read.
]=]
function LuauSource.key(key: string): string
	if not RESERVED[key] and string.match(key, "^[%a_][%w_]*$") ~= nil then
		return key
	end
	return `[{string.format("%q", key)}]`
end

function LuauSource.escape(text: string): string
	return (string.gsub(text, "([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1"))
end

const ESCAPES = { a = "\a", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t", v = "\v" }

const function quoted(source: string, start: number): (string?, number)
	const quote = string.sub(source, start, start)
	const pieces: { string } = {}
	local index = start + 1
	while index <= #source do
		local char = string.sub(source, index, index)
		if char == quote then
			return table.concat(pieces), index
		elseif char == "\n" or char == "\r" then
			return nil, index
		elseif char ~= "\\" then
			table.insert(pieces, char)
		else
			index += 1
			char = string.sub(source, index, index)
			const escaped = (ESCAPES :: { [string]: string? })[char]
			if escaped ~= nil then
				table.insert(pieces, escaped)
			elseif char == "\\" or char == '"' or char == "'" or char == "\n" then
				table.insert(pieces, char)
			elseif char == "\r" then
				if string.sub(source, index + 1, index + 1) == "\n" then
					index += 1
				end
				table.insert(pieces, "\n")
			elseif char == "z" then
				while string.match(string.sub(source, index + 1, index + 1), "%s") ~= nil do
					index += 1
				end
			elseif char == "x" then
				const hex = string.sub(source, index + 1, index + 2)
				if not string.match(hex, "^%x%x$") then
					return nil, index
				end
				table.insert(pieces, string.char(tonumber(hex, 16) :: number))
				index += 2
			elseif string.match(char, "%d") ~= nil then
				const digits = string.match(source, "^%d%d?%d?", index) :: string
				const byte = tonumber(digits) :: number
				if byte > 255 then
					return nil, index
				end
				table.insert(pieces, string.char(byte))
				index += #digits - 1
			else
				-- Unsupported escapes are refused, never guessed while editing code.
				return nil, index
			end
		end
		index += 1
	end
	return nil, index
end

const function longString(source: string, start: number): (string?, number?)
	const equals = string.match(source, "^%[(=*)%[", start)
	if equals == nil then
		return nil, nil
	end
	const body = start + #equals + 2
	const first, last = string.find(source, "]" .. equals .. "]", body, true)
	if first == nil or last == nil then
		return nil, #source + 1
	end
	const value = string.gsub(string.sub(source, body, first - 1), "\r\n", "\n")
	return string.gsub(value, "^\n", ""), last
end

const function tokens(source: string): { Token }?
	const result: { Token } = {}
	local index = 1
	while index <= #source do
		const start = index
		const char = string.sub(source, index, index)
		if string.match(char, "%s") ~= nil then
			index += 1
			continue
		end
		if string.sub(source, index, index + 1) == "--" then
			const _, last = longString(source, index + 2)
			if last ~= nil then
				if last > #source then
					return nil
				end
				index = last + 1
			else
				index = string.find(source, "\n", index + 2, true) or (#source + 1)
			end
			continue
		end
		local value: string? = nil
		if char == '"' or char == "'" then
			value, index = quoted(source, start)
			if value == nil then
				return nil
			end
		elseif char == "`" then
			return nil
		elseif char == "[" then
			local last: number?
			value, last = longString(source, start)
			if last ~= nil then
				if value == nil then
					return nil
				end
				index = last
			end
		elseif string.match(char, "[%a_]") ~= nil then
			const word = string.match(source, "^[%a_][%w_]*", index) :: string
			index += #word - 1
		end
		table.insert(result, {
			text = if value ~= nil then "" else string.sub(source, start, index),
			value = value,
			start = start,
			finish = index,
		})
		index += 1
	end
	return result
end

-- Locate the returned literal directly or through a local or const binding.
const function returnedTable(all: { Token }): number?
	const function at(index: number): string
		return if all[index] ~= nil then all[index].text else ""
	end
	local last = if at(#all) == ";" then #all - 1 else #all
	local name: string? = nil
	if at(last - 1) == "return" then
		name = at(last)
		last -= 2
		if at(last) == ";" then
			last -= 1
		end
	end
	if at(last) ~= "}" then
		return nil
	end
	local opening = last
	local depth = 1
	while depth > 0 and opening > 1 do
		opening -= 1
		const token = at(opening)
		if token == "}" then
			depth += 1
		elseif token == "{" then
			depth -= 1
		end
	end
	if name == nil then
		return if at(opening - 1) == "return" then opening else nil
	end
	if at(opening - 1) ~= "=" then
		return nil
	end
	local key = opening - 2
	while at(key - 1) == "." do
		key -= 2
	end
	if at(key - 1) == ":" then
		key -= 2
	end
	const declaration = at(key - 1)
	return if at(key) == name and (declaration == "local" or declaration == "const")
		then opening
		else nil
end

-- Only direct, literal entries are editable. Comments and string contents
-- never become tokens, and computed keys/values require a manual edit.
function LuauSource.tableEntries(source: string, name: string): (TableEntries?, string?)
	const all = tokens(source)
	const problem = `Couldn't safely find the literal {name} table. Edit Config by hand.`
	if all == nil then
		return nil, problem
	end
	const root = returnedTable(all)
	if root == nil then
		return nil, problem
	end
	local depth = 1
	local opening: number? = nil
	for index = root + 1, #all do
		const token = all[index]
		const prev = all[index - 1].text
		if depth == 1 and token.text == "function" then
			return nil, problem
		end
		if depth == 1 and token.text == "[" and (prev == "{" or prev == "," or prev == ";") then
			-- A computed root key could override the literal field below.
			const key = all[index + 1]
			if
				key == nil
				or key.value == nil
				or key.value == name
				or all[index + 2] == nil
				or all[index + 2].text ~= "]"
			then
				return nil, problem
			end
		end
		if
			depth == 1
			and token.text == name
			and all[index + 1] ~= nil
			and all[index + 1].text == "="
		then
			if opening ~= nil or all[index + 2] == nil or all[index + 2].text ~= "{" then
				return nil, problem
			end
			opening = index + 2
		end
		if token.text == "{" then
			depth += 1
		elseif token.text == "}" then
			depth -= 1
			if depth == 0 then
				break
			end
		end
	end
	if opening == nil then
		return nil, problem
	end
	const entries: { [string]: Span } = {}
	local index = opening + 1
	while index <= #all do
		const first = all[index]
		if first.text == "}" then
			const after = all[index + 1]
			if after == nil or (after.text ~= "}" and after.text ~= "," and after.text ~= ";") then
				return nil, problem
			end
			return { insertAt = all[opening].finish, entries = entries }, nil
		end
		local key = first.text
		local finish = first.finish
		if
			first.text == "["
			and all[index + 1] ~= nil
			and all[index + 1].value ~= nil
			and all[index + 2] ~= nil
			and all[index + 2].text == "]"
		then
			key = all[index + 1].value :: string
			finish = all[index + 2].finish
			index += 3
		elseif
			not RESERVED[key]
			and string.match(key, "^[%a_][%w_]*$") ~= nil
			and first.value == nil
		then
			index += 1
		else
			return nil, problem
		end
		if
			all[index] == nil
			or all[index].text ~= "="
			or all[index + 1] == nil
			or all[index + 1].text ~= "{"
		then
			return nil, problem
		end
		if entries[key] ~= nil then
			return nil, problem
		end
		entries[key] = { start = first.start, finish = finish }
		index += 2
		local nested = 1
		while index <= #all and nested > 0 do
			const text = all[index].text
			if text == "{" then
				nested += 1
			elseif text == "}" then
				nested -= 1
			end
			index += 1
		end
		if all[index] ~= nil and (all[index].text == "," or all[index].text == ";") then
			index += 1
		elseif all[index] == nil or all[index].text ~= "}" then
			return nil, problem
		end
	end
	return nil, problem
end

return LuauSource
