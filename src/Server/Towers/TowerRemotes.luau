const ReplicatedStorage = game:GetService("ReplicatedStorage")

const DAMAGE_COOLDOWN = 0.1
const DEFAULT_DAMAGE = 5

const debounced: { [Player]: boolean? } = {}
local started = false

const TowerRemotes = {}

const function onDamage(player: Player, damage: unknown): ()
	if debounced[player] then
		return
	end

	const character = player.Character
	if character == nil then
		return
	end

	const humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil then
		return
	end

	local damageValue = if typeof(damage) == "number" then damage else DEFAULT_DAMAGE
	if damage == "Heals" then
		damageValue = -(humanoid.MaxHealth - humanoid.Health)
	end

	if damageValue > 0 then
		debounced[player] = true
		task.delay(DAMAGE_COOLDOWN, function()
			debounced[player] = nil
		end)
	end

	humanoid:TakeDamage(damageValue)
	if humanoid.Health > humanoid.MaxHealth then
		humanoid.Health = humanoid.MaxHealth
	end
end

const function findFrameworkDamageEvent(): RemoteEvent?
	const framework = ReplicatedStorage:FindFirstChild("Framework")
	const remotes = if framework ~= nil then framework:FindFirstChild("Remotes") else nil
	const towers = if remotes ~= nil then remotes:FindFirstChild("Towers") else nil
	const objects = if towers ~= nil then towers:FindFirstChild("Objects") else nil
	const remote = if objects ~= nil then objects:FindFirstChild("DamageEvent") else nil
	return if remote ~= nil and remote:IsA("RemoteEvent") then remote else nil
end

function TowerRemotes.start(): ()
	if started then
		return
	end
	started = true

	local connected = false
	const frameworkDamageEvent = findFrameworkDamageEvent()
	if frameworkDamageEvent ~= nil then
		frameworkDamageEvent.OnServerEvent:Connect(onDamage)
		connected = true
	end

	const rootDamageEvent = ReplicatedStorage:FindFirstChild("DamageEvent")
	if
		rootDamageEvent ~= nil
		and rootDamageEvent:IsA("RemoteEvent")
		and rootDamageEvent ~= frameworkDamageEvent
	then
		rootDamageEvent.OnServerEvent:Connect(onDamage)
		connected = true
	end

	if not connected then
		warn(
			"No damage remote was found, so killbricks and damage parts in towers do nothing. "
				.. "The kit looks for a RemoteEvent named DamageEvent in the framework and in "
				.. "ReplicatedStorage; the framework in ReplicatedStorage > Framework brings one."
		)
	end
end

return TowerRemotes
