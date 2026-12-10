--[=[
	Roblox's reset button, taken over so the server does the killing: a
	humanoid the client kills cannot be revived. Binding a BindableEvent
	replaces the default kill.
]=]

const LogService = game:GetService("LogService")
const StarterGui = game:GetService("StarterGui")

const BlinkClient = require("@SharedNetwork/BlinkClient")

const BIND_RETRY = 1
const BIND_TIMEOUT = 60

const request = Instance.new("BindableEvent")
const ResetButton = {}
local started = false

const function bindAsync(): ()
	const deadline = os.clock() + BIND_TIMEOUT
	while true do
		const bound = pcall(function()
			StarterGui:SetCore("ResetButtonCallback", request)
		end)
		if bound then
			return
		end
		if os.clock() >= deadline then
			LogService:Warn(
				"Roblox's reset button could not be bound, so a reset restarts nothing."
			)
			return
		end
		task.wait(BIND_RETRY)
	end
end

function ResetButton.start(): ()
	if started then
		return
	end
	started = true

	request.Name = "ResetRequest"
	request.Event:Connect(function()
		BlinkClient.RequestReset.Fire()
	end)
	task.spawn(bindAsync)
end

return ResetButton
