const PhysicsService = game:GetService("PhysicsService")

const COLLISION_MAP = {
	ClientObjects = {},
	OnlyCollideWithPlayers2 = {
		"Default",
		"DoNotCollideWithPlayers",
		"ClientObjects",
		"NeverCollide",
		"OnlyCollideWithDefault",
		"DoNotCollideWithSelf",
	},
	AlwaysCollide = {},
	DoNotCollideWithPlayers = {},
	OnlyCollideWithDefault = {
		"NeverCollide",
		"ClientObjects",
		"DoNotCollideWithPlayers",
		"DoNotCollideWithSelf",
	},
	Player = { "OtherPlayers", "DoNotCollideWithPlayers", "NeverCollide", "OnlyCollideWithDefault" },
	NeverCollide = {
		"NeverCollide",
		"Default",
		"ClientObjects",
		"DoNotCollideWithPlayers",
		"DoNotCollideWithSelf",
		"AlwaysCollide",
	},
	DoNotCollideWithSelf = { "DoNotCollideWithSelf" },
	OnlyCollideWithPlayers = {
		"OnlyCollideWithPlayers",
		"Default",
		"DoNotCollideWithPlayers",
		"ClientObjects",
		"OnlyCollideWithPlayers2",
		"NeverCollide",
		"OnlyCollideWithDefault",
		"DoNotCollideWithSelf",
	},
	OtherPlayers = {
		"ClientObjects",
		"DoNotCollideWithPlayers",
		"OnlyCollideWithPlayers",
		"OnlyCollideWithPlayers2",
		"NeverCollide",
		"AlwaysCollide",
		"OnlyCollideWithDefault",
		"DoNotCollideWithSelf",
	},
} :: { [string]: { string } }

local started = false

const CollisionGroups = {}

function CollisionGroups.start(): ()
	if started then
		return
	end
	started = true

	-- Every group has to exist before any pair is set, so this is two passes.
	for groupName in COLLISION_MAP do
		if not PhysicsService:IsCollisionGroupRegistered(groupName) then
			PhysicsService:RegisterCollisionGroup(groupName)
		end
	end

	for groupName, nonCollidingGroups in COLLISION_MAP do
		for _, otherGroupName in nonCollidingGroups do
			PhysicsService:CollisionGroupSetCollidable(groupName, otherGroupName, false)
		end
	end
end

return CollisionGroups
