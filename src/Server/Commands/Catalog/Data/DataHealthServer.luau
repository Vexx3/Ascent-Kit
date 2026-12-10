const Scribe = require("@Packages/scribe")

const function round(value: number, places: number?): number
	const factor = 10 ^ (places or 2)
	return math.round(value * factor) / factor
end

const function timings(lines: { string }): ()
	const metrics = Scribe.GetMetrics()
	const percentiles = Scribe.GetPercentiles()

	const names: { string } = {}
	for name in percentiles do
		table.insert(names, name)
	end
	if #names == 0 then
		table.insert(lines, "Timings: nothing measured yet.")
		return
	end
	table.sort(names)

	table.insert(lines, "Timings (P50 / P90 / P99):")
	for _, name in names do
		const band = percentiles[name]
		const summary = metrics[name]
		const count = if type(summary) == "table" then summary.Count else 0
		table.insert(
			lines,
			`  {name}: {round(band.P50)} / {round(band.P90)} / {round(band.P99)}  ({count} samples)`
		)
	end
end

const function counters(lines: { string }): ()
	const metrics = Scribe.GetMetrics()
	const names: { string } = {}
	for name, value in metrics do
		if type(value) == "number" and value ~= 0 then
			table.insert(names, name)
		end
	end
	if #names == 0 then
		return
	end
	table.sort(names)

	table.insert(lines, "Counters:")
	for _, name in names do
		table.insert(lines, `  {name}: {metrics[name]}`)
	end
end

const function budget(lines: { string }): ()
	const snapshot = Scribe.GetBudgetSnapshot()
	if not snapshot.Available then
		table.insert(
			lines,
			`DataStore budget: unavailable ({snapshot.Reason or "no reason given"})`
		)
		return
	end

	const names: { string } = {}
	for name in snapshot.Budgets do
		table.insert(names, name)
	end
	table.sort(names)

	const parts: { string } = {}
	for _, name in names do
		table.insert(parts, `{name} {round(snapshot.Budgets[name], 0)}`)
	end
	table.insert(lines, `DataStore budget: {table.concat(parts, ", ")}`)
end

const function problems(lines: { string }, limit: number): ()
	const recent = Scribe.GetRecentLogs({ Level = "Error", Limit = limit })
	if #recent == 0 then
		table.insert(lines, "No errors in the log.")
		return
	end
	table.insert(lines, `Last {#recent} error(s), oldest first:`)
	for _, entry in recent do
		table.insert(lines, `  [{entry.Category}/{entry.Code}] {entry.Message}`)
	end
end

const function run(_: unknown, problemCount: number): string
	const lines = { `Scribe {Scribe.Version} reports the data service {Scribe.GetStatus()}.` }
	timings(lines)
	counters(lines)
	budget(lines)
	problems(lines, math.clamp(problemCount, 1, 25))
	return table.concat(lines, "\n")
end

return run
