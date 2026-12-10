--[=[
	Who can open the administrator console, the in-game command bar for
	giving tickets, kicking players, loading towers and the like, and which
	commands each of your staff can use.

	https://kiels.dev/Ascent/guide/commands
]=]

const ConfigTypes = require("@Shared/ConfigTypes")

const Admin: ConfigTypes.Admin = {
	-- Off removes the console from the game entirely.
	enabled = true,
	-- Anyone testing in Studio gets the highest role. Turn this off if you share
	-- the place file with builders who should not have it.
	allowStudio = true,
	-- The keys that open the console. Players without a role get nothing.
	activationKeys = { Enum.KeyCode.F4 },
	-- The console button's icon in the topbar.
	consoleIcon = "rbxassetid://93127873735815",

	-- The group whose ranks the roles below read. 0 means the group that owns
	-- the experience; a game you own yourself needs a group ID here to use
	-- ranks at all.
	groupId = 0,

	-- Your staff roles, lowest first. Each can use every command the roles
	-- below it can. A player gets the highest role they qualify for: by user ID,
	-- or by holding at least `groupRank` in the group above. Whoever owns the
	-- experience always gets the highest one: you, or the group's owner rank.
	-- Rename them, or add your own, such as a "Staff" below Moderator.
	--   { name = "Moderator", userIds = { 123456789 }, groupRank = 100 },
	roles = {
		{ name = "Moderator", userIds = {} },
		{ name = "Admin", userIds = {} },
		{ name = "Owner", userIds = {} },
	},

	-- The lowest role each group of commands needs. A group not listed here
	-- needs the highest role, so a command you add is safe until you say
	-- otherwise. The first six are the kit's; the rest are Cmdr's own.
	permissions = {
		Info = "Moderator", -- kit-info, staff, data-summary, leaderboard
		Moderation = "Moderator", -- kick, mute, unmute, freeze, unfreeze
		Towers = "Moderator", -- tower-load and the other tower commands, heal
		Rewards = "Admin", -- tickets, cosmetics, shop items, game passes, badges, towers
		Data = "Admin", -- data-save, data-health, recount-badges, gamepass-refresh
		Server = "Admin", -- shutdown
		DefaultAdmin = "Admin", -- ban, unban, teleport, kill, respawn, goto-place
		DefaultDebug = "Admin", -- blink, thru, position
		DefaultUtil = "Moderator", -- clear, history, alias, var
		Help = "Moderator", -- help
		UserAlias = "Moderator", -- bring, to, refresh: what they run is checked too
	},

	-- One command's role, over its group's.
	commands = {
		-- So moderators can use bring, to and refresh.
		teleport = "Moderator",
		respawn = "Moderator",
		position = "Moderator",
		-- These read or delete everything a player has saved.
		["data-export"] = "Owner",
		["data-erase"] = "Owner",
	},

	-- Guard rails on the ticket commands, so one mistyped number cannot ruin a
	-- player's balance.
	maxTicketChange = 1_000_000,
	maxTicketBalance = 1_000_000_000,

	-- Seconds a command waits for a save to be confirmed before it reports the
	-- save as still pending.
	saveTimeout = 15,
}

return Admin
