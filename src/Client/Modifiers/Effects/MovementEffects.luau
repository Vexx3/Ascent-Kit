const RunService = game:GetService("RunService")
const Workspace = game:GetService("Workspace")

const ConfigTypes = require("@Shared/ConfigTypes")
const EachCharacter = require("@Client/Modifiers/EachCharacter")
const PlayerModule = require("@Client/PlayerModule")
const WarnOnce = require("@Client/UI/WarnOnce")

type Settings = ConfigTypes.ModifierSettings

type MoveFunction = (player: Player, direction: Vector3, relativeToCamera: boolean) -> ()

type Controls = {
	moveFunction: MoveFunction,
}

type PlayerModule = {
	GetControls: (self: PlayerModule) -> Controls,
}

const warnMissing = WarnOnce.forPrefix("MovementEffects:")

const MovementEffects = {}

const function findControls(): Controls?
	const loaded = PlayerModule.find()
	if loaded == nil then
		return nil
	end
	const found, controls = pcall(function()
		return (loaded :: PlayerModule):GetControls()
	end)
	return if found
			and controls ~= nil
			and type(controls.moveFunction) == "function"
		then controls
		else nil
end

function MovementEffects.invertedMovement(_settings: Settings): () -> ()
	const controls = findControls()
	if controls == nil then
		warnMissing(
			"PlayerModule",
			"PlayerModule has no control module to invert, so Inverted Movement does nothing."
		)
		return function() end
	end
	const original = controls.moveFunction
	const function inverted(player: Player, direction: Vector3, relativeToCamera: boolean): ()
		original(player, -direction, relativeToCamera)
	end
	controls.moveFunction = inverted
	return function()
		if controls.moveFunction == inverted then
			controls.moveFunction = original
		end
	end
end

function MovementEffects.lowGravity(settings: Settings): () -> ()
	const lifted = 1 - math.clamp(settings.scale or 0.5, 0, 1)
	return EachCharacter.bind(function(character, trove)
		const root = character:WaitForChild("HumanoidRootPart", 5)
		if root == nil or not root:IsA("BasePart") then
			return
		end
		const attachment = trove:Add(Instance.new("Attachment"))
		attachment.Name = "AscentLowGravity"
		attachment.Parent = root
		const force = trove:Add(Instance.new("VectorForce"))
		force.Name = "AscentLowGravity"
		force.Attachment0 = attachment
		force.RelativeTo = Enum.ActuatorRelativeTo.World
		force.ApplyAtCenterOfMass = true
		force.Parent = root
		trove:Add(RunService.PreSimulation:Connect(function()
			force.Force = Vector3.yAxis * root.AssemblyMass * Workspace.Gravity * lifted
		end))
	end)
end

return MovementEffects
