--[=[
	Modifiers: changes a player picks in the Modifiers menu before climbing a
	tower, which make it harder or easier and change what the win pays.

	Each one in `list` has:
	  key          Saved with Elo and saved runs, so never rename one.
	  name         What players read.
	  description  One line in the menu.
	  effect       Which of the kit's effects runs it, below. Leave it out for
	               one you write yourself: a LocalScript of yours listens for
	               it on Client > Events.modifierStarted.
	  settings     How strong that effect is. Each effect's own, below.
	  tickets      Multiplies what a win pays: above 1 for a harder modifier,
	               below 1 for an easier one. Leave it out for 1.
	  elo          Adds to the tower's Elo worth: 0.1 is +10%, -0.3 is -30%.
	  allJumps     false makes it Legit only.
	  badges       false means no tower, ending or All Jumps badge.
	  savedRuns    false means a run with it can't be saved.
	  counts       false means a win with it counts for nothing at all: no
	               completion, badge, tickets or Elo.

	A set multiplies its tickets together and adds its Elo, inside the limits
	below. A tower beaten with modifiers keeps the best set it was beaten with,
	so Elo only ever goes up.

	The effects and their settings:
	  Spin              degreesPerSecond
	  LowFieldOfView    fieldOfView
	  Blur              size
	  Earthquake        everyMin, everyMax (seconds between), lasts, strength
	  TunnelVision      size (how much of the screen's height stays visible)
	  NoStopping        minSpeed, grace, stillFor, damage, every
	  NoColors          (none)
	  FirstPerson       (none)
	  Darkness          brightness, contrast
	  CosmicClone       count, delay, reach, damage, hitCooldown (seconds), color
	  LowGravity        scale (of the place's gravity)
	  InvertedMovement  (none)
]=]

const ConfigTypes = require("@Shared/ConfigTypes")

const Modifiers: ConfigTypes.Modifiers = {
	-- Set to true to turn the Modifiers menu on.
	enabled = false,

	-- The least and most a set can multiply a ticket payout by...
	tickets = { min = 0, max = 3 },
	-- ...and a tower's Elo worth by.
	elo = { min = 0.25, max = 2 },

	-- The menu offers the towers and rushes a portal in this place leads to.
	-- List any here to leave them out, such as a secret tower: { "ToSS" }.
	excludedTowers = {},

	-- In the order the menu lists them.
	list = {
		{
			key = "SpinnyCamera",
			name = "Spinny Camera",
			description = "The camera never stops spinning.",
			effect = "Spin",
			settings = { degreesPerSecond = 40 },
			tickets = 1.25,
			elo = 0.1,
		},
		{
			key = "LowFOV",
			name = "Low FOV",
			description = "You see much less of the tower.",
			effect = "LowFieldOfView",
			settings = { fieldOfView = 40 },
			tickets = 1.1,
			elo = 0.05,
		},
		{
			key = "BlurryVision",
			name = "Blurry Vision",
			description = "Everything is out of focus.",
			effect = "Blur",
			settings = { size = 10 },
			tickets = 1.15,
			elo = 0.05,
		},
		{
			key = "Earthquake",
			name = "Earthquake",
			description = "Every so often the screen shakes and the camera sticks in place.",
			effect = "Earthquake",
			settings = { everyMin = 6, everyMax = 12, lasts = 2.5, strength = 1.2 },
			tickets = 1.2,
			elo = 0.1,
		},
		{
			key = "TunnelVision",
			name = "Tunnel Vision",
			description = "Only the middle of the screen can be seen.",
			effect = "TunnelVision",
			settings = { size = 0.5 },
			tickets = 1.25,
			elo = 0.1,
		},
		{
			key = "NoStopping",
			name = "No Stopping",
			description = "Keep moving. Standing still hurts.",
			effect = "NoStopping",
			settings = { minSpeed = 4, grace = 3, stillFor = 0.75, damage = 15, every = 0.5 },
			tickets = 1.5,
			elo = 0.2,
			allJumps = false,
		},
		{
			key = "NoColors",
			name = "No Colors",
			description = "Everything is grey.",
			effect = "NoColors",
			tickets = 1.05,
			elo = 0.02,
		},
		{
			key = "FirstPerson",
			name = "Locked in First Person",
			description = "The camera stays in first person.",
			effect = "FirstPerson",
			tickets = 1.2,
			elo = 0.1,
		},
		{
			key = "Darkness",
			name = "Darkness",
			description = "The tower is in constant darkness.",
			effect = "Darkness",
			settings = { brightness = -0.35, contrast = 0.1 },
			tickets = 1.15,
			elo = 0.05,
		},
		{
			key = "CosmicClone",
			name = "Cosmic Clone",
			description = "Three clones copy your every move, and hurt if they catch you.",
			effect = "CosmicClone",
			settings = {
				count = 3,
				delay = 2,
				reach = 3,
				damage = 50,
				hitCooldown = 1,
				color = Color3.fromRGB(150, 90, 255),
			},
			tickets = 1.5,
			elo = 0.2,
		},
		{
			key = "LowGravity",
			name = "Low Gravity",
			description = "Jumps go higher and fall slower. Pays less, and gives no badge.",
			effect = "LowGravity",
			settings = { scale = 0.5 },
			tickets = 0.5,
			elo = -0.3,
			badges = false,
			savedRuns = false,
		},
		{
			key = "InvertedMovement",
			name = "Inverted Movement",
			description = "Forward is backward and left is right.",
			effect = "InvertedMovement",
			tickets = 1.3,
			elo = 0.15,
		},
	},
}

return Modifiers
