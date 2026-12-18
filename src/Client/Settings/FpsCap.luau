--[=[
	The FPS Cap setting and its two keys. Roblox gives experience code no frame
	cap, so this spins the main thread in `PreRender`, since a yield draws the
	frame anyway. Off disconnects, so a player who never caps pays nothing.
]=]

const RunService = game:GetService("RunService")

const ConfigTypes = require("@Shared/ConfigTypes")
const Formatting = require("@Shared/Formatting")
const InputActions = require("@Client/Settings/InputActions")
const MessagesConfig = require("@Config/Messages")
const Schema = require("@Shared/Settings/Schema")
const SettingsController = require("@Client/Settings/Menu/SettingsController")
const TowerHud = require("@Client/Towers/Hud/TowerHud")
const Trove = require("@Packages/trove")
const VisualsConfig = require("@Config/Visuals")

type Settings = ConfigTypes.Settings

local budget = 0
local nextFrame = 0
local current = Schema.fpsCapOff
const skipped: { [string]: boolean? } = {}
local connection: RBXScriptConnection? = nil
const trove = Trove.new()
const FpsCap = {}
local started = false

const function hold(): ()
	local now = os.clock()
	while now < nextFrame do
		now = os.clock()
	end
	nextFrame = now + budget
end

const function rateFor(value: string): number?
	const rate = tonumber(value)
	if rate == nil or rate <= 0 then
		return nil
	end
	return rate
end

function FpsCap.apply(value: string): ()
	if current == value then
		return
	end
	current = value

	const rate = rateFor(value)
	if rate == nil then
		budget = 0
		if connection ~= nil then
			connection:Disconnect()
			connection = nil
		end
		return
	end

	budget = 1 / rate
	nextFrame = os.clock()
	if connection == nil then
		connection = RunService.PreRender:Connect(hold)
	end
end

function FpsCap.step(value: string, steps: number, skip: { [string]: boolean? }?): string
	const options = Schema.fpsCaps
	local index = table.find(options, value) or 1
	const direction = math.sign(steps)
	local remaining = math.abs(steps)
	local landed = index
	while remaining > 0 do
		index += direction
		const option = options[index]
		if option == nil then
			break
		end
		if skip == nil or not skip[option] then
			landed = index
			remaining -= 1
		end
	end
	return options[landed]
end

const function announce(value: string): ()
	const menu = MessagesConfig.settingsMenu
	const rate = rateFor(value)
	const template = if rate ~= nil then menu.fpsCapNotice else menu.fpsCapNoticeOff
	if template ~= nil then
		TowerHud.flashNotice(
			Formatting.fill(template, { Cap = tostring(rate) }),
			VisualsConfig.timing.fpsCapNotice or 2
		)
	end
end

const function move(steps: number): ()
	const wanted = FpsCap.step(current, steps, skipped)
	if wanted == current then
		return
	end

	FpsCap.apply(wanted)
	SettingsController.set("fpsCap", wanted)
	announce(wanted)
end

function FpsCap.setSkipped(rates: { string }?): ()
	table.clear(skipped)
	for _, rate in rates or {} do
		skipped[rate] = true
	end
end

function FpsCap.applySettings(settings: Settings): ()
	InputActions.setKey("FpsIncrease", settings.keybinds.fpsIncrease)
	InputActions.setKey("FpsDecrease", settings.keybinds.fpsDecrease)
	FpsCap.setSkipped(settings.fpsCapSkipped)
	FpsCap.apply(settings.fpsCap)
end

function FpsCap.start(): ()
	if started then
		return
	end
	started = true

	trove:Add(InputActions.get("FpsIncrease").Pressed:Connect(function()
		move(1)
	end))
	trove:Add(InputActions.get("FpsDecrease").Pressed:Connect(function()
		move(-1)
	end))
end

function FpsCap.destroy(): ()
	if not started then
		return
	end
	started = false
	trove:Clean()
	if connection ~= nil then
		connection:Disconnect()
		connection = nil
	end
	budget = 0
	current = Schema.fpsCapOff
end

return FpsCap
