const Support = require("./Support")
const fs = require("@lune/fs")

const CONFIG_FOLDER = "src/Config/"

const PlaceModel = Support.load("plugin/src/PlaceModel.luau", {
	["@Plugin/ConfigModules"] = {},
	["@Plugin/ItemConfig"] = {},
}, { ServerStorage = {}, TextChatService = {}, Workspace = {} })

const shipped: { string } = {}
for _, file in fs.readDir(CONFIG_FOLDER) do
	table.insert(shipped, (string.gsub(file, "%.luau$", "")))
end
table.sort(shipped)
const listed = table.clone(PlaceModel.CONFIG_MODULES)
table.sort(listed)
assert(
	table.concat(listed, ",") == table.concat(shipped, ","),
	`the plugin expects Config to hold {table.concat(listed, ", ")}, and it ships {table.concat(
		shipped,
		", "
	)}`
)

const replicated = Support.service("ReplicatedStorage")
const config = Support.engine.Instance.new("Folder")
config.Name = "Config"
config.Parent = replicated
const towers = Support.engine.Instance.new("ModuleScript")
towers.Name = "Towers"
towers.Source = "return {}"
towers.Parent = config
const settings = Support.engine.Instance.new("ModuleScript")
settings.Name = "Settings"
settings.Parent = config

local now = 0
const reader = Support.load(
	"plugin/src/ConfigModules.luau",
	{},
	{ ReplicatedStorage = replicated },
	{
		os = {
			clock = function()
				return now
			end,
		},
		require = function(module: ModuleScript)
			return { folder = module.Parent, source = module.Source }
		end,
	}
)
const first = reader.read("Towers")
assert(
	first.folder ~= config and reader.read("Settings").folder == first.folder,
	"Config modules share one detached copy"
)
now += 1
assert(reader.read("Towers") == first, "unmodified Config modules stay cached")
settings.Source = "return { changed = true }"
now += 1
assert(
	reader.read("Towers").folder ~= first.folder,
	"a sibling edit refreshes dependent Config modules"
)
assert(reader.read("Settings").source == settings.Source, "the refreshed module reads the edit")
reader.forget()

print(`PASS the plugin's Config modules: all {#shipped}, and nothing else`)

return nil
