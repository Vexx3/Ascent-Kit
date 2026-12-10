--[=[
	The colors the kit uses for its signs, HUD and charts.

	You do not need to know how to script to change anything here. Pick a color
	with the Studio color picker, read off its Red, Green and Blue numbers, and
	type them in. Every value is 0 to 255.

	The main menu's and the HUD's own colors, fonts and sizes are not here.
	They live in ReplicatedStorage > Design, where the Style Editor changes
	them and both screens follow as you edit. Difficulty colors live in
	Config > Towers, next to the difficulty they belong to, and rarity colors
	in Config > Economy.
]=]

const ConfigTypes = require("@Shared/ConfigTypes")

const Visuals: ConfigTypes.Visuals = {
	-- Tower buttons inside the Completions menu.
	completions = {
		beaten = Color3.fromRGB(38, 78, 50),
		-- Beaten in All Jumps only. The hub's tower strips use it too.
		allJumpsBeaten = Color3.fromRGB(245, 205, 48),
		-- A tower you have not beaten yet, and the progress bars.
		notBeaten = Color3.fromRGB(60, 207, 110),
		-- How fast the rainbow cycles once a progress bar hits 100%, here
		-- and in the hub. Higher is faster. 0 stops it on one color.
		rainbowSpeed = 0.2,
	},

	-- The colour a tower's signs change to once a player beats it. A sign is an
	-- ObjectValue named Sign in the tower, pointing at anything with a colour:
	-- a part, a model, a Highlight, a light, a text label and so on. Give the
	-- ObjectValue a BeatenColor or AllJumpsColor attribute to use its own colour.
	towerSigns = {
		beaten = Color3.fromRGB(44, 101, 29),
		allJumpsBeaten = Color3.fromRGB(245, 205, 48),
	},

	-- The tower list shown during a tower rush.
	towerRush = {
		current = Color3.fromRGB(129, 155, 205),
		done = Color3.fromRGB(98, 136, 120),
		upcoming = Color3.fromRGB(87, 100, 129),
	},

	-- The floating block an All Jumps checkpoint leaves behind. Its size is in
	-- Config > Project, beside the rest of the All Jumps settings. Each player
	-- picks how see-through it is, starting from
	-- Config > Settings.checkpointTransparency.
	allJumpsMarker = {
		color = Color3.fromRGB(255, 255, 255),
		material = Enum.Material.Neon,
	},

	-- How long the kit's own animations take, in seconds. Smaller is snappier.
	timing = {
		loadingScreenFade = 1,
		-- Between one step of a loading screen's dots and the next, on every
		-- loading screen. 0 shows all three, still.
		loadingDots = 0.4,
		menuOpen = 0.16,
		menuClose = 0.12,
		-- How long a notification stays up before it starts fading, and how
		-- long the fade itself takes.
		notification = 5,
		notificationFade = 0.35,
		-- Hide UI: the fade in and out, and how long a faded element stays
		-- shown after the pointer leaves it, or after a tap on a phone.
		hideUIFadeIn = 0.15,
		hideUIFadeOut = 0.4,
		hideUILinger = 0.6,
		hideUITapLinger = 3,
		-- How long the FPS keys' "FPS Cap" notice stays up.
		fpsCapNotice = 2,
	},

	-- How hard the Audio Visualiser setting shakes the camera, per option the
	-- player can pick. Smaller numbers shake harder.
	audioVisualizerStrength = {
		Low = 300,
		Medium = 200,
		High = 120,
		["OMG Why"] = 40,
		AAAAA = 15,
	},

	-- The Flip Indication copy that shows where a corner flip lands, and the
	-- facing cone on its head, which takes the edge colour.
	flipIndication = {
		body = Color3.new(0, 0, 0),
		edges = Color3.new(1, 1, 1),
	},

	-- Grow the menu and the HUD on a screen bigger than 1080p, so a 1440p or 4K
	-- monitor shows them the size a 1080p one does, up to twice as big. Each
	-- player's UI Scale setting still applies on top. false, or leaving it out,
	-- keeps them at the size they are built at on every screen.
	screenScaling = true,

	-- Where the cosmetics menu's preview camera sits: studs behind the rig,
	-- and above it.
	cosmeticPreview = {
		distance = 11,
		height = 4,
	},

	-- The Edit UI Layout screen's backdrop, guides and outlines, which are drawn
	-- in code. Its buttons are the authored HUD > EditLayoutBar.
	layoutEditor = {
		background = Color3.fromRGB(24, 26, 30),
		guide = Color3.fromRGB(255, 205, 90),
		outline = Color3.fromRGB(130, 180, 255),
	},
}

return Visuals
