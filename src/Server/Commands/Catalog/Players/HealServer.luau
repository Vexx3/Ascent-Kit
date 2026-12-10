const function run(_: unknown, targets: { Player }): string
	local healed = 0
	for _, player in targets do
		const character = player.Character
		const humanoid = if character ~= nil
			then character:FindFirstChildOfClass("Humanoid")
			else nil
		if humanoid ~= nil and humanoid.Health > 0 then
			humanoid.Health = humanoid.MaxHealth
			healed += 1
		end
	end
	return `Healed {healed} of {#targets} player(s).`
end

return run
