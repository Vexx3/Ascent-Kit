const SessionStore = require("@Server/Accounts/SessionStore")

const function run(_: unknown, targets: { Player }): string
	const lines: { string } = {}
	for _, player in targets do
		const session = SessionStore.get(player)
		if session == nil then
			table.insert(lines, `{player.Name}: no active kit session`)
		else
			const towerName = if session.currentTower == "" then "hub" else session.currentTower
			const rushName = if session.currentTowerRush == ""
				then "none"
				else session.currentTowerRush
			table.insert(
				lines,
				`{player.Name}: tower={towerName}, mode={session.mode}, timer={string.format(
					"%.3f",
					session.towerTimer
				)}, checkpoint={session.currentCheckpoint}, rush={rushName}, loading={session.isLoadingTower}`
			)
		end
	end
	return table.concat(lines, "\n")
end

return run
