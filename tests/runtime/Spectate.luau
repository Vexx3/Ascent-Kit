const Support = require("./Support")
const Instance = Support.engine.Instance
const attributes = Support.load("src/Shared/PlayerAttributes.luau", {
	["@Shared/Towers/TowerTypes"] = {},
}, {})

const players = Support.service("Players") :: Players
const runner = Instance.new("Player")
const first = Instance.new("Player")
const second = Instance.new("Player")
runner.Parent = players
first.Parent = players
second.Parent = players
const leaving = Support.signal()
Support.roblox.implementProperty("Players", "PlayerRemoving", function()
	return leaving
end)

local watch: Support.Loaded
local report: Support.Loaded
const spectate = Support.load("src/Server/Towers/Spectate.luau", {
	["@ServerNetwork/BlinkServer"] = {
		SetSpectateTarget = {
			On = function(fn: Support.Loaded)
				watch = fn
			end,
		},
		ReportSpectateStatus = {
			On = function(fn: Support.Loaded)
				report = fn
			end,
		},
	},
	["@Server/Cooldown"] = Support.cooldown,
	["@Shared/PlayerAttributes"] = attributes,
}, {
	Players = players,
	ReplicatedStorage = {},
	Workspace = {
		GetServerTimeNow = function()
			return 10
		end,
	},
}, { os = {
	clock = function()
		return 1
	end,
} })

spectate.start()
report(runner, 60, nil, 0)
assert(runner:GetAttribute("SpectateSampleAt") == nil, "ignore reports with nobody watching")
watch(first, runner)
watch(second, runner)
report(runner, 60, nil, 0)
assert(
	attributes.spectatorCount(runner) == 2 and attributes.reportedFps(runner) == 60,
	"publish to a watched run"
)
leaving:Fire(first)
assert(attributes.reportedFps(runner) == 60, "keep the sample while another viewer remains")
leaving:Fire(second)
assert(attributes.spectatorCount(runner) == 0, "remove the last viewer")
assert(runner:GetAttribute("SpectateSampleAt") == nil, "clear the old sample")
report(runner, 144, nil, 0)
assert(attributes.reportedFps(runner) == nil, "discard late reports")
print("PASS spectator reporting, multiple viewers and last-viewer cleanup")
return nil
