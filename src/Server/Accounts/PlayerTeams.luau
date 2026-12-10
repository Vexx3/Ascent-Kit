const Teams = game:GetService("Teams")

const ProjectConfig = require("@Config/Project")

const function findTeam(name: string): Team
	const team = Teams:FindFirstChild(name)
	if team == nil or not team:IsA("Team") then
		error(
			`Config > Project.teamNames expects a Team called "{name}" under Teams, and there is not one.`
		)
	end
	return team
end

const PlayerTeams = {
	start = findTeam(ProjectConfig.teamNames.start),
	winners = findTeam(ProjectConfig.teamNames.winners),
}

return PlayerTeams
