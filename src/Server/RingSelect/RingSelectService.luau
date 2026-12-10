const Players = game:GetService("Players")

const AreaBadges = require("@Server/Teleport/AreaBadges")
const Friends = require("@Server/Teleport/Friends")
const PersonalServersService = require("@Server/Teleport/PersonalServers/PersonalServersService")
const SettingsService = require("@Server/Settings/SettingsService")
const TeleportService = require("@Server/Teleport/TeleportService")

const RingSelectService = {}

local started = false

const function warnAboutPlaceSettings(): ()
	if Players.MaxPlayers ~= 1 then
		warn(
			`Ring Select: this place holds {Players.MaxPlayers} players. Set its server size to 1 on the Creator Dashboard -- the hub is one player's own.`
		)
	end
	if Players.CharacterAutoLoads then
		warn(
			"Ring Select: this place still spawns characters. Untick CharacterAutoLoads on the Players service -- the screen binds WASD, so a character walks about under it."
		)
	end
end

function RingSelectService.start(): ()
	if started then
		return
	end
	started = true

	warnAboutPlaceSettings()

	-- Before anything reads a lock: a badge requirement is answered from an
	-- attribute this publishes, and an unpublished one reads as unowned.
	AreaBadges.start()
	SettingsService.start()
	TeleportService.start()
	Friends.start()
	PersonalServersService.start()
end

return RingSelectService
