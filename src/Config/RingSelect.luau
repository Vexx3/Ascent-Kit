--[=[
	The ring select screen, which is the whole of the hub: the place players
	join first. It draws Config > Worlds and is a menu and nothing else. Which
	place is the hub is decided by which file it was made from, never here.

	https://kiels.dev/Ascent/guide/ring-select
]=]

const ConfigTypes = require("@Shared/ConfigTypes")

const RingSelect: ConfigTypes.RingSelect = {
	-- Named as `Enum.KeyCode` spells them. More than one key can drive the same
	-- action; an empty list unbinds it.
	keys = {
		worldBack = { "Q" },
		worldForward = { "E" },
		areaBack = { "Left", "A" },
		areaForward = { "Right", "D" },
		selectMain = { "Up", "W" },
		selectSub = { "Down", "S" },
		-- Both Enters, since a player who reaches for one means the other.
		play = { "Return", "KeypadEnter" },
	},

	-- Where a new player starts on the Detailed Progress Meter setting: the
	-- single bar, or one bar per tower. Each player's own choice is saved once
	-- they flip it in the screen's Settings.
	detailedProgress = true,

	-- Which progress view the screen shows. "Choice" lets each player pick
	-- with the Detailed Progress Meter switch, starting on detailedProgress.
	-- "Simple" always shows the single bar and "Detailed" one bar per tower;
	-- both hide the switch.
	progressMeter = "Choice",

	-- Whether what a player picks in the screen's Settings is saved. Off, the
	-- Detailed Progress Meter starts on detailedProgress every visit, Music
	-- Volume starts where the tower places left it, and nothing picked here is
	-- written to the player's data.
	saveSettings = true,

	-- Each tower's bar is its difficulty's colour, with a strip under it in
	-- beatenColor or notBeatenColor. Only a normal win counts; a tower beaten in
	-- All Jumps alone is drawn in Config > Visuals.completions.allJumpsBeaten.
	-- Once every tower in the Area is beaten, the strips cycle through the
	-- rainbow. Everything else on the
	-- screen, the picked Area included, is drawn by ReplicatedStorage > Design.
	beatenColor = Color3.fromRGB(87, 204, 106),
	notBeatenColor = Color3.fromRGB(214, 74, 74),

	-- The outline on a tower in the ring while its bar is hovered.
	hoverColor = Color3.new(1, 1, 1),

	-- Each Area's camera shot lives at
	-- Workspace > Rings > <the Area's id> > Camera, so building a new ring is
	-- one folder named after the id you already wrote in Config > Worlds.
	cameraFolder = "Rings",
	cameraPartName = "Camera",
	cameraTween = TweenInfo.new(0.7, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),

	-- Two Worlds are two different sets, so the camera cuts rather than flies,
	-- and the cut happens behind a black screen. Set both to 0 for a hard cut
	-- with no fade at all.
	worldFade = 0.25,
	worldHold = 0.15,

	-- The picked ring is scrolled to the top of the list.
	scrollTween = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),

	-- Shown while a player's saved data loads. The words and the tips are in
	-- Config > Messages, under ringSelect.
	loadingScreen = {
		minimumTime = 0,
		tipInterval = 5,
	},
}

return RingSelect
