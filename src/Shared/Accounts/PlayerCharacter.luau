const Players = game:GetService("Players")
const StarterPlayer = game:GetService("StarterPlayer")

const ProjectConfig = require("@Config/Project")

const HIP_OFFSET = CFrame.new(0, ProjectConfig.teleportHeight, 0)

const PlayerCharacter = {}

function PlayerCharacter.getPlayerFromPart(hit: BasePart): Player?
	const character = hit.Parent
	if character == nil or not character:IsA("Model") then
		return nil
	end

	if character:FindFirstChildOfClass("Humanoid") == nil then
		return nil
	end

	return Players:GetPlayerFromCharacter(character)
end

function PlayerCharacter.isAlive(character: Model?): boolean
	if character == nil then
		return false
	end

	const humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

function PlayerCharacter.spawnCFrame(spawnPart: BasePart): CFrame
	return spawnPart.CFrame * HIP_OFFSET
end

function PlayerCharacter.teleportToPartAsync(player: Player, destination: BasePart): ()
	const character = player.Character or player.CharacterAdded:Wait()
	character:PivotTo(PlayerCharacter.spawnCFrame(destination))
end

function PlayerCharacter.respawnAndTeleportAsync(player: Player, spawnPart: BasePart): ()
	player:LoadCharacterAsync()

	const character = player.Character or player.CharacterAdded:Wait()
	if const forceField = character:FindFirstChildWhichIsA("ForceField") then
		forceField:Destroy()
	end

	PlayerCharacter.teleportToPartAsync(player, spawnPart)
end

const function partsOf(joint: Instance): (Instance?, Instance?)
	if joint:IsA("JointInstance") or joint:IsA("WeldConstraint") then
		return joint.Part0, joint.Part1
	end
	if joint:IsA("Constraint") then
		const first, second = joint.Attachment0, joint.Attachment1
		return if first ~= nil then first.Parent else nil,
			if second ~= nil then second.Parent else nil
	end
	return nil, nil
end

function PlayerCharacter.detach(character: Model): boolean
	local detached = false
	for _, part in character:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		for _, joint in part:GetJoints() do
			const first, second = partsOf(joint)
			const outside = (first ~= nil and not first:IsDescendantOf(character))
				or (second ~= nil and not second:IsDescendantOf(character))
			if outside then
				joint:Destroy()
				detached = true
			end
		end
	end
	const humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid ~= nil and humanoid.SeatPart ~= nil then
		humanoid.Sit = false
		detached = true
	end
	return detached
end

function PlayerCharacter.resetHumanoidState(humanoid: Humanoid): ()
	humanoid.Sit = false
	humanoid.PlatformStand = false
	humanoid.AutoRotate = true
	humanoid.Jump = false
end

function PlayerCharacter.resetAndTeleportAsync(player: Player, spawnPart: BasePart): ()
	if not PlayerCharacter.isAlive(player.Character) then
		PlayerCharacter.respawnAndTeleportAsync(player, spawnPart)
		return
	end

	const character = player.Character
	assert(character ~= nil, "A live restart requires a character")
	const humanoid = character:FindFirstChildOfClass("Humanoid")
	assert(humanoid ~= nil, "A live restart requires a humanoid")
	humanoid:UnequipTools()
	PlayerCharacter.resetHumanoidState(humanoid)
	humanoid.WalkSpeed = StarterPlayer.CharacterWalkSpeed
	humanoid.UseJumpPower = StarterPlayer.CharacterUseJumpPower
	humanoid.JumpPower = StarterPlayer.CharacterJumpPower
	humanoid.JumpHeight = StarterPlayer.CharacterJumpHeight
	humanoid.Health = humanoid.MaxHealth
	PlayerCharacter.detach(character)
	character:PivotTo(PlayerCharacter.spawnCFrame(spawnPart))
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.AssemblyLinearVelocity = Vector3.zero
			descendant.AssemblyAngularVelocity = Vector3.zero
		end
	end
end

return PlayerCharacter
