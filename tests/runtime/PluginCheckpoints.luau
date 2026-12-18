const Support = require("./Support")
const Instance = Support.engine.Instance

const serverStorage = Instance.new("Folder")
const TowerModel = Support.load("plugin/src/TowerModel.luau", {}, {
	ServerStorage = serverStorage,
	Workspace = Instance.new("Folder"),
	Selection = {},
})

const function tower(name: string)
	const folder = Instance.new("Folder")
	folder.Name = name
	return folder
end

const function folderIn(parent: Instance, name: string)
	const made = Instance.new("Folder")
	made.Name = name
	made.Parent = parent
	return made
end

const function partIn(parent: Instance, name: string)
	const part = Instance.new("Part")
	part.Name = name
	part.Parent = parent
	return part
end

for _, name in { "Checkpoints", "CheckPoints", "TowerCheckpoints" } do
	const ToH = tower("ToH")
	folderIn(ToH, name)
	assert(
		TowerModel.workspaceCheckpoints(ToH) ~= nil,
		`a folder called {name} inside the tower is checkpoints`
	)
end

const named = tower("CoIL")
folderIn(named, "CoIL")
assert(TowerModel.workspaceCheckpoints(named) ~= nil, "a folder named for the tower counts")

const odd = tower("ToU")
const misnamed = folderIn(odd, "cps")
partIn(misnamed, "1")
partIn(misnamed, "2")
assert(
	TowerModel.workspaceCheckpoints(odd) ~= nil,
	"numbered parts give it away whatever it is called"
)

const safe = tower("ToFaI")
const obby = folderIn(safe, "Obby")
partIn(obby, "Platform")
partIn(obby, "Truss")
assert(TowerModel.workspaceCheckpoints(safe) == nil, "an ordinary build folder is not checkpoints")

const clientObjects = tower("ToNI")
const cos = folderIn(clientObjects, "ClientSidedObjects")
partIn(cos, "1")
assert(
	TowerModel.workspaceCheckpoints(clientObjects) == nil,
	"ClientSidedObjects is never checkpoints, even holding a part called 1"
)

const empty = tower("ToIH")
folderIn(empty, "Models")
assert(TowerModel.workspaceCheckpoints(empty) == nil, "an empty folder is not checkpoints")

const zeroed = tower("ToAS")
const zeroFolder = folderIn(zeroed, "Stuff")
partIn(zeroFolder, "0")
assert(TowerModel.workspaceCheckpoints(zeroed) == nil, "numbering starts at 1, so 0 is not one")

const model = tower("ToCK")
const inner = Instance.new("Model")
inner.Name = "Checkpoints"
inner.Parent = model
assert(TowerModel.workspaceCheckpoints(model) == nil, "only a Folder is taken for checkpoints")

const shownTower = tower("ToSC")
const root = folderIn(serverStorage, "TowerCheckpoints")
const stored = folderIn(root, "ToSC")
partIn(stored, "1")
partIn(stored, "2")
partIn(stored, "3")

const mixed = tower("Mixed")
const mixedFolder = folderIn(root, "Mixed")
partIn(mixedFolder, "1")
partIn(mixedFolder, "01")
partIn(mixedFolder, "0")
partIn(mixedFolder, "-2")
partIn(mixedFolder, "3.5")
const correct = partIn(mixed, "WinPad")
const misnamedWinpad = partIn(mixed, "winPaD")
const details = TowerModel.read(mixed)
assert(
	#details.checkpointNumbers == 1 and #details.strayCheckpoints == 4,
	"only canonical positive checkpoint numbers count"
)
assert(
	#details.winpads == 1 and details.winpads[1].part == correct,
	"only exact WinPad names register"
)
assert(
	#details.misnamedWinpads == 1 and details.misnamedWinpads[1] == misnamedWinpad,
	"the same scan finds misnamed winpads"
)

const before = TowerModel.read(shownTower)
assert(before.editableCheckpoints == stored, "at home, the ServerStorage folder is the one edited")
assert(#before.checkpointNumbers == 3, "and its three checkpoints are counted")

const shown = TowerModel.showCheckpoints(shownTower)
assert(shown == stored and stored.Parent == shownTower, "showing moves the folder into the tower")
const out = TowerModel.read(shownTower)
assert(out.checkpointsShown, "and the tower knows they are shown")
assert(out.editableCheckpoints == stored, "the shown folder is the one edited while it is out")
assert(#out.checkpointNumbers == 3, "shown checkpoints still count, so the next is numbered 4")

assert(TowerModel.putBackCheckpoints(stored), "putting them back succeeds")
assert(stored.Parent == root and stored.Name == "ToSC", "and they land home under the acronym")
assert(not TowerModel.read(shownTower).checkpointsShown, "and are no longer shown")

print("PASS plugin checkpoints: what counts as a checkpoint folder, shown or at home")

return nil
