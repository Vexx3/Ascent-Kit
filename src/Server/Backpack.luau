const LogService = game:GetService("LogService")

const AccountData = require("@Shared/Accounts/AccountData")
const BlinkServer = require("@ServerNetwork/BlinkServer")
const ClientInput = require("@Shared/ClientInput")
const Cooldown = require("@Server/Cooldown")

const Data = AccountData.Server
const slotSaves = Cooldown.burst(10, 10)
const filterSaves = Cooldown.burst(10, 10)

const MAX_SLOT = 200
const MAX_ITEMS = 200
const MAX_NAME_LENGTH = 100

const GROUPS: { [string]: boolean } = { Boost = true, Heal = true, Other = true }

const Backpack = {}
local started = false

const function updateFilters(
	player: Player,
	offGroups: { string },
	disabled: { string },
	excepted: { string }
): ()
	if Data.GetState(player) ~= "Ready" or not filterSaves.allow(player) then
		return
	end

	const cleanGroups: { string } = {}
	for _, kind in offGroups do
		if GROUPS[kind] then
			table.insert(cleanGroups, kind)
		end
	end

	const success, message = Data.Transaction(player, function()
		const filters = Data.Get(player).backpackFilters
		filters.groups.Set(cleanGroups :: AccountData.NameSet)
		filters.disabled.Set(
			ClientInput.names(disabled, MAX_ITEMS, MAX_NAME_LENGTH) :: AccountData.NameSet
		)
		filters.excepted.Set(
			ClientInput.names(excepted, MAX_ITEMS, MAX_NAME_LENGTH) :: AccountData.NameSet
		)
	end)
	if not success then
		LogService:Warn(
			"Could not save the backpack filters for {player}: {reason}",
			{ player = player.Name, userId = player.UserId, reason = tostring(message) }
		)
	end
end

const function updateSlots(player: Player, slots: { [string]: number }): ()
	if Data.GetState(player) ~= "Ready" or not slotSaves.allow(player) then
		return
	end

	const clean: { [string]: number } = {}
	local count = 0
	for rawName, rawSlot in slots do
		if count >= MAX_ITEMS then
			break
		end
		const toolName = ClientInput.name(rawName, MAX_NAME_LENGTH)
		const slotIndex = ClientInput.wholeInRange(rawSlot, 1, MAX_SLOT)
		if toolName == nil or slotIndex == nil then
			continue
		end
		clean[toolName] = slotIndex
		count += 1
	end

	const success, message = pcall(function()
		Data.Get(player).backpackSlots.Set(clean)
	end)
	if not success then
		LogService:Warn(
			"Could not save the backpack layout for {player}: {reason}",
			{ player = player.Name, userId = player.UserId, reason = tostring(message) }
		)
	end
end

function Backpack.start(): ()
	if started then
		return
	end
	started = true
	BlinkServer.UpdateBackpackSlots.On(updateSlots)
	BlinkServer.UpdateBackpackFilters.On(updateFilters)
end

return Backpack
