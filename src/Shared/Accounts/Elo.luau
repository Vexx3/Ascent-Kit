type Points = {
	scale: number,
	difficultyGrowth: number,
	falloff: number?,
}

type Leaderstat = {
	enabled: boolean,
	name: string,
}

export type ModeConfig = {
	enabled: boolean,
	multiplier: number,
	countRushClears: boolean,
}

export type Config = {
	enabled: boolean?,
	points: Points,
	leaderstat: Leaderstat,
	normal: ModeConfig,
	allJumps: ModeConfig,
}

export type Score = {
	score: number,
	excluded: { string },
}

const MAX_EXACT = 2 ^ 53

const Elo = {}

function Elo.pointsFor(difficulty: number, points: Points): number
	return points.scale * points.difficultyGrowth ^ (difficulty - 1)
end

function Elo.calculate(
	weights: { [string]: number },
	catalog: { [string]: { difficulty: number } },
	difficultyCount: number,
	points: Points
): Score
	const excluded: { string } = {}
	const values: { number } = {}

	for towerId, weight in weights do
		const tower = catalog[towerId]
		const difficulty = if tower ~= nil then tower.difficulty else nil
		if
			type(difficulty) ~= "number"
			or not math.isfinite(difficulty)
			or difficulty < 1
			or difficulty >= difficultyCount + 1
		then
			table.insert(excluded, towerId)
			continue
		end

		table.insert(values, Elo.pointsFor(difficulty, points) * weight)
	end

	table.sort(values, function(left: number, right: number): boolean
		return left > right
	end)
	const falloff = points.falloff or 1
	local total = 0
	local share = 1
	for _, value in values do
		total += value * share
		share *= falloff
	end

	table.sort(excluded)
	return { score = math.round(total), excluded = excluded }
end

function Elo.validate(config: Config, difficultyCount: number): ()
	const points = config.points
	assert(
		math.isfinite(points.scale) and points.scale > 0,
		"Config > Elo.points.scale must be finite and positive"
	)
	assert(
		math.isfinite(points.difficultyGrowth) and points.difficultyGrowth >= 1,
		"Config > Elo.points.difficultyGrowth must be finite and at least 1, or a harder tower would be worth less than an easier one"
	)
	const falloff = points.falloff
	assert(
		falloff == nil or (falloff >= 0 and falloff <= 1),
		"Config > Elo.points.falloff must be from 0 to 1, or beating another tower could lower an Elo"
	)

	const heaviest = Elo.pointsFor(difficultyCount + 1, points)
	for _, mode in { config.normal, config.allJumps } do
		assert(
			type(mode.enabled) == "boolean" and type(mode.countRushClears) == "boolean",
			"Config > Elo mode enabled and countRushClears must be booleans"
		)
		assert(
			math.isfinite(mode.multiplier) and mode.multiplier >= 0,
			"Config > Elo mode multiplier must be finite and nonnegative"
		)
		assert(
			math.isfinite(heaviest * mode.multiplier) and heaviest * mode.multiplier < MAX_EXACT,
			"Config > Elo points grow past the range an Elo can be stored in exactly; lower scale or difficultyGrowth"
		)
	end
end

return Elo
