const Support = require("./Support")

const configTypes = {}

const function schemaWith(fpsCaps: { Support.Loaded })
	const project = {
		emotes = { "dance2" },
		fpsCaps = fpsCaps,
		timings = { maximumQuickResetDelay = 3 },
	}
	return Support.load("src/Shared/Settings/Schema.luau", {
		["@Shared/ConfigTypes"] = configTypes,
		["@Config/Project"] = project,
	}, {})
end

const Schema = schemaWith({ 60, 75, 90, 144, 165, 240 })

assert(Schema.fpsCapOff == "Off", "the off value is named once and shared")
assert(Schema.fpsCaps[1] == "Off", "Off must be the first option, since Decrease stops there")
assert(#Schema.fpsCaps == 7, "every configured rate becomes an option, plus Off")
assert(
	table.concat(Schema.fpsCaps, ",") == "Off,60,75,90,144,165,240",
	"the options keep the order Config wrote them in"
)

const messy = schemaWith({ 60, "ninety", 0, -1, 0 / 0, 59.5, 120 })
assert(
	table.concat(messy.fpsCaps, ",") == "Off,60,120",
	"text, zero, negatives, NaN and fractional rates are all dropped"
)

const none = schemaWith({})
assert(#none.fpsCaps == 1 and none.fpsCaps[1] == "Off", "Off survives an empty list")

local hasFpsCap = false
for _, setting in Schema.choiceSettings do
	if setting.key == "fpsCap" then
		hasFpsCap = true
		assert(setting.options == Schema.fpsCaps, "and it is checked against the built list")
	end
end
assert(hasFpsCap, "the server must accept fpsCap as a choice setting")

local hasIncrease, hasDecrease = false, false
for _, action in Schema.keybindActions do
	hasIncrease = hasIncrease or action == "fpsIncrease"
	hasDecrease = hasDecrease or action == "fpsDecrease"
end
assert(hasIncrease and hasDecrease, "both keys must be keybinds the server will store")

const FpsCap = Support.load("src/Client/Settings/FpsCap.luau", {
	["@Shared/ConfigTypes"] = configTypes,
	["@Shared/Formatting"] = Support.formatting,
	["@Client/Settings/InputActions"] = {},
	["@Config/Messages"] = Support.messages,
	["@Shared/Settings/Schema"] = Schema,
	["@Client/Settings/Menu/SettingsController"] = {},
	["@Client/Towers/Hud/TowerHud"] = { flashNotice = function() end },
	["@Config/Visuals"] = { timing = {} },
	["@Packages/trove"] = {
		new = function()
			return { Add = function() end, Clean = function() end }
		end,
	},
}, {
	RunService = { PreRender = Support.signal() },
})

assert(FpsCap.step("Off", 1) == "60", "Increase from Off reaches the slowest cap")
assert(FpsCap.step("60", 1) == "75", "and steps one option at a time")
assert(FpsCap.step("75", -1) == "60", "Decrease steps back")
assert(FpsCap.step("60", -1) == "Off", "and reaches Off")

assert(FpsCap.step("240", 1) == "240", "Increase at the fastest option does nothing")
assert(FpsCap.step("Off", -1) == "Off", "Decrease at Off does nothing")

assert(FpsCap.step("165000", 1) == "60", "an option this place dropped steps up from Off")
assert(FpsCap.step("165000", -1) == "Off", "and down to Off")

const skip = { ["75"] = true, ["90"] = true }
assert(FpsCap.step("60", 1, skip) == "144", "Increase steps over every skipped rate")
assert(FpsCap.step("144", -1, skip) == "60", "and so does Decrease")
assert(FpsCap.step("Off", 1, skip) == "60", "an unskipped neighbour is still the next step")
const top = { ["165"] = true, ["240"] = true }
assert(FpsCap.step("144", 1, top) == "144", "with every faster rate skipped, Increase does nothing")
assert(FpsCap.step("60", -1, { Off = true }) == "60", "Decrease stops when Off is skipped")
assert(FpsCap.step("Off", 1, { Off = true }) == "60", "a manually selected Off still steps up")

assert(
	table.concat(Schema.fpsCapSkips({ "240", "Off", "60", "60", "999", 144 }), ",") == "Off,60,240",
	"Off is saved in option order, and unknown rates, numbers and repeats are dropped"
)

print("PASS FPS cap: options built from Config, two keys that stop at both ends, and skipped rates")

return nil
