const Support = require("./Support")
const Instance = Support.engine.Instance
const delivery = Support.load("src/Shared/InstanceDelivery.luau", {
	["@Shared/Tags"] = Support.tags,
}, {})
const players = Support.service("Players") :: Players
const player = Instance.new("Player")
player.Parent = players
const playerGui = Support.service("PlayerGui") :: PlayerGui
playerGui.Parent = player
const template = Instance.new("Folder")
Instance.new("Part").Parent = template
const changer = Instance.new("Part")
changer.Name = "LightingChanger"
changer.Parent = template
const excluded = Instance.new("Part")
excluded:AddTag("OnlyInStudio")
excluded.Parent = template
Instance.new("Folder").Parent = excluded
const server = Support.load("src/Server/ClientObjects/EverpresentCOs.luau", {
	["@Shared/InstanceDelivery"] = delivery,
}, { Players = players })
const descriptor = server.request(player, template)
assert(descriptor.descendants == 2, "editor-only parts must not block readiness")
assert(server.request(player, template) == descriptor, "retries must reuse the original delivery")
const inbox = assert(playerGui:FindFirstChild("AscentDeliveries"), "deliveries go to PlayerGui")
assert(#inbox:GetChildren() == 1, "retries must not allocate more copies")
assert(#player:GetChildren() == 1, "nothing is parented to the Player, which every client sees")
const folder = delivery.find(inbox, descriptor)
assert(folder ~= nil, "complete delivery must be ready")
const part = folder:GetChildren()[1]
part.Parent = nil
assert(delivery.find(inbox, descriptor) == nil, "partial replication must not be treated as ready")
part.Parent = folder
assert(delivery.find(inbox, descriptor) == folder, "late descendants must complete the delivery")
Instance.new("Part").Parent = folder
assert(
	delivery.find(inbox, descriptor) == folder,
	"a tree that grew after being described must still resolve"
)
folder:GetChildren()[#folder:GetChildren()].Parent = nil

const rig = Instance.new("Model")
const accessory = Instance.new("Accessory")
accessory.Parent = rig
Instance.new("Part").Parent = accessory
const thumbnail = Instance.new("Camera")
thumbnail.Name = "ThumbnailCamera"
thumbnail.Parent = accessory
assert(
	delivery.prepare(rig).descendants == 2,
	"a camera, which never arrives, must not be waited for"
)
assert(thumbnail.Parent == nil, "and is not sent")

const world = Support.service("Workspace") :: Workspace
const replicated = Support.service("ReplicatedStorage") :: ReplicatedStorage
const scriptRoot = Instance.new("Folder")
const moduleScript = Instance.new("ModuleScript")
moduleScript.Parent = scriptRoot
const threadTemplate = Instance.new("LocalScript")
threadTemplate.Name = "ClientObjectThread"
threadTemplate.Parent = moduleScript
local loads = 0
local fail = true

const function changerOf(root: Instance): Instance
	return Support.child(Support.child(root, "EverpresentCOs"), "LightingChanger")
end

const client = Support.load("src/Client/ClientObjects/init.luau", {
	["@Shared/Tags"] = Support.tags,
	["@Packages/signal"] = {
		new = function()
			return { Fire = function() end, Connect = function() end }
		end,
	},
	["@Shared/InstanceDelivery"] = delivery,
	["@Client/ClientObjects/Framework"] = {
		Utility = { Functions = {
			generateUID = function()
				return "thread"
			end,
		} },
		ClientObjectManager = {
			LoadClientObjects = function(_, source, target)
				loads += 1
				for _, child in source:GetChildren() do
					child.Parent = target
				end
				source:Destroy()
				if fail then
					error("initialization failed")
				end
				return { cleanup = function() end }
			end,
		},
	},
}, { ReplicatedStorage = replicated, Workspace = world }, { script = moduleScript })
assert(not client.installEverpresent(folder), "initialization errors must be retryable")
assert(world:FindFirstChild("EverpresentCOs") == nil, "failed partial installation must be removed")
assert(#folder:GetChildren() == 2, "failed loading must not consume the replicated delivery")
fail = false
client.setTowerActive(true)
assert(client.installEverpresent(folder))
assert(
	changerOf(world):GetAttribute("Activated") == false,
	"late lobby lighting must not override an active tower"
)
assert(client.installEverpresent(folder))
assert(loads == 2, "successful installation must be idempotent")
client.unloadClientObjects()
assert(
	#Support.child(world, "EverpresentCOs"):GetChildren() == 2,
	"tower cleanup must preserve everpresent objects"
)
assert(#folder:GetChildren() == 2, "successful loading must also leave the delivery intact")
client.setTowerActive(false)
assert(
	changerOf(world):GetAttribute("Activated") == nil,
	"returning to the lobby restores changer activation"
)
server.clear(player)
assert(#inbox:GetChildren() == 0, "departure must clean up the delivery")

const lively = Instance.new("Folder")
const function add(className: string, property: string, value: boolean)
	const instance = Instance.new(className)
	Support.setProperty(instance, property, value)
	instance.Name = `{className}{value}`
	instance.Parent = lively
	return instance
end
const cases = {
	{ "LocalScript", "Enabled" },
	{ "ScreenGui", "Enabled" },
	{ "SurfaceGui", "Enabled" },
	{ "SelectionBox", "Visible" },
	{ "Highlight", "Enabled" },
	{ "Sound", "Playing" },
}
for _, case in cases do
	add(case[1], case[2], true)
	add(case[1], case[2], false)
end
delivery.prepare(lively)
for _, case in cases do
	const on = Support.child(lively, `{case[1]}true`)
	assert(
		Support.getProperty(on, case[2]) == false,
		`a {case[1]} must be quiet while it is delivered`
	)
end
const copy = lively:Clone()
delivery.resume(copy)
for _, case in cases do
	const on = Support.child(copy, `{case[1]}true`)
	const off = Support.child(copy, `{case[1]}false`)
	assert(Support.getProperty(on, case[2]) == true, `the copy's {case[1]} comes back on`)
	assert(Support.getProperty(off, case[2]) == false, `a {case[1]} that was off stays off`)
end
print(
	"PASS replication readiness, duplicate delivery, retry rollback, tower isolation, and departure"
)

return nil
