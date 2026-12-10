const BlinkClient = require("@SharedNetwork/BlinkClient")

const TicketCooldowns = {}

const endsAt: { [string]: number? } = {}
local started = false

function TicketCooldowns.start(): ()
	if started then
		return
	end
	started = true

	BlinkClient.TicketCooldowns.On(function(remaining)
		const now = os.clock()
		for acronym, seconds in remaining do
			endsAt[acronym] = if seconds > 0 then now + seconds else nil
		end
	end)
end

function TicketCooldowns.remaining(acronym: string): number
	return if const ends = endsAt[acronym] then math.max(0, ends - os.clock()) else 0
end

return TicketCooldowns
