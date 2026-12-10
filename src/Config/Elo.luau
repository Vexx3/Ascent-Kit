--[=[
	Player Elo: what beating a tower is worth, and what the number is called.
	It only goes up -- dying, leaving or failing never cost any -- and beating
	a tower twice adds nothing. One number covers both modes.

	Publish the same settings to every place and restart running servers when
	you change the balance, or servers will disagree about a tower's worth.
]=]

const ConfigTypes = require("@Shared/ConfigTypes")

const Elo: ConfigTypes.Elo = {
	-- Elo as a whole. Off, no win is worth any, and its Leaderboards tab,
	-- Completions stat, player list stat, chat rank and Modifiers chips go. An Area or goal
	-- badge that needs Elo stops asking for it, and a goal badge that needs
	-- only Elo is never given. What players earned stays in their save, and
	-- comes back if you turn it on again.
	enabled = false,

	points = {
		-- What a tower on the first difficulty is worth.
		scale = 10,

		-- The multiplier per difficulty tier, and the setting that decides what
		-- Elo rewards. At 1.8 one Catastrophic is worth 357 Easy towers:
		--
		--   Easy 10  Challenging 105  Insane 612  Catastrophic 3,570
		--
		-- Raise it to make only the hardest towers matter, lower it toward 1 to
		-- reward beating a lot. Below 1 is refused.
		difficultyGrowth = 1.8,

		-- Towers count hardest first, and each counts for this much of the one
		-- before it: at 0.95 the second hardest is worth 95%, the third 90%.
		-- Beating more always adds, but never past 20 times your hardest, so
		-- a pile of easy towers can't outrank someone a few tiers above:
		--
		--   200 Challenging  2,099   (20,995 as a plain sum)
		--   1 Catastrophic   3,570
		--
		-- 1 makes Elo a plain sum of every tower; 0 counts only the hardest.
		falloff = 0.95,
	},

	-- The Elo on the in-experience player list. The global board is separate
	-- and always on, declared in Shared > Accounts > AccountData.
	leaderstat = {
		enabled = false,
		name = "Elo",
	},

	--[=[
		Each mode's share of the one Elo. All Jumps ships at a quarter, the
		easier way through the same tower. A tower beaten in both modes is worth
		the better of the two, never the sum. `multiplier = 0` or
		`enabled = false` turns a mode off.
	]=]
	normal = {
		enabled = true,
		multiplier = 1,
		countRushClears = true,
	},

	allJumps = {
		enabled = true,
		multiplier = 0.25,
		countRushClears = true,
	},
}

return Elo
