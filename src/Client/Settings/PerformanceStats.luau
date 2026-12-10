const Players = game:GetService("Players")
const RunService = game:GetService("RunService")

const Formatting = require("@Shared/Formatting")
const MessagesConfig = require("@Config/Messages")
const Signal = require("@Packages/signal")
const TopbarPlus = require("@Packages/topbarplus")

type Shown = { fps: boolean, ping: boolean, labels: boolean }

const SAMPLE_INTERVAL = 1
const FONT = "rbxasset://fonts/families/RobotoMono.json"
const TEXT_SIZE = 15
const PING_LABEL = "Ping: {Ping}MS"

const localPlayer = Players.LocalPlayer
const sampled = Signal.new() :: Signal.Signal<number>
local pill: typeof(TopbarPlus.new())? = nil
local connection: RBXScriptConnection? = nil
local renderConnection: RBXScriptConnection? = nil
const shown: Shown = { fps = false, ping = false, labels = true }
local observerCount = 0
local latestFps: number? = nil

const PerformanceStats = {}

const function isShowing(): boolean
	return shown.fps or shown.ping
end

const function text(): string
	const menu = MessagesConfig.settingsMenu
	const lines: { string } = {}
	if shown.fps then
		const fps = if latestFps ~= nil then tostring(latestFps) else nil
		table.insert(
			lines,
			if not shown.labels
				then fps or "--"
				elseif fps ~= nil then Formatting.fill(menu.fps, { Fps = fps })
				else menu.fpsUnknown
		)
	end
	if shown.ping then
		const ping = tostring(math.round(localPlayer:GetNetworkPing() * 1000))
		table.insert(
			lines,
			if shown.labels then Formatting.fill(menu.ping or PING_LABEL, { Ping = ping }) else ping
		)
	end
	return table.concat(lines, "\n")
end

const function redraw(): ()
	if pill ~= nil and isShowing() then
		pill:setLabel(text())
	end
end

const function updateSampling(): ()
	if not isShowing() and observerCount == 0 then
		if connection ~= nil then
			connection:Disconnect()
			connection = nil
		end
		if renderConnection ~= nil then
			renderConnection:Disconnect()
			renderConnection = nil
		end
		latestFps = nil
		return
	end
	if connection ~= nil then
		return
	end

	local frames = 0
	local sampledAt = os.clock()
	renderConnection = RunService.PreRender:Connect(function()
		frames += 1
	end)
	connection = RunService.Heartbeat:Connect(function()
		const now = os.clock()
		const elapsed = now - sampledAt
		if elapsed < SAMPLE_INTERVAL then
			return
		end

		const fps = math.round(frames / elapsed)
		frames = 0
		sampledAt = now
		latestFps = fps
		task.defer(function()
			redraw()
			sampled:Fire(fps)
		end)
	end)
end

const function getPill(): typeof(TopbarPlus.new())
	const existing = pill
	if existing ~= nil then
		return existing
	end
	const created = TopbarPlus.new():lock()
	created:setTextFont(FONT, Enum.FontWeight.Regular)
	created:setTextSize(TEXT_SIZE)
	pill = created
	return created
end

const function refresh(): ()
	if isShowing() then
		getPill():setLabel(text()):setEnabled(true)
	elseif pill ~= nil then
		pill:setEnabled(false)
	end
	updateSampling()
end

function PerformanceStats.observeFps(callback: (number) -> ()): () -> ()
	const observer = sampled:Connect(callback)
	observerCount += 1
	updateSampling()
	local connected = true
	return function()
		if not connected then
			return
		end
		connected = false
		observer:Disconnect()
		observerCount -= 1
		updateSampling()
	end
end

function PerformanceStats.setFps(value: boolean): ()
	shown.fps = value
	refresh()
end

function PerformanceStats.setPing(value: boolean): ()
	shown.ping = value
	refresh()
end

function PerformanceStats.setLabels(value: boolean): ()
	shown.labels = value
	refresh()
end

function PerformanceStats.destroy(): ()
	shown.fps = false
	shown.ping = false
	refresh()
end

return PerformanceStats
