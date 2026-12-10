--[=[
	Settings you add yourself. Each becomes a row in the Settings menu, saves
	with the player and comes back when they rejoin; nothing else needs
	editing.

	Rows are copied from Toggle, Choice, Number and Key under
	`StarterGui > MainMenu > ... > SettingsMenu > CustomTemplates`, so style
	those. A row you author yourself, named after the key, is used as it is.

	Read one with the reader for its kind -- `toggle`, `number`, `choice` or
	`key`:

		local CustomSettings = require(ReplicatedStorage.Shared.Settings.CustomSettings)
		CustomSettings.toggle(settings, "hideHealthBar")

	The key on the left is saved with the player, so keep it once your game is
	out. The name, range and options can change whenever you like.

	https://kiels.dev/Ascent/guide/custom-settings
]=]

const ConfigTypes = require("@Shared/ConfigTypes")

const CustomSettings: ConfigTypes.CustomSettings = {
	-- A switch. `default` is what a new player starts with, and `category` is
	-- the tab it appears under -- "Gameplay" when you leave it out.
	--   hideHealthBar = { kind = "toggle", default = false, category = "Visual" },

	-- A slider. `increment` is how far one step moves it, and defaults to 1.
	--   zoomSpeed = { kind = "number", default = 1, min = 0.5, max = 4, increment = 0.5 },

	-- A dropdown. `default` has to be one of `options`.
	--   shadowQuality = { kind = "choice", default = "High", options = { "Low", "High" } },

	-- A key the player can rebind. `default` is a KeyCode name. The kit saves it
	-- and draws the row; listening for the press is your own script.
	--   dashKey = { kind = "key", default = "Q", category = "Controls" },
}

return CustomSettings
