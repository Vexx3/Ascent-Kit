--[=[
	The console's client half: its keys, its button, and a `BeforeRun` hook. The
	server's hook is the security boundary, but outside Studio Cmdr blocks every
	client-run command when this side has none.
]=]

const LogService = game:GetService("LogService")
const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const AdminConfig = require("@Config/Admin")
const Authorization = require("@Shared/Commands/Authorization")
const ConsoleButton = require("@Client/Settings/ConsoleButton")

type CommandContext = Authorization.CommandContext

type Registry = {
	RegisterHook: (self: Registry, name: string, callback: (CommandContext) -> string?) -> (),
}

type CmdrClient = {
	Registry: Registry?,
	SetActivationKeys: (self: CmdrClient, keys: { Enum.KeyCode }) -> (),
	SetPlaceName: (self: CmdrClient, name: string) -> (),
	Toggle: (self: CmdrClient) -> (),
}

const CMDR_WAIT_SECONDS = 60

local started = false

const CommandsController = {}

function CommandsController.start(): ()
	if started then
		return
	end
	started = true
	if not AdminConfig.enabled then
		return
	end

	task.defer(function()
		if not Authorization.isAuthorizedAsync(Players.LocalPlayer) then
			return
		end
		const cmdrClientModule = ReplicatedStorage:WaitForChild("CmdrClient", CMDR_WAIT_SECONDS)
		if cmdrClientModule == nil or not cmdrClientModule:IsA("ModuleScript") then
			LogService:Warn(
				"[Cmdr] CmdrClient never arrived from the server, so the console is off."
			)
			return
		end
		-- dynamic require: Cmdr puts this module into ReplicatedStorage at run
		-- time from the server, so there is no path an alias could name.
		const CmdrClient = (require(cmdrClientModule) :: unknown) :: CmdrClient

		const registry = CmdrClient.Registry
		if registry ~= nil then
			registry:RegisterHook("BeforeRun", function(context: CommandContext): string?
				return Authorization.refusalAsync(context.Executor, context.Name, context.Group)
			end)
		else
			warn("[Cmdr] The client registry is missing, so client commands will not run.")
		end

		CmdrClient:SetActivationKeys(AdminConfig.activationKeys)
		CmdrClient:SetPlaceName(game.Name)
		ConsoleButton.start(function()
			CmdrClient:Toggle()
		end)
	end)
end

return CommandsController
