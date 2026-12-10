const Formatting = require("@Shared/Formatting")
const Instances = require("@Shared/Instances")
const LoadingDots = require("@Client/UI/LoadingDots")
const MessagesConfig = require("@Config/Messages")
const RingSelectConfig = require("@Config/RingSelect")
const RingTransition = require("@Client/RingSelect/RingTransition")
const Signal = require("@Packages/signal")
const TeleportScreen = require("@Client/Teleport/TeleportScreen")

type Refs = {
	frame: GuiObject,
	loading: TextLabel?,
	tip: TextLabel?,
}

const LOADING_Z_INDEX = 999
const SHOW_DELAY = 0.3

const RingLoading = {}

local refs: Refs? = nil
local busy = false
local waitingForData = false
local teleporting = false
local shownAt = 0
local generation = 0
const random = Random.new()
const finished = Signal.new()
local stopDots: (() -> ())? = nil

function RingLoading.nextTip(count: number, current: number?, picker: Random): number?
	if count <= 0 then
		return nil
	end
	if count == 1 or current == nil then
		return picker:NextInteger(1, count)
	end
	const pick = picker:NextInteger(1, count - 1)
	return if pick >= current then pick + 1 else pick
end

const function stopAnimating(): ()
	if stopDots ~= nil then
		stopDots()
		stopDots = nil
	end
end

const function rotateTipsAsync(label: TextLabel, running: number): ()
	const tips = MessagesConfig.ringSelect.tips
	const interval = RingSelectConfig.loadingScreen.tipInterval
	local current: number? = nil

	while generation == running do
		current = RingLoading.nextTip(#tips, current, random)
		if current == nil then
			label.Visible = false
			return
		end
		label.Visible = true
		label.Text = Formatting.fill(MessagesConfig.ringSelect.tip, { Tip = tips[current] })

		if interval <= 0 or #tips == 1 then
			return
		end
		task.wait(interval)
	end
end

const function cover(loaded: Refs, base: string): ()
	const frame = loaded.frame
	frame.ZIndex = math.max(frame.ZIndex, LOADING_Z_INDEX)
	frame.Active = true
	frame.Visible = true

	busy = true
	shownAt = os.clock()
	generation += 1
	const running = generation

	stopAnimating()
	if loaded.loading ~= nil then
		stopDots = LoadingDots.animate(loaded.loading, base)
	end
	if loaded.tip ~= nil then
		task.spawn(rotateTipsAsync, loaded.tip, running)
	end
end

function RingLoading.show(screen: ScreenGui): ()
	const frame = screen:FindFirstChild("LoadingScreen")
	if frame == nil or not frame:IsA("GuiObject") then
		return
	end

	const loaded: Refs = {
		frame = frame,
		loading = Instances.findLabel(frame, "LoadingLabel"),
		tip = Instances.findLabel(frame, "TipLabel"),
	}
	refs = loaded
	frame.Visible = false
	busy = true
	waitingForData = true
	generation += 1
	const running = generation
	task.delay(SHOW_DELAY, function()
		if generation == running and waitingForData then
			cover(loaded, MessagesConfig.loading.playerData)
		end
	end)
end

function RingLoading.showTeleport(destination: string?): ()
	const loaded = refs
	if loaded == nil then
		return
	end
	teleporting = true
	const base = TeleportScreen.line(destination)
	cover(loaded, base)
	stopAnimating()
	generation += 1
	if loaded.loading ~= nil then
		loaded.loading.Text = LoadingDots.full(base)
	end

	TeleportScreen.carry(loaded.frame)
end

function RingLoading.isBusy(): boolean
	return busy
end

function RingLoading.waitAsync(): ()
	if busy then
		finished:Wait()
	end
end

const function setIdle(): ()
	busy = false
	finished:Fire()
end

const function finishAsync(): ()
	const loaded = refs
	if loaded == nil or not loaded.frame.Visible then
		setIdle()
		return
	end

	const running = generation
	const remaining = RingSelectConfig.loadingScreen.minimumTime - (os.clock() - shownAt)
	if remaining > 0 then
		task.wait(remaining)
	end
	if generation ~= running then
		return
	end

	RingTransition.coverAsync()
	if generation == running then
		stopAnimating()
		loaded.frame.Visible = false
	end
	RingTransition.revealAsync()
	if generation == running then
		generation += 1
		setIdle()
	end
end

function RingLoading.finishAsync(): ()
	waitingForData = false
	if not teleporting then
		finishAsync()
	end
end

function RingLoading.teleportFailedAsync(): ()
	if not teleporting then
		return
	end
	teleporting = false
	TeleportScreen.drop()
	if waitingForData and refs ~= nil then
		cover(refs, MessagesConfig.loading.playerData)
	else
		finishAsync()
	end
end

function RingLoading.destroy(): ()
	waitingForData = false
	teleporting = false
	generation += 1
	stopAnimating()
	const loaded = refs
	if loaded ~= nil then
		loaded.frame.Visible = false
	end
	TeleportScreen.drop()
	refs = nil
	setIdle()
end

return RingLoading
