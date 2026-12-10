--[=[
	Finds and reads the `ReplicatedStorage > Config` modules of the open place.
	`require` caches, so a changed Config is loaded from a detached copy, built
	module by module so a package's PackageLink never comes along.
]=]

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const ConfigModules = {}

const RECHECK_SECONDS = 0.5

const cache: { [string]: ({ [string]: any } | false)? } = {}
local snapshot: Folder? = nil
local sources: { string } = {}
local checkedAt = -math.huge

const function configFolder(): Instance?
	return ReplicatedStorage:FindFirstChild("Config")
end

const function kitVersionSource(): string?
	const shared = ReplicatedStorage:FindFirstChild("Shared")
	const module = if shared ~= nil then shared:FindFirstChild("KitVersion") else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	const ok, source = pcall(function()
		return module.Source
	end)
	return if ok then source else nil
end

function ConfigModules.kitVersion(): string?
	const source = kitVersionSource()
	return if source ~= nil then string.match(source, 'version%s*=%s*"([^"]+)"') else nil
end

function ConfigModules.kitChannel(): string?
	const source = kitVersionSource()
	return if source ~= nil then string.match(source, 'channel%s*=%s*"([^"]+)"') else nil
end

function ConfigModules.kitConfigVersion(): number?
	const source = kitVersionSource()
	const found = if source ~= nil then string.match(source, "config%s*=%s*(%d+)") else nil
	return if found ~= nil then tonumber(found) else nil
end

function ConfigModules.folder(): Instance?
	return configFolder()
end

function ConfigModules.all(): { ModuleScript }
	const folder = configFolder()
	const modules: { ModuleScript } = {}
	if folder == nil then
		return modules
	end
	for _, child in folder:GetChildren() do
		if child:IsA("ModuleScript") then
			table.insert(modules, child)
		end
	end
	table.sort(modules, function(a: ModuleScript, b: ModuleScript): boolean
		return a.Name < b.Name
	end)
	return modules
end

function ConfigModules.find(name: string): ModuleScript?
	const folder = configFolder()
	const module = if folder ~= nil then folder:FindFirstChild(name) else nil
	return if module ~= nil and module:IsA("ModuleScript") then module else nil
end

function ConfigModules.asTable(value: unknown): { [string]: any }?
	return if type(value) == "table" then value :: { [string]: any } else nil
end

function ConfigModules.asText(value: unknown): string?
	return if type(value) == "string" and value ~= "" then value else nil
end

function ConfigModules.forget(): ()
	if snapshot ~= nil then
		snapshot:Destroy()
		snapshot = nil
	end
	checkedAt = -math.huge
	table.clear(sources)
	table.clear(cache)
end

const function configChanged(config: Instance): boolean
	const current: { string } = {}
	local changed = false
	for _, module in config:GetChildren() do
		if module:IsA("ModuleScript") then
			const source = module.Source
			const index = #current + 1
			changed = changed or sources[index] ~= module.Name or sources[index + 1] ~= source
			current[index] = module.Name
			current[index + 1] = source
		end
	end
	changed = changed or #sources ~= #current
	sources = current
	return changed
end

const function detachedCopy(config: Instance): Folder
	const copy = Instance.new("Folder")
	copy.Name = config.Name
	for _, module in config:GetChildren() do
		const cloned = if module:IsA("ModuleScript") then module:Clone() else nil
		if cloned ~= nil then
			cloned.Parent = copy
		end
	end
	return copy
end

function ConfigModules.packageLink(): PackageLink?
	const folder = configFolder()
	return if folder ~= nil then folder:FindFirstChildOfClass("PackageLink") else nil
end

export type PackageState = {
	version: number?,
	autoUpdate: boolean?,
	hasNewVersion: boolean?,
}

function ConfigModules.package(): PackageState?
	const link = ConfigModules.packageLink()
	if link == nil then
		return nil
	end
	const function read<T>(get: () -> T): T?
		const ok, value = pcall(get)
		return if ok then value else nil
	end
	return {
		version = read(function()
			return link.VersionNumber
		end),
		autoUpdate = read(function()
			return link.AutoUpdate
		end),
		hasNewVersion = read(function()
			return link.HasNewVersion
		end),
	}
end

function ConfigModules.read(name: string): { [string]: any }?
	const folder = configFolder()
	if folder == nil then
		ConfigModules.forget()
		return nil
	end
	const now = os.clock()
	if now - checkedAt >= RECHECK_SECONDS then
		checkedAt = now
		if configChanged(folder) and snapshot ~= nil then
			snapshot:Destroy()
			snapshot = nil
			table.clear(cache)
		end
	end
	const current = snapshot or detachedCopy(folder)
	snapshot = current
	const cached = cache[name]
	if cached ~= nil then
		return if type(cached) == "table" then cached else nil
	end

	const module = ConfigModules.find(name)
	if module == nil then
		return nil
	end

	const copy = current:FindFirstChild(name)
	local result = nil
	if copy ~= nil and copy:IsA("ModuleScript") then
		-- dynamic require: the detached copy shares the place's Config dependencies.
		const ok, loaded = pcall(require, copy)
		result = if ok then ConfigModules.asTable(loaded) else nil
	end
	if result == nil then
		-- dynamic require: this module belongs to whatever place the plugin was
		-- opened against, not to the plugin, so it is found by name and guarded.
		const ok, loaded = pcall(require, module)
		result = if ok then ConfigModules.asTable(loaded) else nil
	end
	if snapshot == current then
		cache[name] = if result ~= nil then result else false
	end
	return result
end

return ConfigModules
