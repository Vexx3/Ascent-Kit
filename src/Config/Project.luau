--[=[
	Settings that apply to your whole game.

	The two save keys decide where player progress is stored. Changing a key
	gives everyone a fresh, empty save, so pick them once before you release and
	leave them alone after that.
]=]

const ConfigTypes = require("@Shared/ConfigTypes")

const Project: ConfigTypes.Project = {
	-- Which shape of Config this file is written for. A new release of Ascent
	-- that changes Config raises the number it expects, and the Output says so
	-- when yours is behind; the Updating section of that release's changelog
	-- says what to change. Change this only after doing that.
	configVersion = 2,

	-- What your game calls a tower: the word players read on the leaderboard,
	-- on the Exit button, and in the settings menu. It renames nothing in
	-- Workspace and changes no saved value.
	towerWord = "Tower",
	towerWordPlural = "Towers",

	-- What your game calls its currency. Like towerWord it renames nothing.
	currencyWord = "ticket",
	currencyWordPlural = "tickets",

	-- Discord activity for players using BloxstrapRPC. Omit name to use the
	-- experience name provided by the launcher.
	discordPresence = {
		enabled = true,
		name = "Ascent",
	},

	-- The teams a player is put on before and after a run. These have to match
	-- the Team instances in the place; the kit says so on startup if they do not.
	teamNames = {
		start = "Start",
		winners = "Winners",
	},

	-- Gameplay timings, in seconds. How the kit feels rather than what it
	-- allows: the caps that stop a client sending nonsense are deliberately not
	-- here, since a fangame weakening its own validation is not an improvement.
	timings = {
		-- How long a part ignores the same player after they touch it. Applies
		-- to every checkpoint, winpad and marker in the kit.
		touchDebounce = 0.1,
		-- How long between teleport requests from one player, and how long the
		-- kit waits before telling them the teleport did not happen.
		teleportCooldown = 1.5,
		teleportTimeout = 30,
		-- The longest hold the Quick Reset setting can be set to. A player can
		-- pick anything from 0 up to this.
		maximumQuickResetDelay = 3,
		-- The most seconds between the two presses of a double-tap restart.
		doubleTapRestartWindow = 0.4,
		-- Seconds before a shutdown (an update, or the shutdown command) that
		-- everyone is warned, and how long each warning stays up.
		shutdownWarnings = { 300, 120, 60, 30, 15 },
		shutdownNotice = 8,
	},

	-- The emotes players can play, in picker order. Each also needs a key in
	-- Config > Settings under `keybinds.emotes`, and a row in Settings >
	-- Controls named after it capitalised: dance2 needs a row called Dance2.
	--
	-- These are Roblox's own Animate emotes, so every avatar can play them. The
	-- full set is dance, dance2, dance3, laugh, cheer, point and wave.
	emotes = { "dance2", "laugh", "cheer" },

	-- The frame rates the FPS Cap setting offers, in the order its dropdown
	-- lists them and the FPS keys step through them. Off is always the first option and is not listed here, so
	-- a player can never be left unable to turn the cap off.
	fpsCaps = { 60, 75, 90, 144, 165, 240 },

	-- Turn a whole mode off: its buttons, menus, keybinds and leaderboard stat
	-- go, and the server never starts it.
	allJumpsEnabled = true,
	practiceEnabled = true,

	-- The Leaderboards menu, and the fastest times it shows. Off, its tab goes
	-- and no fastest time is written.
	leaderboardsEnabled = true,

	-- Where saved progress goes in a published game. Any name works; it just
	-- has to stay the same forever.
	dataStoreKey = "ASCENT_STABLE",

	-- A separate save used only while you test in Studio, so your testing never
	-- touches real players' progress. Keep it different from the one above.
	dataStoreKeyStudio = "STUDIO_KEY_1_SCRIBE",

	-- What Studio testing does with saves:
	--   "Mock"   fake save that disappears when you stop the test (recommended)
	--   "Live"   really writes to dataStoreKeyStudio
	--   "NoSave" reads the real save under dataStoreKeyStudio and never writes it
	dataStoreStudioMode = "Mock",

	-- Seconds between drift checks. Clients draw their timer from the shared start time.
	timerSyncInterval = 2,

	-- How often, in seconds, the server checks whether players have reached a
	-- checkpoint. Lower catches fast players sooner and costs more work.
	checkpointInterval = 0.25,

	-- Shortest gap, in seconds, between restarts from the same player. A
	-- restart that rebuilds the tower waits at least half a second whatever
	-- this says, since that is thousands of parts cloned for one player.
	restartCooldown = 0.1,

	-- Keep one clean copy of the current tower's client objects for restarts.
	-- Saves repeat downloads at the cost of extra memory and a longer first load.
	cacheClientObjects = false,

	-- Restarting during a tower rush sends the player back to its first tower
	-- instead of restarting only the tower they are in.
	restartResetsTowerRush = true,

	-- Seconds between winpad color and material changes, when the flashing
	-- below is turned on.
	winpadInterval = 0.25,

	-- Winpads flash color and material while someone is inside their tower.
	winpadsChangeColor = true,
	winpadsChangeMaterial = true,

	-- Show display names instead of usernames in win messages.
	useDisplayName = false,

	-- How far above a checkpoint, spawn, or marker a player lands when the kit
	-- teleports them. Raise it if your characters clip into the floor.
	teleportHeight = 3,

	-- Size of the block the All Jumps mode places at a saved position.
	allJumpsMarkerSize = Vector3.new(2, 2, 1),

	-- Saved runs: an All Jumps run, its checkpoints and its time, saved to a
	-- slot and picked up later, in this place or another. Set enabled = true
	-- to turn them on.
	savedRuns = {
		enabled = false,
		-- One entry per slot, in order, at most 30. {} is a slot everyone has,
		-- { allJumps = 10 } needs ten All Jumps wins, and { gamePass = "SaveSlots" }
		-- needs that pass from Config > GamePasses. A slot behind a pass whose
		-- id is 0 is not shown.
		slots = {
			{},
			{},
			{},
			{ allJumps = 10 },
			{ allJumps = 25 },
			{ gamePass = "SaveSlots" },
			{ gamePass = "SaveSlots" },
		},
		-- Seconds between saves of a run for a player with Auto Save on. An
		-- autosave keeps to the run's own slot or an empty one, and never
		-- writes over another run.
		autoSaveInterval = 15,
		-- The most checkpoints a slot keeps, up to 200. Past it, the oldest go.
		maxCheckpoints = 50,
		-- Seconds a player waits between saving, loading, deleting and editing.
		cooldown = 3,
		-- Winning a saved run empties its slot, even a locked one.
		clearOnWin = true,
	},

	-- How close another player must be, in studs, for the "Near" option of the
	-- Hide Players setting to hide them.
	hidePlayersNearDistance = 10,

	-- Warnings printed to the Output window while you build. These only help
	-- you set towers up; turn them off once your game is finished.
	checkpointsMissingWarning = true,
	noMinimumTimeWarning = true,
	r15Warning = true,
	-- Names any tower standing in this place that Config > Towers does not
	-- list. Those play here and are invisible from every other place in your
	-- game.
	uncataloguedTowerWarning = true,
}

return Project
