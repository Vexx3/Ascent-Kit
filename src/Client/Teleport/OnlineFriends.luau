const LogService = game:GetService("LogService")
const Players = game:GetService("Players")
const UserService = game:GetService("UserService")

const ConfigTypes = require("@Shared/ConfigTypes")
const TeleportRequirements = require("@Shared/Teleport/TeleportRequirements")

type Area = ConfigTypes.TeleportArea
type World = ConfigTypes.TeleportWorld

export type OnlineFriend = {
	userId: number,
	displayName: string,
	world: World,
	area: Area,
	jobId: string,
}

const MAX_FRIENDS = 50
const displayNames: { [number]: string? } = {}
const OnlineFriends = {}

function OnlineFriends.loadAsync(): { OnlineFriend }?
	const ok, result = pcall(
		function(): { { User: User, PlaceId: string | number, GameId: string } }
			return Players.LocalPlayer:GetFriendsInUniverseAsync()
		end
	)
	if not ok then
		LogService:Warn("Could not read the friends list: {reason}", { reason = tostring(result) })
		return nil
	end

	const friends: { OnlineFriend } = {}
	const missing: { number } = {}
	for _, entry in result do
		const placeId = tonumber(entry.PlaceId)
		const jobId = entry.GameId
		if placeId == nil or type(jobId) ~= "string" or jobId == "" then
			continue
		end
		const world, area = TeleportRequirements.findAreaByPlaceId(placeId)
		if world == nil or area == nil then
			continue
		end
		const userId = entry.User.Id
		const name = displayNames[userId]
		if name == nil then
			table.insert(missing, userId)
		end
		table.insert(friends, {
			userId = userId,
			displayName = name or tostring(userId),
			world = world,
			area = area,
			jobId = jobId,
		})
		if #friends == MAX_FRIENDS then
			break
		end
	end
	if #missing > 0 then
		const named, users = pcall(function()
			return UserService:GetUserInfosByUserIdsAsync(missing)
		end)
		if named then
			for _, user in users do
				displayNames[user.Id] = if user.DisplayName ~= ""
					then user.DisplayName
					else user.Username
			end
			for _, friend in friends do
				friend.displayName = displayNames[friend.userId] or friend.displayName
			end
		end
	end
	return friends
end

return OnlineFriends
