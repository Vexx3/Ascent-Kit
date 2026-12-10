--[=[
	What a brand new player's settings start as.

	Players change these in the in-game Settings menu, and their choices are
	saved. Editing this file only changes the starting point for people who
	have never played before.
]=]

const ConfigTypes = require("@Shared/ConfigTypes")

const Settings: ConfigTypes.Settings = {
	-- Restart Key: how the restart key restarts a run. "Hold" it for
	-- quickResetDelay seconds (Hold Time), "Double Tap" it, or "Off".
	restartMode = "Hold",
	-- Seconds the restart key is held, in Hold. 0 restarts at once, and the
	-- most is Config > Project's maximumQuickResetDelay (3 as shipped).
	quickResetDelay = 1,
	-- Dying or resetting in a tower starts it again from the bottom, in every
	-- mode. Off, a death ends a Normal run and sends All Jumps and Practice back
	-- to their checkpoint.
	restartOnDeath = false,
	-- Truss Fix: steadier physics on very high frame rates.
	highFPSPhysicsFix = false,
	-- "Off", or one of the frame rates in Config > Project.fpsCaps written
	-- as text. Capping costs the client CPU, so Off is the right default.
	fpsCap = "Off",
	-- Show the camera alignment arrows in the HUD. Offered on touch devices
	-- only: a mouse can already turn the camera freely.
	alignmentButtons = false,
	-- Show the emote picker in the HUD. The emote keys under keybinds.emotes
	-- work either way; this is only the on-screen buttons.
	emoteButtons = false,

	-- Which towers stay loaded: "Load All", "Unload Towers", or "Unload All".
	-- A tower's Obby folder is only in Workspace while it is being played, which
	-- is a lighter game to stand in.
	towerLoadingBehavior = "Unload Towers",
	-- The Performance Stats in the topbar: frames a second, ping in
	-- milliseconds, and whether each says what it is ("FPS: 60") or is the
	-- bare number. Players tick each in Settings > Visual.
	fpsDisplay = false,
	pingDisplay = false,
	statsLabels = true,
	-- Show in the topbar how many people are spectating the player.
	showSpectatorCount = false,
	-- An overlay of the keys and mouse a player is pressing, for recording:
	-- WASD, Shift, Space, the flip key, < and >, and the mouse. Keyboard only.
	keyOverlay = false,
	hideTimer = false,
	-- Fade the menu and music buttons out while climbing. They come back while
	-- the pointer is over them, or for a moment after a tap on a phone.
	hideUI = false,
	-- While standing in a part that corner flips, show a black copy of the
	-- player where flipping would put them, and which way they would face.
	flipIndication = true,
	-- Show event towers, closed places and tower rushes on the Completions
	-- chart, and count them. Off, the chart counts normal towers only.
	extendedCompletions = false,
	-- Keep the player's own progress to themselves: their far messages are
	-- not sent, in chat or on Discord. See farMessages in Config > Chat.
	disableProgress = false,
	-- Show tower wins in chat at all, and if so, only Normal ones rather than
	-- All Jumps ones too.
	winMessages = true,
	legitWinMessagesOnly = false,
	-- Hide switched-off backpack items instead of showing them greyed out.
	hideDisabledItems = false,
	-- Hide other players: "Off", "Not Friended", "Everyone Else", "Near",
	-- "You".
	invisiblePlayers = "Off",
	mobileDPad = "Off",
	-- Hide trails and auras: "Off", "Everyone Else", "Yours", "All".
	hideCosmetics = "Off",
	-- How many of the tower keys a player carries trail behind their
	-- character; any more show in the key display on screen. 0 puts every key on
	-- screen, and 11 or more keeps them all behind the character.
	keyDisplayLimit = 5,
	hideBubbleChat = false,
	alignmentDot = false,
	-- Fade the player's own accessories once the camera is close enough that
	-- Roblox has begun fading the body, so a hat or hair cannot sit in front of
	-- the jump you are lining up.
	transparentAccessories = false,
	-- Camera shake with the music: "Off", "Low", "Medium", "High", "OMG Why",
	-- "AAAAA".
	audioVisualizer = "Off",
	-- Open menus and move toasts without sliding, and stop the menus' hover
	-- animations. Roblox's own Reduce Motion setting does the same, either way.
	reduceMotion = false,
	-- Ask before a menu action that ends a run or leaves the server, such as
	-- Restart Run, Exit, Rejoin or a mode switch, and before Reset UI Layout.
	-- Players who know the menu can switch it off to act at once.
	confirmActions = true,
	-- How big the menu and the tower HUD are drawn, from 0.5 to 1.5 in steps
	-- of 0.05. 1 is as built.
	uiScale = 1,

	-- 0 is silent and 2 is double volume.
	musicVolume = 0.5,
	-- The stops on the Music Volume slider, in percent, from 0 to 200.
	musicVolumeSteps = { 0, 25, 50, 75, 100, 125, 150, 170, 200 },

	-- All Jumps and Practice checkpoints. Teleporting to one also turns the
	-- camera back to where it faced when the checkpoint was placed, and the
	-- markers are this see-through: 0 solid, 1 invisible.
	checkpointCamera = true,
	checkpointTransparency = 0.5,
	-- Loading a checkpoint also puts the tower's buttons back as they were --
	-- pressed or not, and a timed one with the time it had left -- and the
	-- lighting its lighting changers had set.
	checkpointButtons = true,
	checkpointLighting = true,
	-- And the boosts the player had, with the time each had left, and the
	-- tower's keys, morphers and pushboxes as they were.
	checkpointBoosts = true,
	checkpointObjects = true,

	-- Saved runs: save the All Jumps run every few seconds without being asked,
	-- into this slot when it is free. Off, a run is saved only when the player
	-- saves it. See Config > Project.savedRuns.
	autoSaveRuns = false,
	autoSaveSlot = 1,

	-- Starting keys. Use any Roblox KeyCode name, such as "R" or "LeftShift".
	-- Give every action a key of its own: two sharing one both fire, and the
	-- Output says so on every start.
	keybinds = {
		quickRestart = "R",
		cornerFlipKeyboard = "F",
		cornerFlipController = "ButtonX",
		allJumpsPlace = "E",
		allJumpsTeleport = "Q",
		allJumpsRemove = "V",
		-- Puts the tower's client objects back in All Jumps and Practice, as the
		-- menu's Reset Objects button does.
		resetObjects = "G",
		fpsIncrease = "Equals",
		fpsDecrease = "Minus",
		-- The buttons along the top of the screen: the menu, spectating, and the
		-- checkpoint panel in All Jumps and Practice. Leave one out and it starts
		-- with no key until a player picks one.
		menu = "M",
		spectate = "P",
		checkpoints = "C",
		-- While spectating, the player before and after. Only then do they take
		-- these keys, so they can share them with the All Jumps keys.
		spectatePrevious = "Q",
		spectateNext = "E",

		-- The same run keys on a controller: any Gamepad KeyCode name, such as
		-- "ButtonY" or "DPadUp". Restarting is held, as on a keyboard. Leave one
		-- out and that action starts with no button until a player picks one.
		quickRestartController = "ButtonY",
		allJumpsPlaceController = "DPadUp",
		allJumpsTeleportController = "DPadRight",
		allJumpsRemoveController = "DPadDown",
		spectatePreviousController = "ButtonL1",
		spectateNextController = "ButtonR1",

		-- One key per emote, named after the emote it plays. Every name here
		-- has to appear in `emotes` in Config > Project, and a settings row
		-- named after it -- Dance2 for dance2 -- is what lets a player change
		-- it. An emote with no key here simply has none, and is still
		-- reachable from the emote picker on screen.
		emotes = {
			dance2 = "T",
			laugh = "Y",
			cheer = "U",
		},
	},

	-- Settings you added yourself live in Config > CustomSettings; this is only
	-- where a player's choices are kept, and a new player has made none.
	custom = { toggles = {}, numbers = {}, choices = {} },
}

return Settings
