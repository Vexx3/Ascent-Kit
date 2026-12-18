const ScriptEditorService = game:GetService("ScriptEditorService")
const TextChatService = game:GetService("TextChatService")
const Workspace = game:GetService("Workspace")

const ConfigModules = require("@Plugin/ConfigModules")
const HubChecks = require("@Plugin/HubChecks")
const PlaceConfig = require("@Plugin/PlaceConfig")
const PlaytestLog = require("@Plugin/PlaytestLog")
const PluginVersion = require("@Plugin/PluginVersion")
const TowerModel = require("@Plugin/TowerModel")
const Validate = require("@Plugin/Validate")

type Manifest = {
	version: string,
	tower: { [string]: string },
	hub: { [string]: string },
}

const LIST_LIMIT = 30

-- Every script in these comes from a file, so one the manifest lacks was added.
const CODE_TREES = {
	"ReplicatedStorage/Shared",
	"ServerScriptService/Server",
	"StarterPlayer/StarterPlayerScripts/Client",
}

-- The EToH framework also keeps scripts inside .rbxm pieces, which the manifest
-- can't see, so here only an edited or deleted script is told apart.
const FRAMEWORK_TREE = "ReplicatedStorage/Framework"

const SHORT_NAMES = {
	{ "ServerScriptService/", "" },
	{ "StarterPlayer/StarterPlayerScripts/", "" },
	{ "ReplicatedStorage/", "" },
}

const SupportReport = {}

-- FNV-1a, 32-bit, matching fingerprint() in scripts/build.cjs. The multiply by
-- 16777619 is split into 2^24 + 403 so it never leaves a double's exact range.
const function fingerprint(text: string): string
	const data = buffer.fromstring(text)
	local hash = 0x811c9dc5
	for index = 0, buffer.len(data) - 1 do
		hash = bit32.bxor(hash, buffer.readu8(data, index))
		hash = (bit32.lshift(hash, 24) + hash * 403) % 4294967296
	end
	return string.format("%08x", hash)
end

const function loadManifest(): Manifest?
	const parent = script.Parent
	const module = if parent ~= nil then parent:FindFirstChild("KitManifest") else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	-- dynamic require: KitManifest is written into the built plugin by scripts/build.cjs.
	const ok, loaded = pcall(require, module)
	if not ok or type(loaded) ~= "table" then
		return nil
	end
	return loaded :: Manifest
end

const function short(path: string): string
	for _, pair in SHORT_NAMES do
		const prefix = pair[1]
		if string.sub(path, 1, #prefix) == prefix then
			return pair[2] .. string.sub(path, #prefix + 1)
		end
	end
	return path
end

const function pathOf(instance: Instance): string
	const names: { string } = {}
	local node: Instance? = instance
	while node ~= nil and node ~= game do
		table.insert(names, 1, node.Name)
		node = node.Parent
	end
	return table.concat(names, "/")
end

const function find(path: string): Instance?
	local node: Instance? = game
	for name in string.gmatch(path, "[^/]+") do
		node = if node ~= nil then node:FindFirstChild(name) else nil
	end
	return node
end

const function sourceOf(instance: LuaSourceContainer): string?
	const ok, source = pcall(function()
		return ScriptEditorService:GetEditorSource(instance)
	end)
	return if ok and type(source) == "string" then source else nil
end

const function scriptsUnder(path: string): { [string]: string }
	const found: { [string]: string } = {}
	const root = find(path)
	if root == nil then
		return found
	end
	const candidates = root:QueryDescendants("LuaSourceContainer")
	if root:IsA("LuaSourceContainer") then
		table.insert(candidates, root)
	end
	for _, instance in candidates do
		const source = sourceOf(instance)
		if source ~= nil then
			found[pathOf(instance)] = fingerprint(source)
		end
	end
	return found
end

const function capped(lines: { string }, list: { string }, indent: string): ()
	table.sort(list)
	for index, item in list do
		if index > LIST_LIMIT then
			table.insert(lines, `{indent}...and {#list - LIST_LIMIT} more`)
			return
		end
		table.insert(lines, `{indent}{item}`)
	end
end

const function kitScripts(lines: { string }, kitVersion: string?): ()
	const manifest = loadManifest()
	if manifest == nil then
		table.insert(lines, "Kit scripts: can't check, this plugin has no record of the kit.")
		return
	end
	if manifest.version ~= kitVersion then
		table.insert(
			lines,
			`Kit scripts: can't check, the plugin is from {manifest.version} and the place runs `
				.. `{kitVersion or "an unknown version"}.`
		)
		return
	end

	const expected = if PlaceConfig.isHub() then manifest.hub else manifest.tower
	const edited: { string } = {}
	const added: { string } = {}
	const seen: { [string]: boolean } = {}

	const trees = table.clone(CODE_TREES)
	table.insert(trees, FRAMEWORK_TREE)
	for _, tree in trees do
		for path, actual in scriptsUnder(tree) do
			seen[path] = true
			const want = expected[path]
			if want == nil then
				if tree ~= FRAMEWORK_TREE then
					table.insert(added, short(path))
				end
			elseif want ~= actual then
				table.insert(edited, short(path))
			end
		end
	end

	const missing: { string } = {}
	for path in expected do
		if not seen[path] then
			table.insert(missing, short(path))
		end
	end

	if #edited + #missing + #added == 0 then
		table.insert(lines, "Kit scripts: all as released.")
		return
	end
	table.insert(lines, `Kit scripts: {#edited} edited, {#missing} missing, {#added} added.`)
	if #edited > 0 then
		table.insert(lines, "  Edited:")
		capped(lines, edited, "    ")
	end
	if #missing > 0 then
		table.insert(lines, "  Missing:")
		capped(lines, missing, "    ")
	end
	if #added > 0 then
		table.insert(lines, "  Added:")
		capped(lines, added, "    ")
	end
end

const function problems(lines: { string }): ()
	const sections: { { name: string, list: { Validate.Problem } } } = {}
	if PlaceConfig.isHub() then
		table.insert(sections, { name = "Hub", list = HubChecks.all() })
	else
		table.insert(sections, { name = "Setup", list = Validate.place() })
		table.insert(sections, { name = "Menus", list = Validate.ui() })
		table.insert(sections, { name = "Rewards", list = Validate.items() })
		for _, tower in TowerModel.list() do
			table.insert(
				sections,
				{ name = tower.Name, list = Validate.tower(TowerModel.read(tower)) }
			)
		end
	end

	const found: { string } = {}
	local errors = 0
	for _, section in sections do
		for _, problem in section.list do
			if problem.severity == "error" then
				errors += 1
			end
			const level = if problem.severity == "error" then "error" else "to do"
			table.insert(found, `{level} · {section.name} · {problem.title}`)
		end
	end

	if #found == 0 then
		table.insert(lines, "Plugin checks: nothing found.")
		return
	end
	table.insert(lines, `Plugin checks: {errors} errors, {#found - errors} to do.`)
	capped(lines, found, "  ")
end

const function ago(at: number): string
	const minutes = math.floor((os.time() - at) / 60)
	if minutes < 1 then
		return "just now"
	elseif minutes == 1 then
		return "1 minute ago"
	elseif minutes < 120 then
		return `{minutes} minutes ago`
	end
	return `{math.floor(minutes / 60)} hours ago`
end

const function lastPlaytest(lines: { string }): ()
	const logs = {
		{ role = "Server", log = PlaytestLog.last("server") },
		{ role = "Client", log = PlaytestLog.last("client") },
	}
	local recorded = false
	for _, side in logs do
		const log = side.log
		if log == nil then
			continue
		end
		recorded = true
		if #log.entries == 0 then
			table.insert(
				lines,
				`{side.role} in the last playtest ({ago(log.at)}): no errors or warnings.`
			)
			continue
		end
		table.insert(
			lines,
			`{side.role} in the last playtest ({ago(log.at)}), in the order they happened:`
		)
		for _, level in { "error", "warning" } do
			for _, entry in log.entries do
				if entry.level ~= level then
					continue
				end
				const repeated = if entry.count > 1 then ` (x{entry.count})` else ""
				table.insert(lines, `  {entry.level} · {entry.text}{repeated}`)
				const stack = entry.stack
				if stack ~= nil then
					for _, frame in stack do
						table.insert(lines, `      {frame}`)
					end
				end
			end
		end
	end
	if not recorded then
		table.insert(
			lines,
			"Last playtest: none recorded. Press Play, do what goes wrong, stop, then print the report again."
		)
	end
end

function SupportReport.make(): string
	const kitVersion = ConfigModules.kitVersion()
	const project = ConfigModules.read("Project")
	const configVersion = if project ~= nil then project.configVersion else nil
	const area = PlaceConfig.currentArea()
	const package = ConfigModules.package()

	const lines: { string } = {
		"---- Ascent report: copy everything from here ----",
		`Ascent {kitVersion or "unknown"} ({ConfigModules.kitChannel() or "unknown"}), plugin `
			.. `{PluginVersion}, Config version {tostring(configVersion)} of `
			.. `{tostring(ConfigModules.kitConfigVersion())}`,
		`Place: {game.Name}, place {game.PlaceId}, experience {game.GameId}, `
			.. `{if PlaceConfig.isHub() then "the hub" else "a tower place"}`
			.. (if area ~= nil then `, Area {area.id}` else ", no Area"),
		`Settings: streaming {if Workspace.StreamingEnabled then "on" else "off"}, chat `
			.. `{TextChatService.ChatVersion.Name}, Config `
			.. (
				if package ~= nil
					then `is a package (v{tostring(package.version)})`
					else "isn't a package"
			),
	}
	kitScripts(lines, kitVersion)
	problems(lines)
	lastPlaytest(lines)
	table.insert(lines, "---- end of the Ascent report ----")
	return table.concat(lines, "\n")
end

return SupportReport
