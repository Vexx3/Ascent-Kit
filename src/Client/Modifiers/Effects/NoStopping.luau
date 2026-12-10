const RunService = game:GetService("RunService")

const ConfigTypes = require("@Shared/ConfigTypes")
const EachCharacter = require("@Client/Modifiers/EachCharacter")
const Framework = require("@Client/ClientObjects/Framework")

type Settings = ConfigTypes.ModifierSettings

const NoStopping = {}

function NoStopping.start(settings: Settings): () -> ()
	const minSpeed = math.max(settings.minSpeed or 4, 0)
	const grace = math.max(settings.grace or 3, 0)
	const stillFor = math.max(settings.stillFor or 0.75, 0)
	const damage = math.max(settings.damage or 15, 0)
	const every = math.max(settings.every or 0.5, 0.1)

	return EachCharacter.bind(function(character, trove)
		const humanoid = character:WaitForChild("Humanoid", 5)
		const root = character:WaitForChild("HumanoidRootPart", 5)
		if humanoid == nil or not humanoid:IsA("Humanoid") then
			return
		end
		if root == nil or not root:IsA("BasePart") then
			return
		end
		const safeUntil = os.clock() + grace
		local stillSince: number? = nil
		local nextHurt = 0
		trove:Add(RunService.PostSimulation:Connect(function()
			const now = os.clock()
			if humanoid.Health <= 0 or root.AssemblyLinearVelocity.Magnitude >= minSpeed then
				stillSince = nil
				return
			end
			const since = stillSince or now
			stillSince = since
			if now < safeUntil or now - since < stillFor or now < nextHurt then
				return
			end
			nextHurt = now + every
			Framework.CharacterManager:Damage(damage)
		end))
	end)
end

return NoStopping
