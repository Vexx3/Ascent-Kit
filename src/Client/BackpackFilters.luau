const BackpackIdentity = require("@Client/BackpackIdentity")
const BlinkClient = require("@SharedNetwork/BlinkClient")
const Signal = require("@Packages/signal")
const Tags = require("@Shared/Tags")

type Kind = "Boost" | "Heal" | "Other"

const SAVE_DEBOUNCE_SECONDS = 1

const BackpackFilters = {}

local pendingSave = false
local loaded = false

BackpackFilters.changed = Signal.new() :: Signal.Signal<>

const disabled: { [string]: boolean? } = {}

const excepted: { [string]: boolean? } = {}

local hideDisabled = false

const groups: { Boost: boolean, Heal: boolean, Other: boolean } = {
	Boost = false,
	Heal = false,
	Other = false,
}

const function sortedKeys(set: { [string]: boolean? }): { string }
	const list: { string } = {}
	for key in set do
		table.insert(list, key)
	end
	table.sort(list)
	return list
end

--[=[
	Tells the server what is switched off, debounced. Nothing is sent before the
	player's own state arrives, or the first change would overwrite it.
]=]
const function scheduleSave(): ()
	if pendingSave or not loaded then
		return
	end
	pendingSave = true
	task.delay(SAVE_DEBOUNCE_SECONDS, function()
		pendingSave = false
		const offGroups: { string } = {}
		for kind, off in groups :: { [string]: boolean } do
			if off then
				table.insert(offGroups, kind)
			end
		end
		table.sort(offGroups)
		BlinkClient.UpdateBackpackFilters.Fire(
			offGroups,
			sortedKeys(disabled),
			sortedKeys(excepted)
		)
	end)
end

const function attributeOrValue(tool: Tool, name: string): string?
	const attribute = tool:GetAttribute(name)
	if type(attribute) == "string" and attribute ~= "" then
		return attribute
	end
	const child = tool:FindFirstChild(name)
	if child ~= nil and child:IsA("StringValue") and child.Value ~= "" then
		return child.Value
	end
	return nil
end

const function kindOf(tool: Tool): Kind
	if tool:HasTag(Tags.boost) or attributeOrValue(tool, "BoostName") ~= nil then
		return "Boost"
	end
	if tool:HasTag(Tags.heal) then
		return "Heal"
	end
	return "Other"
end

function BackpackFilters.isDisabled(tool: Tool): boolean
	const name = BackpackIdentity.keyFor(tool)
	if excepted[name] then
		return false
	end
	if disabled[name] then
		return true
	end
	return (groups :: { [string]: boolean })[kindOf(tool)] == true
end

function BackpackFilters.isHidingDisabled(): boolean
	return hideDisabled
end

function BackpackFilters.setHideDisabled(hide: boolean): ()
	if hideDisabled == hide then
		return
	end
	hideDisabled = hide
	BackpackFilters.changed:Fire()
	scheduleSave()
end

function BackpackFilters.isGroupDisabled(kind: Kind): boolean
	return (groups :: { [string]: boolean })[kind] == true
end

function BackpackFilters.isEverythingDisabled(): boolean
	return groups.Boost and groups.Heal and groups.Other
end

function BackpackFilters.setGroup(kind: Kind, off: boolean): ()
	(groups :: { [string]: boolean })[kind] = off
	BackpackFilters.changed:Fire()
	scheduleSave()
end

function BackpackFilters.setAll(off: boolean): ()
	groups.Boost = off
	groups.Heal = off
	groups.Other = off
	table.clear(disabled)
	table.clear(excepted)
	BackpackFilters.changed:Fire()
	scheduleSave()
end

function BackpackFilters.toggleItem(tool: Tool): ()
	const name = BackpackIdentity.keyFor(tool)
	if BackpackFilters.isDisabled(tool) then
		disabled[name] = nil
		if (groups :: { [string]: boolean })[kindOf(tool)] then
			excepted[name] = true
		end
	else
		excepted[name] = nil
		disabled[name] = true
	end
	BackpackFilters.changed:Fire()
	scheduleSave()
end

function BackpackFilters.load(
	saved: { groups: { string }, disabled: { string }, excepted: { string } }?
): ()
	if loaded then
		return
	end
	loaded = true
	if saved == nil then
		BackpackFilters.changed:Fire()
		return
	end

	const writable = groups :: { [string]: boolean }
	for _, kind in saved.groups do
		if writable[kind] ~= nil then
			writable[kind] = true
		end
	end
	for _, name in saved.disabled do
		disabled[name] = true
	end
	for _, name in saved.excepted do
		excepted[name] = true
	end
	BackpackFilters.changed:Fire()
end

return BackpackFilters
