const LogService = game:GetService("LogService")

const BackpackIdentity = require("@Client/BackpackIdentity")
const BlinkClient = require("@SharedNetwork/BlinkClient")
const Signal = require("@Packages/signal")

const SAVE_DEBOUNCE_SECONDS = 1

const BackpackLayout = {}

BackpackLayout.loaded = Signal.new() :: Signal.Signal<>

local restoring = false

const slots: { [string]: number } = {}
local pending = false
local loaded = false

function BackpackLayout.slotFor(tool: Tool): number?
	return slots[BackpackIdentity.keyFor(tool)]
end

const function scheduleSave(): ()
	if pending or not loaded then
		return
	end
	pending = true

	task.delay(SAVE_DEBOUNCE_SECONDS, function()
		pending = false
		BlinkClient.UpdateBackpackSlots.Fire(table.clone(slots))
	end)
end

function BackpackLayout.remember(tool: Tool, slotIndex: number): ()
	const toolName = BackpackIdentity.keyFor(tool)
	if restoring or slots[toolName] == slotIndex then
		return
	end
	slots[toolName] = slotIndex
	scheduleSave()
end

function BackpackLayout.restore(apply: () -> ()): ()
	restoring = true
	const ok = pcall(apply)
	restoring = false
	if not ok then
		LogService:Warn("Could not restore the backpack layout; items stay where they were.")
	end
end

function BackpackLayout.load(saved: { [string]: number }?): ()
	if loaded then
		return
	end
	loaded = true
	if saved ~= nil then
		for toolName, slotIndex in saved do
			if type(toolName) == "string" and type(slotIndex) == "number" then
				slots[toolName] = slotIndex
			end
		end
	end
	BackpackLayout.loaded:Fire()
end

return BackpackLayout
