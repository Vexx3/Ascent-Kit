const LogService = game:GetService("LogService")

const AccountData = require("@Shared/Accounts/AccountData")
const Scribe = require("@Packages/scribe")

const Data = AccountData.Server

const DataIntegrity = {}

local started = false

const seen: { [string]: boolean? } = {}

function DataIntegrity.start(): ()
	if started then
		return
	end
	started = true

	Data.OnAnomaly:Connect(function(anomaly)
		const player = anomaly.Player
		const key = `{if player ~= nil then player.UserId else 0}:{anomaly.Path}`
		if seen[key] then
			return
		end
		seen[key] = true

		LogService:Warn(
			'Scribe corrected a write to "{path}" for {player}: {reason}. '
				.. "Server code wrote a value that does not fit Shared > Accounts > Template.",
			{
				path = anomaly.Path,
				player = if player ~= nil then player.Name else "an unknown player",
				userId = if player ~= nil then player.UserId else nil,
				reason = tostring(anomaly.Reason),
			}
		)
	end)

	Scribe.OnStatusChanged:Connect(function(status)
		if status == Scribe.Status.Healthy then
			LogService:Warn("Scribe: the data service is healthy again.")
		else
			LogService:Warn(
				"Scribe: the data service is {status}. Saves are being retried; "
					.. "run `data-health` for the timings and the DataStore budget.",
				{ status = tostring(status) }
			)
		end
	end)
end

return DataIntegrity
