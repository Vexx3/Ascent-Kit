--[=[
	The ranks a player holds in a Roblox group, asked of one group at a time:
	GetGroupsAsync lists every group in one call, but reports one of the
	player's roles picked arbitrarily.
]=]

const GroupService = game:GetService("GroupService")

type GroupMembership = {
	IsMember: boolean,
	Roles: { { Rank: number } },
}

const GroupRanks = {}

function GroupRanks.getAsync(player: Player, groupId: number): { number }?
	const ok, membership = pcall(function()
		return GroupService:GetRolesInGroupAsync(player.UserId, groupId) :: GroupMembership
	end)
	if not ok then
		return nil
	end
	const ranks: { number } = {}
	if membership.IsMember then
		for _, role in membership.Roles do
			table.insert(ranks, role.Rank)
		end
	end
	return ranks
end

function GroupRanks.highestAsync(player: Player, groupId: number): number?
	const ranks = GroupRanks.getAsync(player, groupId)
	if ranks == nil then
		return nil
	end
	local highest = 0
	for _, rank in ranks do
		highest = math.max(highest, rank)
	end
	return highest
end

return GroupRanks
