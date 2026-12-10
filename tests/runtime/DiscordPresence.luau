const Support = require("./Support")

type Presence = {
	details: string,
	state: string,
	timeStart: number,
	largeImage: { hoverText: string },
	smallImage: { assetId: number?, hoverText: string?, clear: boolean },
}

const function fixture(enabled: boolean)
	const messages: { Presence } = {}
	const attributes: { [string]: unknown } = {}
	const listeners: { [string]: (() -> ())? } = {}
	const player = {
		GetAttribute = function(_, attribute: string): unknown
			return attributes[attribute]
		end,
		GetAttributeChangedSignal = function(_, attribute: string)
			return {
				Connect = function(_, callback: () -> ())
					listeners[attribute] = callback
				end,
			}
		end,
	}
	const PlayerAttributes = Support.load(
		"src/Shared/PlayerAttributes.luau",
		{ ["@Shared/Towers/TowerTypes"] = {} },
		{}
	)
	local now = 0
	local due = 0
	local queued: (() -> ())? = nil
	const controller = Support.load("src/Client/DiscordPresence.luau", {
		["@Packages/bloxstraprpc"] = {
			SetRichPresence = function(payload: Presence)
				table.insert(messages, payload)
			end,
		},
		["@Config/Project"] = { discordPresence = { enabled = enabled, name = "Ascent" } },
		["@Config/Messages"] = Support.messages,
		["@Config/Towers"] = { rushes = { ETR = { towers = { "ETV5", "ETV6", "ToFH" } } } },
		["@Shared/ConfigTypes"] = {},
		["@Shared/Formatting"] = Support.formatting,
		["@Shared/Teleport/Areas"] = {
			list = function()
				return { { placeId = 123, name = "Ring 1: Limbo" } }
			end,
		},
		["@Shared/PlayerAttributes"] = PlayerAttributes,
		["@Shared/Towers/Difficulty"] = {
			getTower = function(acronym: string)
				return if acronym == "ETV6"
					then { name = "Example Tower V6", difficulty = 7.88 }
					else { name = string.rep("🗻", 40), difficulty = 1 }
			end,
			getName = function(value: number): string
				return if value >= 7 then "Remorseless" else "Easy"
			end,
			getInfo = function(name: string)
				return if name == "Remorseless"
					then { image = "rbxassetid://116331833567780" }
					else {}
			end,
			getPlainText = function(value: number): string
				return if value >= 7 then "High-Peak Remorseless [7.88]" else "Baseline Easy [1.00]"
			end,
		},
	}, {}, {
		game = {
			PlaceId = 123,
			GetService = function(_, name: string)
				assert(name == "Players", "unexpected Discord presence service")
				return { LocalPlayer = player }
			end,
		},
		os = {
			clock = function(): number
				return now
			end,
			time = function(): number
				return 1000000
			end,
		},
		task = {
			delay = function(seconds: number, callback: () -> ())
				assert(queued == nil, "a burst must queue only one update")
				due = now + seconds
				queued = callback
			end,
		},
	})
	return {
		start = controller.startAsync,
		messages = messages,
		set = function(attribute: string, value: unknown)
			attributes[attribute] = value
			assert(listeners[attribute], "expected the presence to observe this attribute")()
		end,
		flush = function(): number
			const callback = assert(queued, "expected a scheduled presence update")
			queued = nil
			const delay = due - now
			now = due
			callback()
			return delay
		end,
	}
end

const hub = fixture(true)
hub.start("RingSelect")
assert(
	hub.messages[1].state == "Ring Select" and hub.messages[1].smallImage.clear,
	"Ring Select clears a previous tower icon"
)
assert(
	hub.messages[1].details == "Ascent" and hub.messages[1].timeStart == 1000000,
	"the configured title and place timestamp reach the launcher"
)

const disabled = fixture(false)
disabled.start("Area")
assert(#disabled.messages == 0, "the project can disable Discord presence")

const area = fixture(true)
area.start("Area")
area.start("Area")
assert(
	#area.messages == 1 and area.messages[1].state == "Ring 1: Limbo",
	"the lobby uses the configured Area name"
)

area.set("CurrentTower", "ETV6")
area.set("RunMode", "Practice")
assert(#area.messages == 1, "tower conditions are coalesced before sending")
assert(area.flush() >= 1, "consecutive SDK updates stay at least one second apart")
const practice = area.messages[2]
assert(practice.state == "Playing Example Tower V6 [Practice]", "the tower and mode are visible")
assert(practice.largeImage.hoverText == "Ring 1: Limbo", "the large image keeps the Area name")
assert(
	practice.smallImage.assetId == 116331833567780
		and practice.smallImage.hoverText == "High-Peak Remorseless [7.88]"
		and not practice.smallImage.clear,
	"a run shows its own difficulty icon and rating"
)

area.set("RunMode", "AllJumps")
area.set("CurrentTowerRush", "ETR")
area.set("CurrentTowerRushIndex", 2)
area.flush()
assert(
	area.messages[3].state == "Playing Example Tower V6 [All Jumps] [Tower Rush: 2/3]",
	"a rush shows the current tower, mode, and progress"
)
area.set("CurrentTowerRushIndex", 2)
area.flush()
assert(#area.messages == 3, "unchanged presence sends no additional RPC message")

area.set("CurrentTower", "ETV5")
area.set("CurrentTowerRushIndex", 3)
area.flush()
const long = area.messages[4]
assert(
	#long.state <= 128 and utf8.len(long.state) ~= nil,
	"a long tower name fits without broken UTF-8"
)
assert(
	string.find(long.state, "[Tower Rush: 3/3]", 1, true) and long.smallImage.clear,
	"progress stays visible when no difficulty image is configured"
)

area.set("CurrentTower", nil)
area.set("CurrentTowerRush", nil)
area.flush()
assert(
	area.messages[5].state == "Ring 1: Limbo" and area.messages[5].smallImage.clear,
	"leaving a run restores the lobby presence"
)

print(
	"PASS Discord presence: Ring Select, Area names, modes, difficulties, rush progress, and paced updates"
)

return nil
