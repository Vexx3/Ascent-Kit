--[=[
	Roblox's own interface, put away for the ring select screen. The topbar
	needs `SetCore("TopbarEnabled", false)`, which throws until its CoreScript
	loads, so it is retried while `SetCoreGuiEnabled` hides the rest at once.
]=]

const LogService = game:GetService("LogService")
const StarterGui = game:GetService("StarterGui")

const TOPBAR_RETRY = 1
const TOPBAR_TIMEOUT = 60

const RingCoreGui = {}

local started = false

const function setTopbarAsync(enabled: boolean): ()
	const deadline = os.clock() + TOPBAR_TIMEOUT
	while true do
		const set = pcall(function()
			StarterGui:SetCore("TopbarEnabled", enabled)
		end)
		if set then
			return
		end
		if os.clock() >= deadline then
			LogService:Warn(
				"Ring Select: the topbar could not be hidden, so Roblox's own buttons stay up."
			)
			return
		end
		task.wait(TOPBAR_RETRY)
	end
end

function RingCoreGui.start(): ()
	if started then
		return
	end
	started = true

	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
	task.spawn(setTopbarAsync, false)
end

function RingCoreGui.destroy(): ()
	if not started then
		return
	end
	started = false

	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, true)
	task.spawn(setTopbarAsync, true)
end

return RingCoreGui
