const ConfigModules = require("@Plugin/ConfigModules")
const ConfigWriter = require("@Plugin/ConfigWriter")
const LuauSource = require("@Plugin/LuauSource")

const TowerConfig = {}

export type Entry = {
	name: string,
	difficulty: number,
	area: string,
	badgeId: number?,
	towerPoints: number?,
	allJumpsPoints: number?,
	type: string?,
	noBoosts: boolean?,
}

export type RatedName = { name: string, rating: number, color: Color3? }

type Mention = { module: string, line: number }

type Rush = {
	name: string,
	towers: { string },
}

function TowerConfig.read(): { [string]: any }?
	return ConfigModules.read("Towers")
end

function TowerConfig.entries(): { [string]: Entry }
	const config = TowerConfig.read()
	const entries: { [string]: Entry } = {}
	const towers = if config ~= nil then config.towers else nil
	if type(towers) ~= "table" then
		return entries
	end

	for acronym, entry in towers do
		if type(entry) == "table" then
			entries[tostring(acronym)] = entry :: Entry
		end
	end
	return entries
end

-- Acronyms this window has added since the place was opened. A write lands in
-- the editor before it reaches `Source` when the script is open with
-- collaborative editing on, and the fresh read goes by `Source`.
const addedThisSession: { [string]: boolean? } = {}

function TowerConfig.hasTower(acronym: string): boolean
	return addedThisSession[acronym] == true or TowerConfig.entries()[acronym] ~= nil
end

function TowerConfig.entry(acronym: string): Entry?
	return TowerConfig.entries()[acronym]
end

function TowerConfig.firstRating(): number
	const config = TowerConfig.read()
	const configured = if config ~= nil then config.firstRating else nil
	return if type(configured) == "number" and math.isfinite(configured)
		then math.floor(configured)
		else 1
end

function TowerConfig.difficultyNames(): { RatedName }
	const config = TowerConfig.read()
	const list = if config ~= nil then config.difficulties else nil
	const names: { RatedName } = {}
	if type(list) ~= "table" then
		return names
	end
	const first = TowerConfig.firstRating()
	for index, difficulty in list do
		if type(difficulty) == "table" and type(difficulty.name) == "string" then
			table.insert(names, {
				name = difficulty.name,
				rating = first + index - 1,
				color = if typeof(difficulty.color) == "Color3" then difficulty.color else nil,
			})
		end
	end
	table.sort(names, function(a: RatedName, b: RatedName): boolean
		return a.rating < b.rating
	end)
	return names
end

function TowerConfig.difficultyOf(rating: number): RatedName?
	const whole = math.floor(rating)
	for _, named in TowerConfig.difficultyNames() do
		if named.rating == whole then
			return named
		end
	end
	return nil
end

function TowerConfig.typeNames(): { string }
	const config = TowerConfig.read()
	const types = if config ~= nil then config.types else nil
	const names: { string } = {}
	if type(types) ~= "table" then
		return names
	end
	for key in types do
		table.insert(names, tostring(key))
	end
	table.sort(names)
	return names
end

function TowerConfig.rushes(): { Rush }
	const config = TowerConfig.read()
	const rushes = if config ~= nil then config.rushes else nil
	const list: { Rush } = {}
	if type(rushes) ~= "table" then
		return list
	end

	for key, rush in rushes do
		const towers: { string } = {}
		if type(rush) == "table" and type(rush.towers) == "table" then
			for _, acronym in rush.towers :: { unknown } do
				if type(acronym) == "string" and acronym ~= "" then
					table.insert(towers, acronym)
				end
			end
		end
		table.insert(list, { name = tostring(key), towers = towers })
	end

	table.sort(list, function(a: Rush, b: Rush): boolean
		return a.name < b.name
	end)
	return list
end

const ENTRY_INDENT = "\t\t"

function TowerConfig.entryLine(acronym: string, entry: Entry): string
	const cleanName = (string.gsub(entry.name, "[\r\n]", " "))
	const parts = {
		`name = {string.format("%q", cleanName)}`,
		`difficulty = {entry.difficulty}`,
	}
	if entry.area ~= "" then
		table.insert(parts, `area = {string.format("%q", entry.area)}`)
	end
	if entry.badgeId ~= nil and entry.badgeId > 0 then
		table.insert(parts, `badgeId = {entry.badgeId}`)
	end
	if entry.type ~= nil and entry.type ~= "" then
		table.insert(parts, `type = {string.format("%q", entry.type)}`)
	end

	return ENTRY_INDENT .. LuauSource.key(acronym) .. " = { " .. table.concat(parts, ", ") .. " },"
end

const function insertEntry(source: string, acronym: string, line: string): (string?, string?)
	const found, problem = LuauSource.tableEntries(source, "towers")
	if found == nil then
		return nil, problem
	end
	if found.entries[acronym] ~= nil then
		return nil, `Config > Towers already lists {acronym}.`
	end
	return string.sub(source, 1, found.insertAt) .. "\n" .. line .. "\n" .. string.sub(
		source,
		found.insertAt + 1
	),
		nil
end

function TowerConfig.addTowerAsync(acronym: string, line: string): (boolean, string)
	const ok, failure = ConfigWriter.editAsync("Towers", function(old: string)
		return insertEntry(old, acronym, line)
	end)
	if not ok then
		return false, failure or "Studio didn't save it. Copy the line and paste it in yourself."
	end

	addedThisSession[acronym] = true
	return true, ConfigWriter.said(`Added {acronym} to Config > Towers.`)
end

const function renameKey(source: string, old: string, new: string): (string?, string?)
	const found, problem = LuauSource.tableEntries(source, "towers")
	if found == nil then
		return nil, problem
	end
	if found.entries[new] ~= nil then
		return nil, `Config > Towers already lists {new}, so its line for {old} was left alone.`
	end
	const target = found.entries[old]
	if target ~= nil then
		return string.sub(source, 1, target.start - 1) .. LuauSource.key(new) .. string.sub(
			source,
			target.finish + 1
		),
			nil
	end
	return nil, `Couldn't find the line for {old} in Config > Towers.`
end

function TowerConfig.renameAsync(old: string, new: string): (boolean, string?)
	const ok, failure = ConfigWriter.editAsync("Towers", function(source: string)
		return renameKey(source, old, new)
	end)
	if ok then
		addedThisSession[old] = nil
		addedThisSession[new] = true
	end
	return ok, failure
end

function TowerConfig.mentions(acronym: string): { Mention }
	const escaped = LuauSource.escape(acronym)
	const quoted = `["']{escaped}["']`
	const key = `^%s*{escaped}%s*=`
	const found: { Mention } = {}
	for _, module in ConfigModules.all() do
		local line = 0
		for text in string.gmatch(ConfigWriter.sourceOf(module) .. "\n", "(.-)\n") do
			line += 1
			if string.match(text, "^%s*%-%-") ~= nil then
				continue
			end
			if string.find(text, quoted) ~= nil or string.find(text, key) ~= nil then
				table.insert(found, { module = module.Name, line = line })
			end
		end
	end
	return found
end

return TowerConfig
