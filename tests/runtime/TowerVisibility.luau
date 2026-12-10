const Support = require("./Support")
const task = require("@lune/task")
const Instance = Support.engine.Instance

const function folder(parent: Instance, name: string): Folder
	const child = Instance.new("Folder")
	child.Name = name
	child.Parent = parent
	return child
end

const world = Instance.new("Folder")
const lobby = folder(world, "Lobby")
const towers = folder(world, "Towers")
const tower = folder(towers, "ETV6")
const obby = folder(tower, "Obby")
const messages: { string } = {}
const function noop(): () end
local beforeMove: () -> () = noop
const visibility = Support.load("src/Client/Towers/TowerVisibility.luau", {
	["@Shared/ConfigTypes"] = {},
	["@Shared/Instances"] = { waitForChildAsync = Support.child },
	["@Config/Messages"] = Support.messages,
	["@Client/Towers/Hud/LoadingScreen"] = {
		presentAsync = function(_activity: string, message: string)
			table.insert(messages, message)
			beforeMove()
			task.wait()
		end,
		setStage = function(_activity: string, message: string?)
			assert(message == nil, "only a finished visibility pass clears the stage")
			table.insert(messages, "done")
		end,
	},
}, { Workspace = world }, { task = task }) :: typeof(require("@Client/Towers/TowerVisibility"))

beforeMove = function()
	assert(obby.Parent == tower, "show the unloading label before hiding the obby")
end
visibility.setBehavior("Unload Towers")
visibility.waitAsync()
assert(obby.Parent ~= tower and lobby.Parent == world, "join hides only the obby")
assert(table.concat(messages, "|") == "Unloading obby|done", "report only folders that moved")

beforeMove = noop
visibility.setBehavior("Unload All")
visibility.waitAsync()
table.clear(messages)
visibility.setTower("ETV6")
visibility.waitAsync()
assert(
	obby.Parent == tower and lobby.Parent ~= world,
	"entry shows the active obby and hides the lobby"
)
assert(
	table.concat(messages, "|") == "Loading obby|Unloading lobby|done",
	"await the whole entry pass"
)

table.clear(messages)
beforeMove = function()
	beforeMove = noop
	task.defer(visibility.setTower, "ETV6")
end
visibility.setTower("")
visibility.waitAsync()
assert(obby.Parent == tower and lobby.Parent ~= world, "a new entry cancels a pending lobby return")
assert(
	table.concat(messages, "|") == "Loading lobby|done",
	"the canceled move never claims completion"
)

table.clear(messages)
visibility.setTower("")
visibility.waitAsync()
assert(
	obby.Parent ~= tower and lobby.Parent == world,
	"return restores the lobby and hides the obby"
)
assert(
	table.concat(messages, "|") == "Loading lobby|Unloading obby|done",
	"await the whole exit pass"
)

print("PASS loading stages cover obby and lobby moves, including an interrupted return")

return nil
