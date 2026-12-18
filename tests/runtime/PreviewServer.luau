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
const template = Instance.new("Trail")
template.Name = "TestTrail"
Instance.new("LocalScript").Parent = template
const delivery = Support.load(
	"src/Shared/InstanceDelivery.luau",
	{ ["@Shared/Tags"] = Support.tags },
	{}
)
const preview = Support.load("src/Server/Cosmetics/PreviewAssets.luau", {
	["@Shared/ConfigTypes"] = {},
	["@Server/Cooldown"] = Support.cooldown,
	["@Shared/InstanceDelivery"] = delivery,
	["@Server/Cosmetics/CosmeticAssets"] = {
		findTemplate = function()
			return template
		end,
	},
	["@Server/Cosmetics/CosmeticUnlocks"] = {
		getCosmetic = function()
			return { bodyPart = "Torso" }
		end,
	},
	["@Shared/Shop/EconomyFeatures"] = {
		cosmeticCategoryEnabled = function()
			return true
		end,
	},
}, { Players = players })

const descriptor = preview.send(player, "Trails", "test", 2)
const inbox = Support.child(playerGui, "AscentDeliveries")
const asset = delivery.find(inbox, descriptor)
assert(
	asset and asset:GetAttribute("BodyPart") == "Torso",
	"attachment options travel with the asset"
)
assert(
	descriptor.descendants == 1 and asset:FindFirstChild("TestTrail"),
	"only the cosmetic is delivered"
)
assert(template:FindFirstChildOfClass("LocalScript"), "the server template remains intact")
assert(#player:GetChildren() == 1, "the asset stays in the requesting player's inbox")
preview.clear(player, 1)
assert(asset.Parent == inbox, "a late stop cannot clear a newer preview")

const localRig = Support.load("src/Client/Cosmetics/PreviewRig.luau", {
	["@Shared/ConfigTypes"] = {},
	["@Shared/Cosmetics/CosmeticAppearance"] = {},
	["@Shared/InstanceDelivery"] = delivery,
	["@Packages/trove"] = { new = Support.trove },
}, { Workspace = world })
local current = true
local result
const trove = Support.trove()
const build = coroutine.create(function()
	result = localRig.buildAsync(player, rig, asset, "Trails", "test", trove, function()
		return current
	end)
end)
const ok, state = coroutine.resume(build)
assert(ok and state == "appearance", tostring(state))
assert(#inbox:GetChildren() == 2, "the local mannequin is hidden while loading")
current = false
trove:Clean()
preview.clear(player, 2)
assert(coroutine.resume(build))
assert(result == nil, "a cancelled preview must not reappear")
assert(#inbox:GetChildren() == 0, "cancelling releases the mannequin and cosmetic")
print("PASS private cosmetic delivery and local avatar cancellation")
return nil
