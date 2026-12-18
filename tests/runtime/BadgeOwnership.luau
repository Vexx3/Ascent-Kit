const Support = require("./Support")
const added = Support.signal()
const players = {
	PlayerAdded = added,
	PlayerRemoving = Support.signal(),
	GetPlayers = function()
		return {}
	end,
}
const flags: { [string]: boolean } = {}
const player = {
	UserId = 1,
	Parent = players,
	SetAttribute = function(_self: unknown, name: string, value: boolean)
		flags[name] = value
	end,
}
const badges = {
	GetUserBadgesAsync = function(_self: unknown, _userId: number, ids: { number })
		assert(#ids == 2, "request the configured badge IDs")
		return { { BadgeId = 42 } }
	end,
}
const service = Support.load("src/Server/Teleport/AreaBadges.luau", {
	["@Shared/Teleport/TeleportRequirements"] = {
		badgeIds = function()
			return { 42, 55 }
		end,
		badgeAttribute = function(id: number)
			return "Badge" .. tostring(id)
		end,
	},
}, { BadgeService = badges, Players = players }, {
	task = {
		spawn = function(fn: (typeof(player)) -> (), target: typeof(player))
			fn(target)
		end,
	},
})
service.start()
added:Fire(player)
assert(flags.Badge42 == true and flags.Badge55 == false, "use BadgeId from returned records")
print("PASS Area access uses badge ownership records")
return nil
