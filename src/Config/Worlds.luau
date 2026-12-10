--[=[
	The map of your game: every World, every Area, and the place each one is.
	An Area is one published place -- a Ring, a Zone, whatever you call yours
	-- and towers name the Area they stand in, in Config > Towers.

	Everything below Ring 1 is an example of an unlock rule. Enter your own
	Place IDs before testing teleports.

	https://kiels.dev/Ascent/guide/worlds-personal-servers
]=]

const ConfigTypes = require("@Shared/ConfigTypes")

-- The ring select screen. Players join here, and Return to Hub comes back here.
const HUB_PLACE_ID = 0
const RING_1_PLACE_ID = 0

-- Example Areas share Ring 1's Place ID until you give them their own.
const UNPUBLISHED = RING_1_PLACE_ID

const Worlds: ConfigTypes.Worlds = {
	hubPlaceId = HUB_PLACE_ID,

	personalServers = {
		-- Personal servers as a whole. Off, nobody can make or join one, and
		-- their buttons go from the Teleport menu and the hub.
		enabled = true,
		-- How many characters a join code has.
		codeLength = 16,
		-- Seconds a personal server stays open after its owner leaves, so a
		-- disconnect does not throw their friends out.
		ownerLeaveGracePeriod = 10 * 60,
		-- Every player may open personal servers, with no game pass to buy.
		-- Off, they need the PersonalServers pass in Config > GamePasses.
		free = false,
		-- Lag free personal servers: the owner types the acronyms of the towers
		-- they want, and the server has only those, for everyone in it. Every
		-- other tower and its portal is taken out, so the place runs lighter.
		-- The words are the `lagFree` group in Config > Messages.
		lagFree = true,
	},

	-- Worlds and their Areas are lists rather than tables of names, so the
	-- order you write them in is the order players see on the Teleport menu,
	-- the ring select screen and the Completions chart.
	--
	-- `extended = true` on an Area marks an event place, or one that has
	-- closed: its towers leave the normal Completions count and the hub's
	-- totals, and show under the Extended Completions setting instead.
	worlds = {
		{
			id = "World1",
			name = "World 1 (Rings)",
			areas = {
				-- The one real Area: every tower the kit ships stands here.
				{
					id = "Ring1",
					name = "Ring 1: Limbo",
					emblem = "rbxassetid://110375453605989",
					placeId = RING_1_PLACE_ID,
				},

				--[=[
					EXAMPLE. A subrealm, which `sub = true` draws under the Area
					written above it -- list order is what puts it there.

					One completion is the gentlest rule there is: a count, with
					no difficulty attached.
				]=]
				{
					id = "Ring1Sub",
					name = "Ring 1.5: The Landing",
					placeId = UNPUBLISHED,
					sub = true,
					requirements = {
						towerCompletions = 1,
					},
				},

				--[=[
					EXAMPLE. A count and a tier together. Both have to be met.

					A difficulty counts that tier **or harder**, so `Medium = 1`
					is satisfied by an Insane tower. That is the rule people
					misread: it is not "one tower rated exactly Medium".
				]=]
				{
					id = "Ring2",
					name = "Ring 2: Desire",
					placeId = UNPUBLISHED,
					requirements = {
						towerCompletions = 6,
						difficulties = { Medium = 1 },
					},
				},

				--[=[
					EXAMPLE. Two tiers at once, which is how you ask for depth
					rather than breadth -- two hard clears open this, fifteen
					easy ones do not.

					Tier names come from `difficulties` in Config > Towers. A
					name that is not one of those is reported in the Output
					window when the server starts, and keeps the Area closed
					until it is fixed.
				]=]
				{
					id = "Ring2Sub",
					name = "Ring 2.5: The Spire",
					placeId = UNPUBLISHED,
					sub = true,
					requirements = {
						difficulties = { Remorseless = 2, Insane = 1 },
					},
				},

				--[=[
					EXAMPLE. A named tower, for a gate that is about one climb
					rather than a quantity of them.

					Acronyms are the keys in Config > Towers. One that is not
					there is reported in the Output window when the server
					starts; the Area stays locked until it is fixed.
				]=]
				{
					id = "Ring3",
					name = "Ring 3: Resolve",
					placeId = UNPUBLISHED,
					requirements = {
						requiredTowers = { "ToDNE" },
						towerCompletions = 12,
					},
				},
			},
		},

		--[=[
			EXAMPLE. A second World, which is a second tab on the Teleport menu
			and what `Q` and `E` move between on the ring select screen.

			It has no towers of its own, which is the trap `scope` exists for:
			counts are per-World by default, so a rule here that does not say
			`scope = "All"` can never be met.
		]=]
		{
			id = "World2",
			name = "World 2 (Zones)",
			areas = {
				--[=[
					EXAMPLE. The same count as Ring 2's, but read across the
					whole game instead of this World.
				]=]
				{
					id = "Zone1",
					name = "Zone 1: The Approach",
					placeId = UNPUBLISHED,
					requirements = {
						towerCompletions = 10,
						scope = "All",
					},
				},

				--[=[
					EXAMPLE. An Elo, which is one number for everything the
					player has ever beaten, in either mode. It ignores `scope`
					because it already counts the whole game.

					On the kit's own tower list 500 is roughly the first seven
					towers, and beating all seventeen comes to about 14,400 --
					so pick yours against your own catalogue rather than these.

					Elo ships off, so the Elo line is commented out and seven
					towers stand in for it. Turn Elo on in Config > Elo first.
				]=]
				{
					id = "Zone1Sub",
					name = "Zone 1.5: The Overlook",
					placeId = UNPUBLISHED,
					sub = true,
					requirements = {
						-- elo = 500,
						towerCompletions = 7,
						scope = "All",
					},
				},

				--[=[
					EXAMPLE. Every rule at once, for a final Area.

					They are all required, and they are checked badges first,
					then completions, then Elo -- so the reason a player is
					shown is the first one they fail.

					A badge rule is left commented because a badge ID that does
					not exist reads as unowned, which would lock this Area with
					no way to open it. Uncomment it with a real ID from your own
					experience. `name` is only for the refusal message: an ID
					alone is a number nobody can act on.
				]=]
				{
					id = "Zone2",
					name = "Zone 2: The Gauntlet",
					placeId = UNPUBLISHED,
					requirements = {
						-- requiredBadges = {
						-- 	{ id = 0000000000, name = "Ring 3 Completionist" },
						-- },
						requiredTowers = { "ToDA", "ToTM" },
						towerCompletions = 15,
						difficulties = { Extreme = 2 },
						-- With Elo on in Config > Elo:
						-- elo = 6500,
						scope = "All",
					},
				},
			},
		},
	},
}

return Worlds
