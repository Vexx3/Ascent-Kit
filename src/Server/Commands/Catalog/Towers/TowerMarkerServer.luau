const Workspace = game:GetService("Workspace")

const Instances = require("@Shared/Instances")
const PlayerCharacter = require("@Shared/Accounts/PlayerCharacter")

const function run(_: unknown, targets: { Player }, markerName: string): string
	const marker = Instances.waitForChildAsync(Workspace, "Markers")
		:FindFirstChild(markerName, true)
	if marker == nil or not marker:IsA("BasePart") then
		return `Marker {markerName} was not found.`
	end

	for _, player in targets do
		PlayerCharacter.teleportToPartAsync(player, marker)
	end
	return `Teleported {#targets} player(s) to {markerName}.`
end

return run
