const KitVersion = require("@Shared/KitVersion")
const NetworkDefaults = require("@Server/NetworkDefaults")
const RingSelectService = require("@Server/RingSelect/RingSelectService")

game:SetAttribute("AscentVersion", KitVersion.version)
game:SetAttribute("AscentReleaseChannel", KitVersion.channel)
print(`Ascent {KitVersion.version} ({KitVersion.channel}), hub`)

-- The hub answers almost nothing a client can send, and what nobody answers
-- would otherwise pile up in Blink for as long as the server ran.
NetworkDefaults.start()
RingSelectService.start()
