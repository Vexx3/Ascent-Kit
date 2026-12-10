const Players = game:GetService("Players")

type Gate = {
	allow: (player: Player) -> boolean,
}

const allGates: { { [Player]: number } } = {}

Players.PlayerRemoving:Connect(function(player)
	for _, lastAllowedAt in allGates do
		lastAllowedAt[player] = nil
	end
end)

const Cooldown = {}

function Cooldown.every(seconds: number): Gate
	const lastAllowedAt: { [Player]: number } = {}
	table.insert(allGates, lastAllowedAt)

	const function allow(player: Player): boolean
		const now = os.clock()
		const previous = lastAllowedAt[player]
		if previous ~= nil and now - previous < seconds then
			return false
		end
		lastAllowedAt[player] = now
		return true
	end

	return { allow = allow }
end

function Cooldown.burst(count: number, seconds: number): Gate
	const tokens: { [Player]: number } = {}
	const refilledAt: { [Player]: number } = {}
	table.insert(allGates, tokens)
	table.insert(allGates, refilledAt)
	const perSecond = count / seconds

	const function allow(player: Player): boolean
		const now = os.clock()
		const previous = refilledAt[player]
		const available = if previous ~= nil
			then math.min(count, tokens[player] + (now - previous) * perSecond)
			else count
		refilledAt[player] = now
		if available < 1 then
			tokens[player] = available
			return false
		end
		tokens[player] = available - 1
		return true
	end

	return { allow = allow }
end

return Cooldown
