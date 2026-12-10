--[=[
	Register every tower, tower rush and difficulty here.

	Difficulty numbers read as `rating.sub`: 8.37 is an Insane tower 0.37 into
	its rating, which the sub-difficulty list below calls Low-Mid. Ratings
	count up the `difficulties` list from `firstRating`.

	Every tower names the Area it stands in, an `id` from Config > Worlds.
	This list is the one description of the game every place carries: an
	attribute on a tower's folder wins over what is written here, but only in
	the place holding it. Endings are attributes on the winpad, not here.
]=]

const ConfigTypes = require("@Shared/ConfigTypes")

const Towers: ConfigTypes.Towers = {
	-- What kinds of tower your game has. EToH sizes these by floor count: a
	-- Steeple is 5 to 6 floors, a Tower 9 to 10, a Citadel 12 to 25, an Obelisk
	-- 30 or more. `noBoosts` bans boost items in every tower of that type.
	types = {
		Steeple = { name = "Steeple", ticketMultiplier = 0.5 },
		Tower = { name = "Tower" },
		Citadel = { name = "Citadel", ticketMultiplier = 2, noBoosts = true },
		Obelisk = { name = "Obelisk", ticketMultiplier = 3, noBoosts = true },
	},

	-- The type a tower gets when it does not name one.
	defaultType = "Tower",

	-- Every tower in the game, wherever it stands. `area` names an Area from
	-- Config > Worlds and is what puts the tower on the chart. `extended = true`
	-- marks an event tower: the Completions chart shows and counts it only
	-- under the Extended Completions setting, as it does every rush.
	towers = {
		ToDA = { name = "Tower of Dead Arctic", difficulty = 10.99, area = "Ring1", type = "Tower" },
		ToFaI = {
			name = "Tower of Fire and Ice",
			difficulty = 5.42,
			area = "Ring1",
			type = "Tower",
		},
		ToATV = {
			name = "Tower of Amping The Voltage",
			difficulty = 8.81,
			area = "Ring1",
			type = "Tower",
		},
		ToIH = {
			name = "Tower of Irritating Hassles",
			difficulty = 3.52,
			area = "Ring1",
			type = "Tower",
		},
		ToTM = {
			name = "Tower of Transcedental Mastery",
			difficulty = 11.36,
			area = "Ring1",
			type = "Tower",
		},
		ETV5 = { name = "Example Tower V5", difficulty = 1.00, area = "Ring1" },
		ETV6 = { name = "Example Tower V6", difficulty = 8.01, area = "Ring1" },
		ToNI = { name = "Tower of No Idea", difficulty = 1.34, area = "Ring1" },
		ToU = { name = "Tower of Uneasiness", difficulty = 2.34, area = "Ring1" },
		ToFH = { name = "Tower of Fractured Hyperactivity", difficulty = 4.45, area = "Ring1" },
		ToCK = { name = "Tower of Consulting Keeper", difficulty = 6.45, area = "Ring1" },
		ToAS = { name = "Tower of Ascension Sweet", difficulty = 7.45, area = "Ring1" },
		ToDNE = {
			name = "Tower of Delightfully Nightmarish Endeavors",
			difficulty = 9.26,
			area = "Ring1",
		},
		CoIL = {
			name = "Citadel of Infuriating Layers",
			difficulty = 7.55,
			area = "Ring1",
			type = "Citadel",
		},
		CoT = {
			name = "Citadel of Tribulations",
			difficulty = 8.55,
			area = "Ring1",
			type = "Citadel",
		},

		-- Tower rushes are registered here too, so they show up in the
		-- completions menu alongside towers.
		TSR = { name = "Tower Storage Rush", difficulty = 7.75, area = "Ring1" },
		ETR = { name = "Example Tower Rush", difficulty = 8.37, area = "Ring1" },
	},

	-- Each rush plays its towers in order, then sends the player to the
	-- winroom marker. Set `noBoosts = true` to ban boost items for the run.
	rushes = {
		ETR = {
			winroomMarker = "WinroomSpawn",
			towers = { "ETV5", "ETV6" },
		},
		TSR = {
			winroomMarker = "WinroomSpawn",
			towers = { "ToNI", "ToU", "ToFH", "ToCK", "ToAS" },
			noBoosts = true,
		},
	},

	-- Badges for reaching a goal rather than beating one tower. A badge is
	-- given once every rule in its entry is met: after a win, as the player
	-- joins, or while they play, so anyone who already qualifies gets it too.
	-- Towers from every World count.
	--   towerCompletions  this many different towers beaten
	--   difficulties      this many towers at each difficulty or harder
	--   requiredTowers    these exact towers beaten
	--   completedAreas    every tower in these Areas beaten (event towers
	--                     marked `extended` are left out, rushes too)
	--   elo               at least this much Elo
	--   sessionMinutes    this many minutes in one server without leaving;
	--                     teleporting to another Area starts it again
	--   allJumps          true counts All Jumps wins instead of Normal ones
	-- Put your own badge IDs in `id`.
	goalBadges = {
		-- { id = 1234567890, towerCompletions = 10 },
		-- { id = 1234567890, difficulties = { Insane = 1 } },
		-- { id = 1234567890, requiredTowers = { "ToNI", "ToU" } },
		-- { id = 1234567890, completedAreas = { "Ring1" } },
		-- { id = 1234567890, towerCompletions = 10, allJumps = true },
		-- { id = 1234567890, elo = 5000 },
		-- { id = 1234567890, sessionMinutes = 180 },
	},

	-- The rating of the first difficulty below. Set it to 0 to start the chart
	-- under Easy, with a difficulty such as Effortless first in the list.
	firstRating = 1,

	-- Order is the rating, one more for each entry: from 1, Easy is 1 and Nil
	-- is 14. `announceGlobally` posts wins at this difficulty to every server,
	-- and `fancyFont` switches the win message to the fancy chat font.
	difficulties = {
		{
			name = "Easy",
			color = Color3.fromRGB(124, 255, 77),
			image = "rbxassetid://83047584080250",
			emoji = "<:Easy:1301038309509955605>",
		},
		{
			name = "Medium",
			color = Color3.fromRGB(255, 255, 0),
			image = "rbxassetid://119769712720704",
			emoji = "<:Medium:1301040372608143401>",
		},
		{
			name = "Hard",
			color = Color3.fromRGB(255, 162, 0),
			image = "rbxassetid://140187386588235",
			emoji = "<:Hard:1301040697356582933>",
		},
		{
			name = "Difficult",
			color = Color3.fromRGB(255, 80, 80),
			image = "rbxassetid://139841926896555",
			emoji = "<:Difficult:1301040794169511977>",
		},
		{
			name = "Challenging",
			color = Color3.fromRGB(200, 0, 0),
			image = "rbxassetid://94154288411120",
			emoji = "<:Challenging:1301041033382985789>",
		},
		{
			name = "Intense",
			color = Color3.fromRGB(23, 26, 33),
			image = "rbxassetid://101774383327800",
			emoji = "<:Intense:1301041176098508851>",
		},
		{
			name = "Remorseless",
			color = Color3.fromRGB(255, 0, 230),
			image = "rbxassetid://116331833567780",
			emoji = "<:Remorseless:1301041291215241321>",
		},
		{
			name = "Insane",
			color = Color3.fromRGB(0, 0, 255),
			announceGlobally = true,
			image = "rbxassetid://82804483457618",
			emoji = "<:Insane:1301041430445162528>",
		},
		{
			name = "Extreme",
			color = Color3.fromRGB(3, 137, 255),
			announceGlobally = true,
			image = "rbxassetid://92001649502043",
			emoji = "<:Extreme:1301041835854004265>",
		},
		{
			name = "Terrifying",
			color = Color3.fromRGB(0, 255, 255),
			announceGlobally = true,
			image = "rbxassetid://86595383533997",
			emoji = "<:Terrifying:1301041950010642483>",
		},
		{
			name = "Catastrophic",
			color = Color3.fromRGB(255, 255, 255),
			fancyFont = true,
			announceGlobally = true,
			image = "rbxassetid://102078640534270",
			emoji = "<:Catastrophic:1301042083179663362>",
		},
		{
			name = "Horrific",
			color = Color3.fromRGB(255, 163, 252),
			fancyFont = true,
			announceGlobally = true,
			image = "rbxassetid://87361619716878",
		},
		{
			name = "Unreal",
			color = Color3.fromRGB(161, 0, 194),
			fancyFont = true,
			announceGlobally = true,
			image = "rbxassetid://76309329757383",
		},
		{
			name = "Nil",
			color = Color3.fromRGB(101, 102, 109),
			fancyFont = true,
			announceGlobally = true,
			announceAllJumpsGlobally = true,
			image = "rbxassetid://71617965011918",
		},
	},

	-- Bands of difficulties with a shared name, the way EToH groups its chart.
	-- `from` and `to` are ratings, both included. `webhook` names the Discord
	-- secret wins in that band post to; leave it out for NORMAL_WEBHOOK.
	categories = {
		{ name = "Beginner", from = 1, to = 3, color = Color3.fromRGB(124, 255, 77) },
		{ name = "Intermediate", from = 4, to = 5, color = Color3.fromRGB(255, 80, 80) },
		{ name = "Advanced", from = 6, to = 7, color = Color3.fromRGB(255, 0, 230) },
		{
			name = "Soul Crushing",
			from = 8,
			to = 11,
			color = Color3.fromRGB(0, 0, 255),
			webhook = "SC_WEBHOOK",
		},
		{
			name = "Soul Crushing+",
			from = 12,
			to = 14,
			color = Color3.fromRGB(161, 0, 194),
			webhook = "SC_WEBHOOK",
		},
	},

	-- What the decimal part of a difficulty is called. `upTo` is the last decimal
	-- in each band, so 9.30 is Low and 9.05 is Bottom.
	subDifficulties = {
		{ upTo = 0.00, name = "Baseline", color = Color3.fromRGB(35, 202, 199) },
		{ upTo = 0.11, name = "Bottom", color = Color3.fromRGB(35, 202, 132) },
		{ upTo = 0.22, name = "Bottom-Low", color = Color3.fromRGB(35, 202, 65) },
		{ upTo = 0.33, name = "Low", color = Color3.fromRGB(89, 202, 35) },
		{ upTo = 0.44, name = "Low-Mid", color = Color3.fromRGB(151, 202, 35) },
		{ upTo = 0.55, name = "Mid", color = Color3.fromRGB(201, 202, 35) },
		{ upTo = 0.66, name = "Mid-High", color = Color3.fromRGB(202, 164, 35) },
		{ upTo = 0.77, name = "High", color = Color3.fromRGB(202, 125, 35) },
		{ upTo = 0.88, name = "High-Peak", color = Color3.fromRGB(202, 74, 35) },
		{ upTo = 0.99, name = "Peak", color = Color3.fromRGB(202, 35, 35) },
	},
}

return Towers
