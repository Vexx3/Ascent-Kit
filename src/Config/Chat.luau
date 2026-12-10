--[=[
	Chat tags, win messages, and Discord webhook messages.

	Anything in curly braces is filled in for you. The ones you can use are
	{PlayerName}, {EndingName}, {Time}, {BoostList}, {ModifierList},
	{TowerCount}, {DifficultyEmoji}, and {Player}.
]=]

const ConfigTypes = require("@Shared/ConfigTypes")

const Chat: ConfigTypes.Chat = {
	tags = {
		styles = {
			-- `colors` fades a tag instead of `color`'s one shade: any number of
			-- stops, spread evenly across its characters. Only the tag is
			-- coloured; the player's name keeps the colour the chat gives it.

			Owner = {
				text = "[Owner]",
				colors = {
					Color3.fromRGB(255, 170, 0),
					Color3.fromRGB(255, 248, 214),
					Color3.fromRGB(255, 170, 0),
				},
			},
			Administrator = { text = "[Admin]", color = Color3.fromRGB(255, 85, 85) },
			Developer = { text = "[Developer]", color = Color3.fromRGB(85, 170, 255) },
			Moderator = { text = "[Moderator]", color = Color3.fromRGB(170, 85, 255) },
			["Verified Builder"] = {
				text = "[Verified Builder]",
				color = Color3.fromRGB(85, 255, 85),
			},
			Member = { text = "[Member]", color = Color3.fromRGB(31, 34, 255) },
			VIP = {
				text = "[VIP]",
				colors = {
					Color3.fromRGB(255, 240, 120),
					Color3.fromRGB(255, 150, 0),
				},
			},
		},
		-- Give a tag to one player by their Roblox user ID. A VIP game pass
		-- gives its own tag, named by its `chatTag` in Config > GamePasses.
		--   [123456789] = "Owner",
		byUser = {},
		-- Give a tag to everyone in a Roblox group.
		--   { groupId = 1234567, roles = { [255] = "Owner" } },
		byGroup = {},
	},

	messages = {
		winMessage = "{PlayerName} has beaten {EndingName} in {Time}",
		allJumpsWinMessage = "{PlayerName} has all-jumped {EndingName} in {Time}",
		boostsUsedMessage = "\nUsed: {BoostList}",
		-- Added to a win with modifiers, from Config > Modifiers.
		modifiersMessage = "\nModifiers: {ModifierList}",
		-- The chat channel win messages appear in.
		channel = "RBXSystem",
		-- Font used for normal difficulties...
		fontFace = "SourceSansBold",
		fontSize = 18,
		-- ...and for difficulties with fancyFont = true in Config > Towers.
		fancyFontFace = "Fantasy",
		fancyFontSize = 22,
	},

	-- Wins posted to Discord. Off until you have set the webhook up: the URL is
	-- a secret in the Creator Dashboard rather than something written here, and
	-- the guide walks through it.
	-- https://kiels.dev/Ascent/guide/announcements-webhooks
	webhooks = {
		enabled = false,
		normalMessage = "**{PlayerName}** has beaten **{EndingName} [{DifficultyEmoji}]** in `{Time}`",
		allJumpsMessage = "**{PlayerName}** has all-jumped **{EndingName} [{DifficultyEmoji}]** in `{Time}`",
		rushMessage = "**{PlayerName}** has beaten **{EndingName} [{DifficultyEmoji}]** in `{Time}` ({TowerCount} towers total!!)",
		allJumpsRushMessage = "**{PlayerName}** has all-jumped **{EndingName} [{DifficultyEmoji}]** in `{Time}` ({TowerCount} towers total!!)",
		boostsUsedMessage = "\nUsed: {BoostList}",
		modifiersMessage = "\nModifiers: {ModifierList}",

		-- Post a detailed report to the ANTICHEAT_WEBHOOK secret when a win fails
		-- the server checks. Off until you have set that secret up.
		antiCheat = false,
	},

	-- Far messages, as EToH has them: a run that ends far up a hard tower is
	-- announced, such as "kiel died VERY far in ToTDS after 12:34".
	-- Both messages take {Player} {Action} {Far} {Tower} {TowerName}
	-- {Difficulty} {Time} {Progress} (72%) and {Checkpoint} (7/10).
	-- {DifficultyEmoji} is a Discord emoji, so it belongs in discordMessage.
	farMessages = {
		-- In this server's chat only, as a server win is: the same prefix, in
		-- the tower's difficulty colour. Always the plain fontFace, never the
		-- fancy one, since this is progress rather than a win.
		chat = true,
		chatMessage = "{Player} {Action} {Far} in {Tower} after {Time}",
		-- On Discord as well. Off until the webhook secret exists, under
		-- Creator Dashboard > Secrets.
		discord = false,
		webhook = "FAR_WEBHOOK",
		discordMessage = "**{Player}** {Action} {Far} in **{Tower} [{DifficultyEmoji}]** after `{Time}`",

		-- The word for each way a run ends. "" sends nothing for that one.
		-- `practice`, `allJumps` and `normal` are switching to that mode, so
		-- switching to All Jumps far up a Normal run is "all-jumped far".
		actions = {
			died = "died",
			restarted = "restarted",
			exited = "exited",
			quit = "quit",
			practice = "practiced",
			allJumps = "all-jumped",
			normal = "",
			-- Leaving a run to carry on a saved one.
			savedRun = "",
		},
		-- Practice runs never post. All Jumps runs do only when this is true.
		allJumpsRuns = false,
		boostedRuns = true,

		-- The levels of far, in order. A level is reached once a run has passed
		-- `at` of the tower's checkpoints (0.7 is 70%), and the furthest one
		-- reached is posted. A tower whose checkpoints carry a FarMessage
		-- attribute uses those instead: FarMessage = "VERY far" on checkpoint
		-- 12 means passing checkpoint 12 is VERY far.
		sets = {
			Catastrophic = { { word = "far", at = 0.7 } },
			["Horrific+"] = { { word = "far", at = 0.7 }, { word = "VERY far", at = 0.9 } },
			Citadel = { { word = "pretty far", at = 0.7 }, { word = "VERY far", at = 0.9 } },
			["Rediculously Long"] = {
				{ word = "far", at = 0.55 },
				{ word = "VERY far", at = 0.75 },
				{ word = "EXTREMELY FAR", at = 0.9 },
			},
			["Inhumanely Long"] = {
				{ word = "far", at = 0.45 },
				{ word = "VERY far", at = 0.6 },
				{ word = "EXTREMELY FAR", at = 0.75 },
				{ word = "REDICULOUSLY FAR", at = 0.9 },
			},
			["Impossibly Long"] = {
				{ word = "slightly far", at = 0.2 },
				{ word = "far", at = 0.4 },
				{ word = "VERY far", at = 0.55 },
				{ word = "EXTREMELY FAR", at = 0.7 },
				{ word = "REDICULOUSLY FAR", at = 0.85 },
			},
		},

		-- The set each difficulty's towers use, from that difficulty up to the
		-- next one listed. Easier towers post nothing.
		byDifficulty = {
			Catastrophic = "Catastrophic",
			Horrific = "Horrific+",
		},
		-- A tower type's set, in place of its difficulty's, for towers hard
		-- enough to post at all. A tower can name its own set too: farMessages
		-- in Config > Towers, or a FarMessages attribute, which wins over both.
		byType = {
			Citadel = "Citadel",
		},
	},

	-- Picked at random when a win fails the server checks. Add your own.
	antiCheatKickMessages = {
		"{Player} wasn't an epic gamer",
		"{Player} wasn't a cool kid",
		"{Player} did an oopsie",
		"{Player} was yeeted from the server",
		"{Player} tried their best but didn't succeed",
		"{Player}'s gaming chair was just too good",
		"{Player} loves this game so much that they cheated",
	},
}

return Chat
