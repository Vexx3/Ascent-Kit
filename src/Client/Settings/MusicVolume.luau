const SettingSlider = require("@Client/UI/Components/SettingSlider")
const SettingsConfig = require("@Config/Settings")

const DEFAULT_STEPS = { 0, 25, 50, 75, 100, 125, 150, 170, 200 }

const function readSteps(): { number }
	const steps = SettingsConfig.musicVolumeSteps
	if steps == nil then
		return DEFAULT_STEPS
	end
	local valid = #steps >= 2
	for index, step in steps do
		if
			type(step) ~= "number"
			or not math.isfinite(step)
			or step < 0
			or step > 200
			or (index > 1 and step <= steps[index - 1])
		then
			valid = false
		end
	end
	if not valid then
		warn(
			"Config > Settings.musicVolumeSteps needs at least two rising percents from 0 to 200. "
				.. "The slider uses its default steps."
		)
		return DEFAULT_STEPS
	end
	return steps
end

const STEPS = readSteps()

const MusicVolume = {}

function MusicVolume.nearestStep(volume: number): number
	const percent = math.round(volume * 100)
	local best = 1
	local bestDiff = math.huge
	for index, step in STEPS do
		const diff = math.abs(step - percent)
		if diff < bestDiff then
			bestDiff = diff
			best = index
		end
	end
	return best
end

function MusicVolume.volumeAt(step: number): number
	return STEPS[step] / 100
end

function MusicVolume.label(step: number): string
	return `{STEPS[step]}%`
end

function MusicVolume.slider(): SettingSlider.SliderConfig
	return {
		min = 1,
		max = #STEPS,
		increment = 1,
		defaultValue = MusicVolume.nearestStep(SettingsConfig.musicVolume),
	}
end

return MusicVolume
