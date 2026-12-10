const Players = game:GetService("Players")
const Workspace = game:GetService("Workspace")

const KitVersion = require("@Shared/KitVersion")
const ProjectConfig = require("@Config/Project")

const function run(): string
	const server = if game.JobId == "" then "Studio" else game.JobId
	return `Ascent {KitVersion.version} ({KitVersion.channel}), Config version `
		.. `{ProjectConfig.configVersion} of {KitVersion.config}, place {game.PlaceId}, `
		.. `server {server}, players {#Players:GetPlayers()}/{Players.MaxPlayers}, `
		.. `up {math.floor(Workspace.DistributedGameTime / 60)} min`
end

return run
