const SessionStore = require("@Server/Accounts/SessionStore")
const TowerRush = require("@Server/Towers/TowerRush")

const function run(_: unknown, targets: { Player }, rushName: string): string
	local started = 0
	for _, player in targets do
		const session = SessionStore.get(player)
		if session ~= nil and TowerRush.loadTowerRushAsync(session, rushName) then
			started += 1
		end
	end
	return `Started {rushName} for {started} of {#targets} player(s).`
end

return run
