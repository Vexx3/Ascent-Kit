const Support = require("./Support")
const fs = require("@lune/fs")
const luau = require("@lune/luau")

const LuauSource = Support.load("plugin/src/LuauSource.luau", {}, {})
const shipped = assert(LuauSource.tableEntries(fs.readFile("src/Config/Towers.luau"), "towers"))
assert(next(shipped.entries) ~= nil, "the shipped configuration remains editable")

local editorSource = "previous revision"
local forgotConfig = false
const ConfigWriter = Support.load("plugin/src/ConfigWriter.luau", {
	["@Plugin/ConfigModules"] = {
		find = function()
			return {}
		end,
		packageLink = function()
			return nil
		end,
		forget = function()
			forgotConfig = true
		end,
	},
}, {
	ScriptEditorService = {
		GetEditorSource = function()
			return editorSource
		end,
		UpdateSourceAsync = function(_, _, edit: (string) -> string)
			edit(editorSource)
			editorSource = edit("current revision")
		end,
	},
})
const edited = ConfigWriter.editAsync("Towers", function(source: string): (string?, string?)
	if source == "previous revision" then
		return nil, "the entry is missing"
	end
	return source .. " with the edit", nil
end)
assert(
	edited and forgotConfig and editorSource == "current revision with the edit",
	"a successful editor retry clears the earlier failure"
)

for _, acronym in { "ToH", "CoIL", "ETV5", "_private", "a1" } do
	assert(LuauSource.key(acronym) == acronym, `{acronym} is a legal key and stays bare`)
end

assert(LuauSource.key("ToH:AC") == '["ToH:AC"]', "a colon has to be bracket-quoted")
assert(LuauSource.key("ToH-AC") == '["ToH-AC"]', "and a hyphen")
assert(LuauSource.key("Tower 1") == '["Tower 1"]', "and a space")
assert(LuauSource.key("2Fast") == '["2Fast"]', "and a leading digit, which is not a name")
assert(LuauSource.key("") == '[""]', "and nothing at all, rather than writing ` = {`")

const quoted = LuauSource.key('To"H')
assert(
	string.find(quoted, '\\"', 1, true) ~= nil,
	"a quote in the name is escaped, not passed through"
)

assert(
	string.find("ToH-AC = {}", LuauSource.escape("ToH-AC")) ~= nil,
	"an escaped acronym finds itself"
)
assert(
	string.find("ToHXXAC = {}", LuauSource.escape("ToH-AC")) == nil,
	"and does not find something that merely looks like it under Lua's rules"
)
assert(
	pcall(function()
		return string.find("anything", LuauSource.escape("ToH[AC"))
	end),
	"a bracket in the acronym does not make a malformed pattern"
)
assert(
	pcall(function()
		return string.find("anything", LuauSource.escape("100%"))
	end),
	"nor does a percent"
)

const function hasEntry(source: string, acronym: string): boolean
	const found =
		assert(LuauSource.tableEntries("return { towers = {" .. source .. "\n} }", "towers"))
	return found.entries[acronym] ~= nil
end

assert(hasEntry('\n\t\tToH = { name = "x" },', "ToH"), "a bare entry is found")
assert(hasEntry('\n\t\t["ToH:AC"] = { name = "x" },', "ToH:AC"), "a bracketed entry is found")
assert(hasEntry("\n\t\t['ToH:AC'] = {},", "ToH:AC"), "however it was quoted")
assert(hasEntry('\n\t\t[ "ToH:AC" ] = {},', "ToH:AC"), "and however it was spaced")
assert(not hasEntry('\n\t\tToH = { name = "x" },', "ToH:AC"), "a different tower is not a match")
assert(
	not hasEntry('\n\t\t["ToHXAC"] = {},', "ToH:AC"),
	"and neither is one that differs only where a pattern would have wildcarded"
)

assert(
	not hasEntry('\n\t\ttowers = { "ToH", "CoIL" },', "ToH"),
	"a mention in a list is not an entry"
)

for _, key in { "end", "local", "true", "nil", 'To"H', "To'H", "To\\H", "ToH:AC", "a\n12" } do
	const source = "return { " .. LuauSource.key(key) .. " = {} }"
	const data = luau.load(source)()
	assert(data[key] ~= nil, `the generated key {key} compiles and round-trips`)
	assert(hasEntry("\n" .. LuauSource.key(key) .. " = {},", key), "and is found again")
end

local source = [==[
return {
 types = { Old = {} },
 towers = {
 --[=[
 Old = {},
 ]=]
 Old = { name = "Real", nested = { New = {} }, note = [[New = {}, }]] },
 },
 rushes = { Old = {}, New = {} },
}
]==]
const TowerConfig = Support.load("plugin/src/TowerConfig.luau", {
	["@Plugin/LuauSource"] = LuauSource,
	["@Plugin/ConfigModules"] = {
		read = function()
			return luau.load(source)()
		end,
	},
	["@Plugin/ConfigWriter"] = {
		editAsync = function(_name: string, edit: (string) -> (string?, string?))
			const updated, reason = edit(source)
			if updated == nil then
				return false, reason
			end
			source = updated
			return true, nil
		end,
		said = function(message: string): string
			return message
		end,
	},
}, {})
assert(TowerConfig.renameAsync("Old", "New"), "only direct tower keys count as duplicates")
const renamed = luau.load(source)()
assert(
	renamed.towers.New.name == "Real" and renamed.towers.Old == nil,
	"the actual key was renamed"
)
assert(renamed.types.Old ~= nil and renamed.rushes.Old ~= nil, "other tables stay intact")
assert(string.find(source, "\n Old = {},\n", 1, true) ~= nil, "the comment stays intact")
assert(TowerConfig.renameAsync("New", 'To"H'), "renames to escaped keys are valid")
assert(not TowerConfig.hasTower("New"), "renaming releases the previous session acronym")
assert(TowerConfig.renameAsync('To"H', "end"), "and escaped keys can be renamed again")
assert(luau.load(source)().towers["end"].name == "Real", "reserved keys remain valid Luau")
assert(
	not TowerConfig.addTowerAsync(
		"end",
		TowerConfig.entryLine("end", { name = "Duplicate", difficulty = 1, area = "" })
	),
	"duplicate reserved keys are refused"
)
source = 'return { towers = { ["To\\034H"] = {} } }'
assert(
	not TowerConfig.addTowerAsync('To"H', '["To\\"H"] = {},'),
	"equivalent escapes cannot create duplicate keys"
)
source = "return { towers = { Old = {}, Old = {} } }"
local unchanged = source
assert(
	not TowerConfig.renameAsync("Old", "New") and source == unchanged,
	"ambiguous keys are left untouched"
)
source = "return { towers = makeTowers() }"
unchanged = source
assert(
	not TowerConfig.renameAsync("Old", "New") and source == unchanged,
	"computed tables need a manual edit"
)
source = "local function helper() return { towers = { Old = {} } } end\nreturn buildConfig()"
unchanged = source
assert(
	not TowerConfig.renameAsync("Old", "New") and source == unchanged,
	"a helper's unrelated table is not treated as Config"
)
for _, config in
	{
		"local helper = { towers = { Old = {} } }\nreturn { towers = build() }",
		"local helper = { towers = { Old = {} } }\nlocal Config = {}\nreturn Config",
		'return { towers = { Old = {} }, ["towers"] = build() }',
		"return { towers = { Old = {} } and build() }",
		"local string = { towers = { Old = {} } }; return 'literal'",
	}
do
	source = config
	assert(
		not TowerConfig.renameAsync("Old", "New") and source == config,
		"only edit the returned tower list"
	)
end
for _, declaration in { "local", "const" } do
	source = "local helper = { towers = { Old = {} } }\n"
		.. declaration
		.. " Config = { towers = { Old = { live = true } } }; return Config;"
	assert(
		TowerConfig.renameAsync("Old", "New") and luau.load(source)().towers.New.live,
		"the returned binding is the edit target"
	)
end

print(
	"PASS plugin source: escaped and reserved keys, comments, duplicate detection and bounded edits"
)

return nil
