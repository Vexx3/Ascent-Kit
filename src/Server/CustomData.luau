--[=[
	Saved values of your own: a number, string or boolean under a name you
	choose, kept with each player's save. Names are saved, so keep them.

		local ServerScriptService = game:GetService("ServerScriptService")
		local CustomData = require(ServerScriptService.Server.CustomData)

		CustomData.increment(player, "Coins", 5)
]=]

const AccountData = require("@Shared/Accounts/AccountData")
const ClientInput = require("@Shared/ClientInput")

export type Value = number | string | boolean

-- The template's caps: a longer write is refused rather than saved.
const MAX_NAME_LENGTH = 64
const MAX_STRING_LENGTH = 1000

const Data = AccountData.Server

const CustomData = {}

const function ready(player: Player): boolean
	return Data.GetState(player) == "Ready"
end

-- Reached through `Child` below, never an index: a name spelled like one of
-- Scribe's methods, such as `Count` or `Default`, would reach the method.
const function validName(name: string): boolean
	return type(name) == "string" and #name > 0 and #name <= MAX_NAME_LENGTH
end

--- The value under `name`, or nil when there is none or data is loading.
function CustomData.get(player: Player, name: string): Value?
	if not ready(player) or not validName(name) then
		return nil
	end
	const custom = Data.Get(player).custom
	const number = custom.numbers.Child(name).Get()
	if number ~= nil then
		return number
	end
	const text = custom.strings.Child(name).Get()
	if text ~= nil then
		return text
	end
	return custom.flags.Child(name).Get()
end

--- Saves `value` under `name`, whatever kind was there; nil removes it.
function CustomData.set(player: Player, name: string, value: Value?): boolean
	if not ready(player) or not validName(name) then
		return false
	end
	if type(value) == "number" and not ClientInput.isFinite(value) then
		return false
	end
	if type(value) == "string" and #value > MAX_STRING_LENGTH then
		return false
	end

	-- One transaction, so a name never ends up holding two kinds at once.
	const success = Data.Transaction(player, function()
		const custom = Data.Get(player).custom
		if type(value) == "number" then
			custom.numbers.Child(name).Set(value)
		else
			custom.numbers.Remove(name)
		end
		if type(value) == "string" then
			custom.strings.Child(name).Set(value)
		else
			custom.strings.Remove(name)
		end
		if type(value) == "boolean" then
			custom.flags.Child(name).Set(value)
		else
			custom.flags.Remove(name)
		end
	end)
	return success
end

--- Adds `by` to the number under `name`, from 0. Nil when it was not saved.
function CustomData.increment(player: Player, name: string, by: number): number?
	if not ready(player) or not validName(name) or not ClientInput.isFinite(by) then
		return nil
	end
	local total: number? = nil
	const success = Data.Transaction(player, function()
		const custom = Data.Get(player).custom
		if custom.strings.Child(name).Get() ~= nil or custom.flags.Child(name).Get() ~= nil then
			return
		end
		const updated = (custom.numbers.Child(name).Get() or 0) + by
		if not ClientInput.isFinite(updated) then
			return
		end
		custom.numbers.Child(name).Set(updated)
		total = updated
	end)
	return if success then total else nil
end

return CustomData
