const LogService = game:GetService("LogService")

const AccountData = require("@Shared/Accounts/AccountData")
const BlinkServer = require("@ServerNetwork/BlinkServer")
const Cooldown = require("@Server/Cooldown")
const TowerRegistry = require("@Server/Towers/TowerRegistry")

const Data = AccountData.Server
const dismissals = Cooldown.burst(3, 5)
local started = false

const TowerWarnings = {}

const function dismiss(player: Player, acronym: string): ()
	if
		Data.GetState(player) ~= "Ready"
		or TowerRegistry.get(acronym) == nil
		or not dismissals.allow(player)
	then
		return
	end
	const ok, message = pcall(function()
		Data.Get(player).dismissedWarnings.Add(acronym)
	end)
	if not ok then
		LogService:Warn(
			"Could not save a dismissed warning for {player}: {reason}",
			{ player = player.Name, userId = player.UserId, reason = tostring(message) }
		)
	end
end

function TowerWarnings.start(): ()
	if started then
		return
	end
	started = true
	BlinkServer.DismissTowerWarning.On(dismiss)
end

return TowerWarnings
