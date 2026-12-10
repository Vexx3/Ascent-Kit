const Time = {}

function Time.formatTimer(seconds: number): string
	-- Whole hundredths first: 1.9 % 1 * 100 is 89.999..., which showed 0:01.89.
	-- The nudge stays far below a hundredth, so a run never reads as faster.
	const hundredths = math.floor(math.max(seconds, 0) * 100 + 1e-6)
	const minutes = hundredths // 6000
	const displaySeconds = hundredths // 100 % 60

	return string.format("%d:%02d.%02d", minutes, displaySeconds, hundredths % 100)
end

function Time.formatTimeSyntax(text: string): string
	return (
		string.gsub(text, "{Time:(%d+%.?%d*)}", function(rawSeconds: string): string
			return Time.formatTimer(tonumber(rawSeconds) or 0)
		end)
	)
end

function Time.formatDuration(seconds: number, withDays: boolean?): string
	const whole = math.floor(math.max(seconds, 0))
	const days = if withDays then whole // 86400 else 0
	const hours = (whole - days * 86400) // 3600
	const minutes = whole // 60 % 60

	const parts = {}
	if days > 0 then
		table.insert(parts, `{days}d`)
	end
	if hours > 0 or days > 0 then
		table.insert(parts, `{hours}h`)
	end
	if minutes > 0 or hours > 0 or days > 0 then
		table.insert(parts, `{minutes}m`)
	end
	table.insert(parts, `{whole % 60}s`)

	return table.concat(parts, " ")
end

return Time
