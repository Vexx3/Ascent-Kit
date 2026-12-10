const LogService = game:GetService("LogService")
const ServerScriptService = game:GetService("ServerScriptService")

const AdminConfig = require("@Config/Admin")
const Authorization = require("@Shared/Commands/Authorization")
const Moderation = require("@Server/Commands/Moderation")

type CommandDefinition = {
	Name: string,
}

type CommandContext = Authorization.CommandContext

type Registry = {
	RegisterCommandsIn: (self: Registry, container: Instance) -> (),
	RegisterDefaultCommands: (self: Registry, filter: (CommandDefinition) -> boolean) -> (),
	RegisterHook: (self: Registry, name: string, callback: (CommandContext) -> string?) -> (),
	RegisterTypesIn: (self: Registry, container: Instance) -> (),
}

const EXCLUDED_DEFAULT_COMMANDS: { [string]: boolean } = {
	fetch = true,
	kick = true,
	announce = true,
	version = true,
	uptime = true,
	bind = true,
	unbind = true,
	run = true,
	["run-lines"] = true,
	runif = true,
	echo = true,
	edit = true,
	hover = true,
	["json-array-decode"] = true,
	["json-array-encode"] = true,
	len = true,
	math = true,
	pick = true,
	rand = true,
	replace = true,
	resolve = true,
	convertTimestamp = true,
}

const CUSTOM_COMMANDS = "CustomCommands"

const Commands = {}
local started = false

function Commands.start(): ()
	if started then
		return
	end
	started = true
	if not AdminConfig.enabled then
		return
	end
	Moderation.start()

	const Cmdr = require("@ServerPackages/Cmdr")
	const registry = (
		assert(Cmdr.Registry, "[Cmdr] Registry failed to initialize.") :: unknown
	) :: Registry

	registry:RegisterHook("BeforeRun", function(context: CommandContext): string?
		return Authorization.refusalAsync(context.Executor, context.Name, context.Group)
	end)

	registry:RegisterHook("AfterRun", function(context: CommandContext): string?
		LogService:Info('[Cmdr] {player} ran "{command}": {response}', {
			player = context.Executor.Name,
			userId = context.Executor.UserId,
			command = context.RawText,
			response = context.Response or "",
		})
		return nil
	end)

	registry:RegisterTypesIn(script.ArgumentTypes)
	registry:RegisterCommandsIn(script.Catalog)

	if const custom = ServerScriptService:FindFirstChild(CUSTOM_COMMANDS) then
		if const customTypes = custom:FindFirstChild("Types") then
			registry:RegisterTypesIn(customTypes)
		end
		registry:RegisterCommandsIn(custom)
	end
	registry:RegisterDefaultCommands(function(command)
		return EXCLUDED_DEFAULT_COMMANDS[command.Name] ~= true
	end)
end

return Commands
