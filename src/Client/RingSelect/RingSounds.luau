const SoundService = game:GetService("SoundService")

const SettingsConfig = require("@Config/Settings")
const Trove = require("@Packages/trove")

const FOLDER_NAME = "RingSelect"

const trove = Trove.new()
const buttons: { [Instance]: Trove.Trove? } = {}
local button: Sound? = nil
local hover: Sound? = nil
local switch: Sound? = nil
local music: Sound? = nil
local musicVolume = 1
local started = false

const RingSounds = {}

const function find(folder: Instance?, name: string): Sound?
	const sound = if folder ~= nil then folder:FindFirstChild(name) else nil
	return if sound ~= nil and sound:IsA("Sound") then sound else nil
end

const function play(sound: Sound?): ()
	if sound ~= nil then
		sound:Play()
	end
end

const function bind(instance: Instance): ()
	if not instance:IsA("GuiButton") or buttons[instance] ~= nil then
		return
	end
	const connections = Trove.new()
	buttons[instance] = connections
	connections:Add(instance.Activated:Connect(RingSounds.playButton))
	connections:Add(instance.MouseEnter:Connect(function()
		play(hover)
	end))
end

const function unbind(instance: Instance): ()
	const connections = buttons[instance]
	if connections ~= nil then
		buttons[instance] = nil
		connections:Destroy()
	end
end

function RingSounds.playButton(): ()
	play(button)
end

function RingSounds.playSwitch(): ()
	play(switch)
end

function RingSounds.setMusicVolume(volume: number): ()
	const current = music
	if current ~= nil and math.isfinite(volume) then
		current.Volume = musicVolume * math.max(volume, 0)
	end
end

function RingSounds.start(screen: ScreenGui): ()
	if started then
		return
	end
	started = true

	const folder = SoundService:FindFirstChild(FOLDER_NAME)
	button = find(folder, "Button")
	hover = find(folder, "Hover")
	switch = find(folder, "Switch")
	music = find(folder, "Music")
	if music ~= nil then
		musicVolume = music.Volume
		RingSounds.setMusicVolume(SettingsConfig.musicVolume)
	end

	for _, descendant in screen:GetDescendants() do
		bind(descendant)
	end
	trove:Add(screen.DescendantAdded:Connect(bind))
	trove:Add(screen.DescendantRemoving:Connect(unbind))
end

function RingSounds.destroy(): ()
	trove:Clean()
	for instance in buttons do
		unbind(instance)
	end
	if music ~= nil then
		music.Volume = musicVolume
	end
	button = nil
	hover = nil
	switch = nil
	music = nil
	started = false
end

return RingSounds
