const Players = game:GetService("Players")
const RunService = game:GetService("RunService")

const Events = require("@Server/Events")
const SessionStore = require("@Server/Accounts/SessionStore")
const TowerRegistry = require("@Server/Towers/TowerRegistry")

const TOWER_KEY = "ascentTower"
const FROM_KEY = "ascentFrom"
const READY_TIMEOUT = 15
const START_HEIGHT = 4

type Request = {
	tower: string,
	from: Vector3?,
}

local started = false

const TestTower = {}

const function request(): Request?
	const ok, got = pcall(function(): unknown
		return game:GetService("StudioTestService"):GetTestArgs()
	end)
	if not ok or type(got) ~= "table" then
		return nil
	end
	const args = got :: { [string]: unknown }
	const tower = args[TOWER_KEY]
	if type(tower) ~= "string" or tower == "" then
		return nil
	end
	const from = if type(args[FROM_KEY]) == "table" then args[FROM_KEY] :: { unknown } else {}
	const x, y, z = from[1], from[2], from[3]
	const position = if type(x) == "number"
			and type(y) == "number"
			and type(z) == "number"
		then Vector3.new(x, y, z)
		else nil
	return { tower = tower, from = position }
end

const function runAsync(player: Player, wanted: Request): ()
	if player.Character == nil then
		player.CharacterAdded:Wait()
	end
	local deadline = os.clock() + READY_TIMEOUT
	while SessionStore.get(player) == nil and os.clock() < deadline do
		task.wait(0.1)
	end
	if not TowerRegistry.loadForPlayerAsync(player, wanted.tower) then
		warn(`Test Tower could not load {wanted.tower}. Is it in Workspace > Towers?`)
		return
	end

	const from = wanted.from
	const character = player.Character
	const root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
	if from == nil or character == nil or root == nil or not root:IsA("BasePart") then
		return
	end
	SessionStore.update(player, { debugItemUsed = true })

	deadline = os.clock() + READY_TIMEOUT
	while root.Anchored and os.clock() < deadline do
		task.wait(0.1)
	end
	if player.Character == character then
		character:PivotTo(CFrame.new(from + Vector3.new(0, START_HEIGHT, 0)))
	end
end

function TestTower.start(): ()
	if started then
		return
	end
	started = true

	if not RunService:IsStudio() then
		return
	end
	const wanted = request()
	if wanted == nil then
		return
	end

	Events.playerDataReady:Once(function(player)
		if player.Parent == Players then
			task.spawn(runAsync, player, wanted)
		end
	end)
end

return TestTower
