const BlinkServer = require("@ServerNetwork/BlinkServer")
const Difficulty = require("@Shared/Towers/Difficulty")

const function run(
	_: unknown,
	player: Player,
	acronym: string,
	runTime: number,
	globalStyle: boolean
): string
	if runTime < 0 or runTime > 864_000 then
		return "Time must be between 0 and 864,000 seconds."
	end
	const tower = Difficulty.getTower(acronym)
	if tower == nil then
		return `{acronym} is not in Config > Towers.`
	end

	const difficulty = Difficulty.getInfo(Difficulty.getName(tower.difficulty))
	BlinkServer.GameWinAnnouncement.FireAll({
		playerName = player.Name,
		endingName = tower.name,
		time = runTime,
		boostsUsed = {},
		allJumps = false,
		color = difficulty.color,
		fancyFont = difficulty.fancyFont,
		global = globalStyle,
	})
	return `Previewed a win announcement for {player.Name}; no rewards were awarded.`
end

return run
