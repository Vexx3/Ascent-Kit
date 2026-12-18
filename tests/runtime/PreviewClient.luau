const Support = require("./Support")
const net = { stops = {} }
local inputBlocked = false
const humanoid = { WalkSpeed = 16, JumpPower = 50, JumpHeight = 7.2 }
const character = {
	FindFirstChildOfClass = function()
		return humanoid
	end,
}
humanoid.Parent = character
const player = {
	Character = character,
	CharacterRemoving = Support.signal(),
	FindFirstChildOfClass = function()
		return nil
	end,
}
const main = { Visible = true }
const chrome = { Visible = true }
const stop = { Visible = false, MouseEnter = Support.signal(), Activated = Support.signal() }
const function harness(throws: boolean)
	local clock = 0
	const inputActions = Support.load("src/Client/Settings/InputActions.luau", {
		["@Shared/Instances"] = Support.instances,
		["@Config/Project"] = {},
		["@Config/Settings"] = { keybinds = {} },
		["@Packages/trove"] = {},
	}, {
		ContextActionService = {
			BindActionAtPriority = function()
				inputBlocked = true
			end,
			UnbindAction = function()
				inputBlocked = false
			end,
		},
		ReplicatedStorage = {},
		UserInputService = {},
	})
	const module = Support.load("src/Client/Cosmetics/CosmeticPreview.luau", {
		["@Config/Visuals"] = {},
		["@SharedNetwork/BlinkClient"] = {
			StopCosmeticPreview = {
				Fire = function(id)
					table.insert(net.stops, id)
				end,
			},
			PreviewCosmetic = {
				Invoke = function()
					if throws then
						error("network unavailable")
					end
					return coroutine.yield("network")
				end,
			},
		},
		["@Shared/ConfigTypes"] = {},
		["@Client/Settings/InputActions"] = inputActions,
		["@Shared/InstanceDelivery"] = {},
		["@Client/Cosmetics/PreviewRig"] = {},
		["@Client/Cosmetics/TrailPreview"] = {},
		["@Packages/trove"] = { new = Support.trove },
		["@Client/UI/Screens"] = {
			find = function()
				return nil
			end,
			waitForAsync = function()
				return nil
			end,
		},
		["@Client/UI/Components/MenuUI"] = {
			setVisible = function(gui, visible)
				gui.Visible = visible
			end,
			playHover = function() end,
			playClick = function() end,
		},
	}, {
		Players = { LocalPlayer = player },
		RunService = { Heartbeat = Support.signal() },
		StarterGui = {
			GetCoreGuiEnabled = function()
				return false
			end,
		},
		Workspace = Support.service("Workspace"),
	}, {
		os = {
			clock = function()
				return clock
			end,
		},
		task = {
			wait = function()
				clock += 1
			end,
		},
	})
	module.setup({ main = main, chrome = chrome, stopButton = stop })
	return module
end
local module = harness(false)
const thread = coroutine.create(function()
	module.startAsync("Trails", "red")
end)
const ok, yielded = coroutine.resume(thread)
assert(ok and yielded == "network", tostring(yielded))
assert(module.isActive() and stop.Visible, "pending previews must offer Stop")
assert(inputBlocked and humanoid.WalkSpeed == 0, "pending previews must block movement")
module.stop()
assert(
	not module.isActive() and not inputBlocked and humanoid.WalkSpeed == 16,
	"Stop must restore movement before the remote finishes"
)
assert(main.Visible and chrome.Visible and not stop.Visible, "Stop must restore the menu")
assert(coroutine.resume(thread, { name = "stale" }))
assert(not module.isActive(), "a delayed response must not revive a cancelled preview")
module.destroy()
module = harness(true)
module.startAsync("Trails", "red")
assert(
	not module.isActive() and not inputBlocked and humanoid.JumpPower == 50,
	"remote errors must restore control"
)
assert(main.Visible and chrome.Visible and not stop.Visible, "remote errors must restore the menu")
print("PASS pending preview cancellation, stale reply rejection, and failure restoration")

return nil
