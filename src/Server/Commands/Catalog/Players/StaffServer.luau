const Players = game:GetService("Players")

const Authorization = require("@Shared/Commands/Authorization")

const function run(): string
	const byRole: { [string]: { string } } = {}
	for _, player in Players:GetPlayers() do
		const role = Authorization.roleOfAsync(player)
		if role ~= nil then
			const names = byRole[role.name] or {}
			table.insert(names, player.Name)
			byRole[role.name] = names
		end
	end

	const roles = Authorization.roles()
	const lines: { string } = {}
	for index = #roles, 1, -1 do
		const names = byRole[roles[index].name]
		if names ~= nil then
			table.sort(names)
			table.insert(lines, `{roles[index].name}: {table.concat(names, ", ")}`)
		end
	end
	return if #lines > 0 then table.concat(lines, "\n") else "No staff in this server."
end

return run
