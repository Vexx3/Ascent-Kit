const Players = game:GetService("Players")

const BlinkServer = require("@ServerNetwork/BlinkServer")
const Difficulty = require("@Shared/Towers/Difficulty")
const Formatting = require("@Shared/Formatting")
const MessagesConfig = require("@Config/Messages")
const Time = require("@Shared/Towers/Time")

const PersonalBests = {}

function PersonalBests.report(
	player: Player,
	name: string,
	allJumps: boolean,
	previous: number,
	best: number
): boolean
	const setBest = best > 0 and best ~= previous
	const messages = MessagesConfig.personalBests
	if
		not setBest
		or previous == 0
		or messages == nil
		or messages.newBest == ""
		or player.Parent ~= Players
	then
		return setBest
	end

	const color = Difficulty.getTowerColors(name):ToHex()
	local run = `<font color="#{color}">{name}</font>`
	if allJumps then
		run = Formatting.fill(messages.allJumps, { Run = run })
	end
	BlinkServer.ClientNotification.Fire(
		player,
		Formatting.fill(messages.newBest, {
			Run = run,
			Time = Time.formatTimer(best),
			Saved = Time.formatTimer(previous - best),
		}),
		nil,
		"Award"
	)
	return setBest
end

return PersonalBests
