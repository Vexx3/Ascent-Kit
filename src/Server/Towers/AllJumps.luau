const BlinkServer = require("@ServerNetwork/BlinkServer")
const CheckpointLimits = require("@Shared/Towers/CheckpointLimits")
const PlayerCharacter = require("@Shared/Accounts/PlayerCharacter")
const SessionStore = require("@Server/Accounts/SessionStore")
const TowerTypes = require("@Shared/Towers/TowerTypes")

export type CheckpointState = {
	CharacterCFrame: CFrame,
	CameraCFrame: CFrame,
	LinearVelocity: Vector3,
	AngularVelocity: Vector3,
	HumanoidState: string,
}

type StoredCheckpoint = CheckpointState & {
	towerName: string,
	objects: string?,
}

const KEEP_OBJECTS = 10

const playerCheckpoints: { [Player]: { StoredCheckpoint }? } = {}
local started = false

const AllJumps = {}

const function setCheckpoint(
	player: Player,
	towerName: string,
	state: CheckpointState,
	objects: string?
): ()
	const existing: { StoredCheckpoint }? = playerCheckpoints[player]
	const stack: { StoredCheckpoint } = if existing ~= nil
			and (existing[1] == nil or existing[1].towerName == towerName)
		then existing
		else {}
	playerCheckpoints[player] = stack
	if #stack >= CheckpointLimits.MAX_CHECKPOINTS then
		table.remove(stack, 1)
	end
	table.insert(stack, {
		towerName = towerName,
		CharacterCFrame = state.CharacterCFrame,
		CameraCFrame = state.CameraCFrame,
		LinearVelocity = state.LinearVelocity,
		AngularVelocity = state.AngularVelocity,
		HumanoidState = state.HumanoidState,
		objects = objects,
	})
	const older = stack[#stack - KEEP_OBJECTS]
	if older ~= nil then
		older.objects = nil
	end
end

function AllJumps.clearCheckpoint(player: Player): ()
	playerCheckpoints[player] = nil
end

function AllJumps.checkpoints(player: Player, towerName: string): { StoredCheckpoint }
	const stack: { StoredCheckpoint }? = playerCheckpoints[player]
	if stack == nil or stack[1] == nil or stack[1].towerName ~= towerName then
		return {}
	end
	return table.clone(stack)
end

function AllJumps.restoreCheckpoints(
	player: Player,
	towerName: string,
	checkpoints: { CheckpointState },
	objects: string?
): ()
	const stack: { StoredCheckpoint } = {}
	for index, checkpoint in checkpoints do
		if index > CheckpointLimits.MAX_CHECKPOINTS then
			break
		end
		table.insert(stack, {
			towerName = towerName,
			CharacterCFrame = checkpoint.CharacterCFrame,
			CameraCFrame = checkpoint.CameraCFrame,
			LinearVelocity = checkpoint.LinearVelocity,
			AngularVelocity = checkpoint.AngularVelocity,
			HumanoidState = checkpoint.HumanoidState,
			objects = if index == #checkpoints then objects else nil,
		})
	end
	if #stack > 0 then
		playerCheckpoints[player] = stack
	else
		playerCheckpoints[player] = nil
	end
end

function AllJumps.teleportToCheckpoint(
	session: TowerTypes.PlayerInfo,
	tower: TowerTypes.TowerInfo,
	playDeathSound: boolean?
): boolean
	const character = session.player.Character
	if character == nil then
		return false
	end

	const humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
	const humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoidRootPart == nil or humanoid == nil or not humanoidRootPart:IsA("BasePart") then
		return false
	end

	const stack: { StoredCheckpoint }? = playerCheckpoints[session.player]
	local checkpoint: StoredCheckpoint? = if stack ~= nil then stack[#stack] else nil
	if checkpoint ~= nil and checkpoint.towerName ~= session.currentTower then
		AllJumps.clearCheckpoint(session.player)
		checkpoint = nil
	end

	PlayerCharacter.detach(character)
	if checkpoint ~= nil then
		humanoidRootPart.CFrame = checkpoint.CharacterCFrame
		humanoidRootPart.AssemblyLinearVelocity = checkpoint.LinearVelocity
		humanoidRootPart.AssemblyAngularVelocity = checkpoint.AngularVelocity

		const stateType = checkpoint.HumanoidState
		if stateType == "Jumping" or stateType == "Seated" then
			humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
		else
			const state = Enum.HumanoidStateType:FromName(stateType)
			if state ~= nil then
				humanoid:ChangeState(state)
			end
		end
	else
		humanoidRootPart.CFrame = PlayerCharacter.spawnCFrame(tower.spawnLocation)
		humanoidRootPart.AssemblyLinearVelocity = Vector3.zero
		humanoidRootPart.AssemblyAngularVelocity = Vector3.zero
	end

	BlinkServer.AllJumpsRestoreState.Fire(session.player, {
		Character = character,
		CharacterCFrame = humanoidRootPart.CFrame,
		CameraCFrame = if checkpoint ~= nil then checkpoint.CameraCFrame else nil,
		LinearVelocity = humanoidRootPart.AssemblyLinearVelocity,
		AngularVelocity = humanoidRootPart.AssemblyAngularVelocity,
		HumanoidState = humanoid:GetState().Name,
		FromCheckpoint = checkpoint ~= nil,
		PlayDeathSound = playDeathSound == true,
	})
	return true
end

const function captureCheckpoint(player: Player, clientState: CheckpointState, objects: string?): ()
	const session = SessionStore.get(player)
	if
		session == nil
		or session.currentTower == ""
		or (session.mode ~= "AllJumps" and session.mode ~= "Practice")
		or session.isLoadingTower
		or session.awaitingReady
	then
		return
	end

	const character = player.Character
	const root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
	const humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
	if root == nil or not root:IsA("BasePart") or humanoid == nil or humanoid.Health <= 0 then
		return
	end

	setCheckpoint(player, session.currentTower, {
		CharacterCFrame = root.CFrame,
		CameraCFrame = clientState.CameraCFrame,
		LinearVelocity = root.AssemblyLinearVelocity,
		AngularVelocity = root.AssemblyAngularVelocity,
		HumanoidState = humanoid:GetState().Name,
	}, objects)
end

function AllJumps.start(): ()
	if started then
		return
	end
	started = true

	BlinkServer.AllJumpsSetCheckpoint.On(captureCheckpoint)
	BlinkServer.AllJumpsRemoveCheckpoint.On(function(player)
		const stack: { StoredCheckpoint }? = playerCheckpoints[player]
		if stack ~= nil then
			table.remove(stack)
		end
	end)
end

return AllJumps
