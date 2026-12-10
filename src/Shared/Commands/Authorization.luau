const RunService = game:GetService("RunService")

const AdminConfig = require("@Config/Admin")
const ConfigTypes = require("@Shared/ConfigTypes")
const Formatting = require("@Shared/Formatting")
const GroupRanks = require("@Shared/Accounts/GroupRanks")
const MessagesConfig = require("@Config/Messages")

export type CommandContext = {
	Name: string,
	Group: string?,
	Executor: Player,
	RawText: string,
	Response: string?,
}

type Role = {
	read name: string,
	read level: number,
}

type RankedRole = { role: Role, rank: number }

const GROUP_OWNER_RANK = 255

const roles: { Role } = {}
const roleByName: { [string]: Role? } = {}
const roleByUserId: { [number]: Role? } = {}
const rankedRoles: { RankedRole } = {}

const definitions: { ConfigTypes.AdminRole } = AdminConfig.roles or { { name = "Admin" } }
for level, definition in definitions do
	const role: Role = table.freeze({ name = definition.name, level = level })
	table.insert(roles, role)
	roleByName[role.name] = role
	for _, userId in definition.userIds or {} do
		const held = roleByUserId[userId]
		if held == nil or held.level < level then
			roleByUserId[userId] = role
		end
	end
	const rank = definition.groupRank
	if rank ~= nil and rank >= 1 then
		table.insert(rankedRoles, { role = role, rank = rank })
	end
end

const topRole = roles[#roles]
for _, userId in AdminConfig.userIds or {} do
	roleByUserId[userId] = topRole
end

const permissions = AdminConfig.permissions or {}
const commandRoles = AdminConfig.commands or {}

const Authorization = {}

const function creatorGroupId(): number?
	return if game.CreatorType == Enum.CreatorType.Group then game.CreatorId else nil
end

const function groupRankAsync(player: Player, groupId: number): number
	return GroupRanks.highestAsync(player, groupId) or 0
end

function Authorization.roleOfAsync(player: Player): Role?
	if not AdminConfig.enabled then
		return nil
	end
	if AdminConfig.allowStudio and RunService:IsStudio() then
		return topRole
	end
	if game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId then
		return topRole
	end

	const creatorGroup = creatorGroupId()
	local creatorRank: number? = nil
	if creatorGroup ~= nil then
		const rank = groupRankAsync(player, creatorGroup)
		if rank >= GROUP_OWNER_RANK then
			return topRole
		end
		creatorRank = rank
	end

	local best = roleByUserId[player.UserId]
	const staffGroup = if AdminConfig.groupId ~= 0 then AdminConfig.groupId else creatorGroup
	if staffGroup ~= nil and #rankedRoles > 0 then
		const rank = if staffGroup == creatorGroup and creatorRank ~= nil
			then creatorRank
			else groupRankAsync(player, staffGroup)
		for _, entry in rankedRoles do
			if rank >= entry.rank and (best == nil or entry.role.level > best.level) then
				best = entry.role
			end
		end
	end
	return best
end

function Authorization.isAuthorizedAsync(player: Player): boolean
	return Authorization.roleOfAsync(player) ~= nil
end

function Authorization.requiredRole(commandName: string, group: string?): Role
	local name = commandRoles[commandName]
	if name == nil and group ~= nil then
		name = permissions[group]
	end
	const role = if name ~= nil then roleByName[name] else nil
	return role or topRole
end

function Authorization.refusalAsync(player: Player, commandName: string, group: string?): string?
	const role = Authorization.roleOfAsync(player)
	if role == nil then
		return MessagesConfig.commands.notAuthorized
	end
	const needed = Authorization.requiredRole(commandName, group)
	if role.level < needed.level then
		return Formatting.fill(MessagesConfig.commands.needsRole, { Role = needed.name })
	end
	return nil
end

function Authorization.outranksAsync(player: Player, target: Player): boolean
	const targetRole = Authorization.roleOfAsync(target)
	if targetRole == nil then
		return true
	end
	const role = Authorization.roleOfAsync(player)
	return role ~= nil and role.level > targetRole.level
end

function Authorization.roles(): { Role }
	return roles
end

return table.freeze(Authorization)
