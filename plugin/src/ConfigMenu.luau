const ScriptEditorService = game:GetService("ScriptEditorService")
const Selection = game:GetService("Selection")

const ConfigModules = require("@Plugin/ConfigModules")

const ConfigMenu = {}

local menu: PluginMenu? = nil
local builds = 0

function ConfigMenu.showAsync(pluginObject: Plugin): ()
	const current = menu or pluginObject:CreatePluginMenu("AscentConfigMenu", "Config")
	menu = current
	current:Clear()
	builds += 1

	const folder = ConfigModules.folder()
	if folder == nil then
		current:AddNewAction(
			`AscentConfig{builds}_None`,
			"This place has no ReplicatedStorage > Config",
			""
		)
		current:ShowAsync()
		return
	end

	const selectFolder =
		current:AddNewAction(`AscentConfig{builds}_Folder`, "Select the Config folder", "")
	current:AddSeparator()
	const modules: { [PluginAction]: ModuleScript } = {}
	for _, module in ConfigModules.all() do
		const action = current:AddNewAction(`AscentConfig{builds}_{module.Name}`, module.Name, "")
		modules[action] = module
	end

	const picked: PluginAction? = current:ShowAsync()
	if picked == nil then
		return
	end
	if picked == selectFolder then
		Selection:Set({ folder })
		return
	end
	const module: ModuleScript? = modules[picked]
	if module ~= nil then
		ScriptEditorService:OpenScriptDocumentAsync(module)
	end
end

return ConfigMenu
