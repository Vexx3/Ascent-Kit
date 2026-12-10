const Support = require("./Support")

const CustomSettingsConfig = {
	hideHealthBar = { kind = "toggle", default = false },
	zoomSpeed = { kind = "number", default = 1, min = 0.5, max = 4, increment = 0.5 },
	shadowQuality = { kind = "choice", default = "High", options = { "Low", "Medium", "High" } },
	dashKey = { kind = "key", default = "Q" },
}

const CustomSettings = Support.load("src/Shared/Settings/CustomSettings.luau", {
	["@Shared/ConfigTypes"] = {},
	["@Config/CustomSettings"] = CustomSettingsConfig,
	["@Shared/ClientInput"] = Support.clientInput,
}, {})

const keys = CustomSettings.keys()
assert(#keys == 4, "every declaration is listed")
assert(
	table.concat(keys, ",") == "dashKey,hideHealthBar,shadowQuality,zoomSpeed",
	"and in a stable order"
)

const empty = { custom = { toggles = {}, numbers = {}, choices = {} } } :: Support.Loaded
assert(CustomSettings.toggle(empty, "hideHealthBar") == false, "a toggle falls back to its default")
assert(CustomSettings.number(empty, "zoomSpeed") == 1, "a number falls back to its default")
assert(
	CustomSettings.choice(empty, "shadowQuality") == "High",
	"a choice falls back to its default"
)

assert(CustomSettings.toggle(nil, "hideHealthBar") == false, "no settings yet is not an error")

const chosen = {
	custom = {
		toggles = { hideHealthBar = true },
		numbers = { zoomSpeed = 2.5 },
		choices = { shadowQuality = "Low" },
	},
} :: Support.Loaded
assert(
	CustomSettings.toggle(chosen, "hideHealthBar") == true,
	"a stored toggle wins over the default"
)
assert(CustomSettings.number(chosen, "zoomSpeed") == 2.5, "and a stored number")
assert(CustomSettings.choice(chosen, "shadowQuality") == "Low", "and a stored choice")

const off =
	{ custom = { toggles = { hideHealthBar = false }, numbers = {}, choices = {} } } :: Support.Loaded
assert(CustomSettings.toggle(off, "hideHealthBar") == false, "a stored false is a stored value")

const function accessor(value: unknown)
	return {
		Get = function()
			return value
		end,
	}
end

const saved = {
	custom = {
		toggles = { hideHealthBar = accessor(true) },
		numbers = { zoomSpeed = accessor(3) },
		choices = { shadowQuality = accessor("Medium") },
	},
} :: Support.Loaded
assert(CustomSettings.toggle(saved, "hideHealthBar") == true, "a toggle reads through an accessor")
assert(CustomSettings.number(saved, "zoomSpeed") == 3, "and a number")
assert(CustomSettings.choice(saved, "shadowQuality") == "Medium", "and a choice")

const untouched = {
	custom = {
		toggles = { hideHealthBar = accessor(nil) },
		numbers = {},
		choices = {},
	},
} :: Support.Loaded
assert(
	CustomSettings.toggle(untouched, "hideHealthBar") == false,
	"an accessor holding nothing falls back to the default"
)

assert(CustomSettings.accept("hideHealthBar", true) == true, "a toggle takes a boolean")
assert(CustomSettings.accept("hideHealthBar", "true") == nil, "and not the word")
assert(CustomSettings.accept("hideHealthBar", 1) == nil, "and not a number")
assert(CustomSettings.accept("hideHealthBar", nil) == nil, "and not nothing")

assert(CustomSettings.accept("zoomSpeed", 2) == 2, "a number in range is taken as it is")
assert(CustomSettings.accept("zoomSpeed", 99) == 4, "one above the range is clamped to the top")
assert(CustomSettings.accept("zoomSpeed", -99) == 0.5, "and one below to the bottom")
assert(CustomSettings.accept("zoomSpeed", "2") == nil, "a number as text is refused")

assert(CustomSettings.accept("zoomSpeed", 0 / 0) == nil, "NaN is refused")
assert(CustomSettings.accept("zoomSpeed", math.huge) == nil, "and so is infinity")
assert(CustomSettings.accept("zoomSpeed", -math.huge) == nil, "and negative infinity")

assert(CustomSettings.accept("shadowQuality", "Low") == "Low", "a listed choice is taken")
assert(CustomSettings.accept("shadowQuality", "Ultra") == nil, "an unlisted one is refused")
assert(CustomSettings.accept("shadowQuality", 1) == nil, "and so is a number")

assert(CustomSettings.key(empty, "dashKey") == "Q", "a key falls back to its default")
const bound =
	{ custom = { toggles = {}, numbers = {}, choices = { dashKey = "F" } } } :: Support.Loaded
assert(CustomSettings.key(bound, "dashKey") == "F", "and a bound key wins over it")

assert(CustomSettings.accept("dashKey", "F") == "F", "a real key is taken")
assert(CustomSettings.accept("dashKey", "LeftShift") == "LeftShift", "including a named one")
assert(CustomSettings.accept("dashKey", "NotAKey") == nil, "a name no KeyCode has is refused")
assert(CustomSettings.accept("dashKey", "") == nil, "and so is nothing")
assert(CustomSettings.accept("dashKey", 42) == nil, "and so is a number")

assert(
	CustomSettings.accept("shadowQuality", "LeftShift") == nil,
	"a choice still only takes what its options list"
)

assert(CustomSettings.accept("somethingElse", true) == nil, "an undeclared key is refused")

const written: { [string]: Support.Loaded } = {}

const function recorder(store: string)
	const function entry(key: string)
		return {
			Set = function(value: unknown)
				written[`{store}.{key}`] = value
			end,
		}
	end
	return setmetatable({ Child = entry }, {
		__index = function(_, key: string)
			return entry(key)
		end,
	})
end

const profile = {
	settings = {
		custom = {
			toggles = recorder("toggles"),
			numbers = recorder("numbers"),
			choices = recorder("choices"),
		},
		keybinds = recorder("keybinds"),
	},
}

local handler: ((Support.Loaded, Support.Loaded) -> ())? = nil

Support.load("src/Server/Settings/SettingsService.luau", {
	["@Server/Cooldown"] = Support.cooldown,
	["@Shared/Accounts/AccountData"] = {
		Server = {
			GetState = function()
				return "Ready"
			end,
			Batch = function(_player: unknown, write: () -> ())
				write()
			end,
			Get = function()
				return profile
			end,
		},
	},
	["@ServerNetwork/BlinkServer"] = {
		UpdateSettings = {
			On = function(callback)
				handler = callback
			end,
		},
	},
	["@Shared/Settings/CustomSettings"] = CustomSettings,
	["@Shared/Settings/Schema"] = Support.load("src/Shared/Settings/Schema.luau", {
		["@Shared/ConfigTypes"] = {},
		["@Config/Project"] = {
			emotes = {},
			fpsCaps = {},
			timings = { maximumQuickResetDelay = 3 },
		},
	}, {}),
	["@Shared/ClientInput"] = Support.clientInput,
}, {}).start()

assert(handler ~= nil, "the server must listen for settings updates")
const onUpdate = handler :: (Support.Loaded, Support.Loaded) -> ()

onUpdate(
	{} :: Support.Loaded,
	{
		customToggles = { hideHealthBar = true, hackedIn = true },
		customNumbers = { zoomSpeed = 99, alsoHacked = 5 },
		customChoices = { shadowQuality = "Low", andThis = "Low" },
	} :: Support.Loaded
)

assert(written["toggles.hideHealthBar"] == true, "a declared toggle is stored")
assert(written["numbers.zoomSpeed"] == 4, "a declared number is stored, clamped")
assert(written["choices.shadowQuality"] == "Low", "a declared choice is stored")

for key in written do
	assert(
		key == "toggles.hideHealthBar"
			or key == "numbers.zoomSpeed"
			or key == "choices.shadowQuality",
		`the server wrote "{key}", which Config > CustomSettings never declared`
	)
end

table.clear(written)
onUpdate({} :: Support.Loaded, { customToggles = { hideHealthBar = "yes" } } :: Support.Loaded)
assert(next(written) == nil, "a toggle sent a string writes nothing")

table.clear(written)
onUpdate({} :: Support.Loaded, { customChoices = { hideHealthBar = "true" } } :: Support.Loaded)
assert(next(written) == nil, "a toggle sent as a choice writes nothing")

table.clear(written)
onUpdate(
	{} :: Support.Loaded,
	{
		keybinds = { quickRestart = "R", fpsDecrease = "MouseButton2", fpsIncrease = "NotAKey" },
	} :: Support.Loaded
)
assert(written["keybinds.quickRestart"] == "R", "a real key is saved")
assert(written["keybinds.fpsDecrease"] == "MouseButton2", "and so is a mouse button")
assert(written["keybinds.fpsIncrease"] == nil, "a name no KeyCode has is not")

table.clear(written)
onUpdate(
	{} :: Support.Loaded,
	{
		keybinds = { quickRestartController = "ButtonY", allJumpsPlaceController = "NotAButton" },
	} :: Support.Loaded
)
assert(written["keybinds.quickRestartController"] == "ButtonY", "a controller button is saved")
assert(written["keybinds.allJumpsPlaceController"] == nil, "and a name no KeyCode has is not")

print("PASS custom settings: defaults, every rule, and a server that only writes what was declared")

return nil
