--[=[
	The Credits page, opened from the ⓘ button by the menu's X: the people who
	made your game. Each group is a heading with its people under it, in the
	order written here.

	A person is a name in quotes, or a Roblox user ID without quotes. A user ID
	shows their avatar and their display name, kept up to date.

	The ⓘ button is hidden while there are no groups and `showAscent` is off.
]=]

const ConfigTypes = require("@Shared/ConfigTypes")

const Credits: ConfigTypes.Credits = {
	groups = {
		-- { title = "Created by", people = { 123456789 } },
		-- { title = "Builders", people = { 123456789, "A builder's name" } },
		-- { title = "Thanks to", people = { "Our testers", "Everyone who plays" } },
	},

	-- Shows "Made with Ascent" and the kit's creator in Credits.
	showAscent = true,
}

return Credits
