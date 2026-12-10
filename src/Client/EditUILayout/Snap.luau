const Snap = {}

export type Rect = { position: Vector2, size: Vector2 }

const THRESHOLD = 10

type Candidate = { at: number, guide: number }

const function candidatesFor(
	size: number,
	screen: number,
	margin: number,
	others: { { low: number, size: number } }
): { Candidate }
	const list: { Candidate } = {}

	table.insert(list, { at = margin, guide = margin })
	table.insert(list, { at = screen - margin - size, guide = screen - margin })
	table.insert(list, { at = (screen - size) / 2, guide = screen / 2 })

	for _, other in others do
		table.insert(list, { at = other.low, guide = other.low })
		table.insert(list, { at = other.low + other.size - size, guide = other.low + other.size })
		table.insert(
			list,
			{ at = other.low + (other.size - size) / 2, guide = other.low + other.size / 2 }
		)
	end

	return list
end

const function nearest(value: number, list: { Candidate }, threshold: number): Candidate?
	local best: Candidate? = nil
	local bestDistance = 0

	for _, candidate in list do
		const distance = math.abs(candidate.at - value)
		if distance <= threshold and (best == nil or distance < bestDistance) then
			bestDistance = distance
			best = candidate
		end
	end

	return best
end

function Snap.resolve(
	rect: Rect,
	others: { Rect },
	screen: Vector2,
	margin: number
): (Vector2, number?, number?)
	const acrossOthers: { { low: number, size: number } } = {}
	const downOthers: { { low: number, size: number } } = {}
	for _, other in others do
		table.insert(acrossOthers, { low = other.position.X, size = other.size.X })
		table.insert(downOthers, { low = other.position.Y, size = other.size.Y })
	end

	const across = nearest(
		rect.position.X,
		candidatesFor(rect.size.X, screen.X, margin, acrossOthers),
		THRESHOLD
	)
	const down = nearest(
		rect.position.Y,
		candidatesFor(rect.size.Y, screen.Y, margin, downOthers),
		THRESHOLD
	)

	return Vector2.new(
		if across ~= nil then across.at else rect.position.X,
		if down ~= nil then down.at else rect.position.Y
	),
		if across ~= nil then across.guide else nil,
		if down ~= nil then down.guide else nil
end

return Snap
