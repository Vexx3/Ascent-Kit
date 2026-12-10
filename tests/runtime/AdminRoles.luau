const Support = require("./Support")

const Enum = Support.engine.Enum

type Authorization = typeof(require("@Shared/Commands/Authorization"))

type Ranks = { [number]: { [number]: number? }? }

type Fixture = {
	config: Support.Fakes,
	creatorType: Enum.CreatorType,
	creatorId: number,
	studio: boolean?,
	ranks: Ranks?,
}

const function load(fixture: Fixture): Authorization
	const ranks: Ranks = fixture.ranks or {}
	const services: Support.Fakes = {
		GroupService = {
			GetRolesInGroupAsync = function(_self: unknown, userId: number, groupId: number)
				const group = ranks[groupId]
				const rank = if group ~= nil then group[userId] or 0 else 0
				return { IsMember = rank > 0, Roles = { { Rank = rank } } }
			end,
		},
		RunService = {
			IsStudio = function()
				return fixture.studio == true
			end,
		},
	}
	return Support.load(
		"src/Shared/Commands/Authorization.luau",
		{
			["@Config/Admin"] = fixture.config,
			["@Shared/Accounts/GroupRanks"] = Support.groupRanks(services.GroupService),
			["@Shared/ConfigTypes"] = {},
			["@Shared/Formatting"] = Support.formatting,
			["@Config/Messages"] = Support.messages,
		},
		services,
		{
			game = {
				GetService = function(_self: unknown, name: string): unknown
					return assert(services[name], name)
				end,
				CreatorType = fixture.creatorType,
				CreatorId = fixture.creatorId,
			},
		}
	)
end

const function player(userId: number): Player
	return ({ UserId = userId, Name = `Player{userId}` } :: unknown) :: Player
end

const function roleName(Authorization: Authorization, userId: number): string
	const role = Authorization.roleOfAsync(player(userId))
	return if role ~= nil then role.name else "none"
end

const config: Support.Fakes = {
	enabled = true,
	allowStudio = true,
	activationKeys = {},
	groupId = 0,
	roles = {
		{ name = "Moderator", userIds = { 10 } },
		{ name = "Admin", userIds = { 20 }, groupRank = 200 },
		{ name = "Owner", userIds = {} },
	},
	permissions = { Moderation = "Moderator", Rewards = "Admin", Help = "Moderator" },
	commands = { ["data-erase"] = "Owner", teleport = "Moderator" },
}

const GroupGame = load({
	config = config,
	creatorType = Enum.CreatorType.Group,
	creatorId = 999,
	ranks = { [999] = { [30] = 200, [31] = 150, [40] = 255 } },
})

assert(roleName(GroupGame, 10) == "Moderator", "a user ID listed under a role has that role")
assert(roleName(GroupGame, 20) == "Admin", "and a higher role's list gives the higher one")
assert(roleName(GroupGame, 30) == "Admin", "a group rank at a role's groupRank gives it")
assert(roleName(GroupGame, 31) == "none", "and a rank below every groupRank gives none")
assert(roleName(GroupGame, 40) == "Owner", "the owning group's owner rank is always the top role")
assert(roleName(GroupGame, 50) == "none", "somebody outside the group and every list has no role")

const function needs(commandName: string, group: string?): string
	return GroupGame.requiredRole(commandName, group).name
end
assert(needs("kick", "Moderation") == "Moderator", "a group's role applies to its commands")
assert(needs("tickets-add", "Rewards") == "Admin", "for every group listed")
assert(needs("data-erase", "Data") == "Owner", "a command's own entry beats its group's")
assert(needs("teleport", "DefaultAdmin") == "Moderator", "including a Cmdr command's")
assert(needs("my-command", "My Game") == "Owner", "an unplaced group needs the top role")

assert(GroupGame.refusalAsync(player(10), "kick", "Moderation") == nil, "a moderator can kick")
assert(
	GroupGame.refusalAsync(player(10), "tickets-add", "Rewards") ~= nil,
	"and cannot give tickets"
)
assert(GroupGame.refusalAsync(player(20), "kick", "Moderation") == nil, "a higher role can do both")
assert(
	GroupGame.refusalAsync(player(10), "tickets-add", "Rewards")
		== "That command needs the Admin role.",
	"the refusal names the role that would do"
)
assert(
	GroupGame.refusalAsync(player(50), "kick", "Moderation")
		== Support.messages.commands.notAuthorized,
	"and somebody without a role is told they have no console at all"
)
assert(GroupGame.refusalAsync(player(20), "kick", "Moderation") == nil, "nothing for a yes")

assert(GroupGame.outranksAsync(player(20), player(10)), "an admin can act on a moderator")
assert(not GroupGame.outranksAsync(player(10), player(20)), "and not the other way round")
assert(not GroupGame.outranksAsync(player(20), player(30)), "nor on somebody of the same role")
assert(GroupGame.outranksAsync(player(10), player(50)), "anyone with a role can act on a player")

const Studio = load({
	config = config,
	creatorType = Enum.CreatorType.Group,
	creatorId = 999,
	studio = true,
})
assert(roleName(Studio, 50) == "Owner", "Studio gives every tester the top role")

const UserGame = load({
	config = config,
	creatorType = Enum.CreatorType.User,
	creatorId = 77,
	ranks = { [999] = { [30] = 200 } },
})
assert(roleName(UserGame, 77) == "Owner", "the game's owner has the top role")
assert(roleName(UserGame, 30) == "none", "and no group rank counts without a groupId")

const NamedGroup = table.clone(config)
NamedGroup.groupId = 555
const UserGameWithGroup = load({
	config = NamedGroup,
	creatorType = Enum.CreatorType.User,
	creatorId = 77,
	ranks = { [555] = { [30] = 250 } },
})
assert(roleName(UserGameWithGroup, 30) == "Admin", "a named groupId is read in a personal game")

const Everyone = table.clone(config)
Everyone.roles = { { name = "Moderator", groupRank = 0 }, { name = "Owner" } }
const ZeroRank = load({ config = Everyone, creatorType = Enum.CreatorType.Group, creatorId = 999 })
assert(roleName(ZeroRank, 50) == "none", "a groupRank of 0 gives nobody the role")

const Legacy = load({
	config = {
		enabled = true,
		allowStudio = true,
		activationKeys = {},
		groupId = 0,
		userIds = { 5 },
	},
	creatorType = Enum.CreatorType.User,
	creatorId = 77,
})
assert(roleName(Legacy, 5) == "Admin", "an old userIds list gives the one role there is")
assert(roleName(Legacy, 6) == "none", "and nobody else")
assert(Legacy.refusalAsync(player(5), "data-erase", "Data") == nil, "which runs every command")

const Off = table.clone(config)
Off.enabled = false
const Disabled = load({ config = Off, creatorType = Enum.CreatorType.User, creatorId = 77 })
assert(roleName(Disabled, 77) == "none", "a console that is off gives nobody a role")

print("PASS admin roles: who has which role, and which commands each may run")

return nil
