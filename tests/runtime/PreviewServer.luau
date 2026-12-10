const Support = require("./Support")
const Instance = Support.engine.Instance
const players = Support.service("Players") :: Players
const player = Instance.new("Player")
player.Parent = players
const playerGui = Support.service("PlayerGui") :: PlayerGui
playerGui.Parent = player
const world = Support.service("Workspace") :: Workspace
const rig = Instance.new("Model")
rig.Name = "Rig"
rig.Parent = world
const root = Instance.new("Part")
root.Name = "HumanoidRootPart"
root.Parent = rig
const humanoid = Instance.new("Humanoid")
humanoid.Parent = rig
const character = Instance.new("Model")
Instance.new("Humanoid").Parent = character
player.Character = character
Support.roblox.implementMethod("Humanoid", "GetAppliedDescription", function()
	return Instance.new("HumanoidDescription")
end)
Support.roblox.implementMethod("Humanoid", "ApplyDescriptionAsync", function()
	coroutine.yield("appearance")
end)
const preview = Support.load("src/Server/Cosmetics/PreviewRig.luau", {
	["@Shared/ConfigTypes"] = {},
	["@Server/Cooldown"] = {
		every = function()
			return {
				allow = function()
					return true
				end,
			}
		end,
	},
	["@Shared/InstanceDelivery"] = Support.load(
		"src/Shared/InstanceDelivery.luau",
		{ ["@Shared/Tags"] = Support.tags },
		{}
	),
	["@Server/Cosmetics/CosmeticAssets"] = {
		dressTrail = function()
			return true
		end,
	},
	["@Server/Cosmetics/CosmeticUnlocks"] = {
		getCosmetic = function()
			return {}
		end,
	},
	["@Shared/Shop/EconomyFeatures"] = {
		cosmeticCategoryEnabled = function()
			return true
		end,
	},
}, { Players = players, Workspace = world })
local result
const build = coroutine.create(function()
	result = preview.buildAsync(player, "Trails", "test", 1)
end)
const ok, state = coroutine.resume(build)
assert(ok and state == "appearance", tostring(state))
preview.clear(player, 1)
assert(coroutine.resume(build))
assert(result == nil, "cancelled avatar build must not become the active preview")
const inbox = playerGui:FindFirstChild("AscentDeliveries")
assert(inbox ~= nil, "the mannequin is built in the player's own PlayerGui")
assert(#inbox:GetChildren() == 0, "cancelled build must not leak a mannequin")
assert(
	#player:GetChildren() == 1,
	"nothing is parented to the Player itself, which every client sees"
)
print("PASS preview cancellation during appearance loading")

return nil
