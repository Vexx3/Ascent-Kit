const Workspace = game:GetService("Workspace")

const ConfigTypes = require("@Shared/ConfigTypes")
const Instances = require("@Shared/Instances")
const LoadingScreen = require("@Client/Towers/Hud/LoadingScreen")
const MessagesConfig = require("@Config/Messages")

type TowerLoadingBehavior = ConfigTypes.TowerLoadingBehavior

const TOWERS = Instances.waitForChildAsync(Workspace, "Towers")
const FRAME_BUDGET = 1 / 120
const storage = Instance.new("Folder")
storage.Name = "__TowerVisibilityStorage"

-- Each tower owns one Obby, and Workspace owns the Lobby.
const hidden: { [Instance]: Instance? } = {}
-- Used only to decide whether a visibility move needs a loading frame.
const sizeHints = setmetatable({} :: { [Instance]: number? }, { __mode = "k" })
local currentBehavior: TowerLoadingBehavior = "Load All"
local currentTower = ""
local visibilityPass: thread? = nil

const function setVisibleAsync(
	parent: Instance,
	name: string,
	visible: boolean,
	message: string
): ()
	const container = if visible then hidden[parent] else parent:FindFirstChild(name)
	if container == nil then
		return
	end

	const size = sizeHints[container] or #container:GetDescendants()
	sizeHints[container] = size
	LoadingScreen.presentAsync("Visibility", message, size)
	if container.Parent ~= (if visible then storage else parent) then
		return
	end
	container.Parent = if visible then parent else storage
	hidden[parent] = if visible then nil else container
end

const function updateVisibilityAsync(): ()
	const words = MessagesConfig.loading
	const loadObby = words.loadObby or "Loading obby"
	const active = TOWERS:FindFirstChild(currentTower)
	if active ~= nil and currentTower ~= "" then
		setVisibleAsync(active, "Obby", true, loadObby)
	end

	const showLobby = currentBehavior ~= "Unload All" or currentTower == ""
	const lobbyMessage = if showLobby
		then words.loadLobby or "Loading lobby"
		else words.unloadLobby or "Unloading lobby"
	setVisibleAsync(Workspace, "Lobby", showLobby, lobbyMessage)

	const showOthers = currentBehavior == "Load All"
	const obbyMessage = if showOthers then loadObby else words.unloadObby or "Unloading obby"
	local frameStart = os.clock()
	for _, tower in TOWERS:GetChildren() do
		if os.clock() - frameStart >= FRAME_BUDGET then
			task.wait()
			frameStart = os.clock()
		end
		if tower ~= active then
			setVisibleAsync(tower, "Obby", showOthers, obbyMessage)
		end
	end
end

const function applyVisibility(): ()
	if visibilityPass ~= nil then
		task.cancel(visibilityPass)
	end
	const pass = coroutine.create(function()
		const ok, problem = pcall(updateVisibilityAsync)
		visibilityPass = nil
		LoadingScreen.setStage("Visibility", nil)
		if not ok then
			error(problem)
		end
	end)
	visibilityPass = pass
	task.spawn(pass)
end

const TowerVisibility = {}

function TowerVisibility.setBehavior(behavior: TowerLoadingBehavior): ()
	if currentBehavior ~= behavior then
		currentBehavior = behavior
		applyVisibility()
	end
end

function TowerVisibility.setTower(towerAcronym: string): ()
	if currentTower ~= towerAcronym then
		currentTower = towerAcronym
		applyVisibility()
	end
end

function TowerVisibility.waitAsync(): ()
	while visibilityPass ~= nil do
		task.wait()
	end
end

return TowerVisibility
