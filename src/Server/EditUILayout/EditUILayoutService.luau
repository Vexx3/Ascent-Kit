--[=[
	Saves where a player put their on-screen controls. Scribe does not bound a
	whole-table write, so these caps and clamps are all that guard saved data.
]=]

const LogService = game:GetService("LogService")

const AccountData = require("@Shared/Accounts/AccountData")
const BlinkServer = require("@ServerNetwork/BlinkServer")
const ClientInput = require("@Shared/ClientInput")
const Cooldown = require("@Server/Cooldown")

type Entry = BlinkServer.UILayoutEntry

const Data = AccountData.Server
const saves = Cooldown.burst(10, 10)

const MAX_ENTRIES = 32
const MAX_NAME_LENGTH = 64

const MIN_SCALE = 0.5
const MAX_SCALE = 2

const EditUILayoutService = {}
local started = false

const function updateLayout(player: Player, layout: { [string]: Entry }): ()
	if Data.GetState(player) ~= "Ready" or not saves.allow(player) then
		return
	end

	const x: { [string]: number } = {}
	const y: { [string]: number } = {}
	const scale: { [string]: number } = {}
	local count = 0

	for rawName, entry in layout do
		if count >= MAX_ENTRIES then
			break
		end
		const name = ClientInput.name(rawName, MAX_NAME_LENGTH)
		const entryX = ClientInput.clamped(entry.x, 0, 1)
		const entryY = ClientInput.clamped(entry.y, 0, 1)
		const entryScale = ClientInput.clamped(entry.scale, MIN_SCALE, MAX_SCALE)
		if name == nil or entryX == nil or entryY == nil or entryScale == nil then
			continue
		end

		x[name] = entryX
		y[name] = entryY
		scale[name] = entryScale
		count += 1
	end

	const success, message = Data.Transaction(player, function()
		const saved = Data.Get(player).uiLayout
		saved.x.Set(x)
		saved.y.Set(y)
		saved.scale.Set(scale)
	end)
	if not success then
		LogService:Warn(
			"Could not save the UI layout for {player}: {reason}",
			{ player = player.Name, userId = player.UserId, reason = tostring(message) }
		)
	end
end

function EditUILayoutService.start(): ()
	if started then
		return
	end
	started = true
	BlinkServer.UpdateUILayout.On(updateLayout)
end

return EditUILayoutService
