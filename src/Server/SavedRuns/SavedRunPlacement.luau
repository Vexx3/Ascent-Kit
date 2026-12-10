const Workspace = game:GetService("Workspace")

const AccountTypes = require("@Shared/Accounts/AccountTypes")
const AllJumps = require("@Server/Towers/AllJumps")
const TowerRegistry = require("@Server/Towers/TowerRegistry")
const TowerTypes = require("@Shared/Towers/TowerTypes")
const TowersConfig = require("@Config/Towers")

type SavedRun = AccountTypes.SavedRun
type SavedRunState = AccountTypes.SavedRunState
type TowerInfo = TowerTypes.TowerInfo

type Record = {
	anchor: CFrame,
	base: Vector3,
	size: Vector3,
	layout: { Vector3 },
}

const MAX_LAYOUT = 256
const SAME_CHECKPOINT = 2
const MOVED_CHECKPOINT = 8
const SAME_BOX = 1
const PASSED_HEIGHT = 4
const BURIED_PROBE = Vector3.new(1, 1, 1)

const SavedRunPlacement = {}

const function anchorOf(towerName: string): CFrame
	const tower = TowerRegistry.get(towerName)
	return if tower ~= nil then tower.spawnLocation.CFrame else CFrame.identity
end

const function footprintOf(towerName: string): (Vector3, Vector3)
	const low, high = TowerRegistry.box(towerName)
	if low == nil or high == nil then
		return Vector3.zero, Vector3.zero
	end
	const size = high - low
	return Vector3.new((low.X + high.X) / 2, low.Y, (low.Z + high.Z) / 2),
		Vector3.new(math.min(size.X, size.Z), size.Y, math.max(size.X, size.Z))
end

const function layoutOf(tower: TowerInfo): { Vector3 }
	const layout: { Vector3 } = {}
	if #tower.checkpoints > MAX_LAYOUT then
		return layout
	end
	const anchor = tower.spawnLocation.CFrame
	for _, checkpoint in tower.checkpoints do
		const point = anchor:PointToObjectSpace(checkpoint.Position)
		table.insert(layout, point)
	end
	return layout
end

const function changeOf(towerName: string, state: SavedRunState): (CFrame, boolean)
	if state.towerName == "" then
		return CFrame.identity, false
	end
	const spawnMove = anchorOf(towerName) * state.anchor:Inverse()
	const base, size = footprintOf(towerName)
	if size == Vector3.zero then
		return spawnMove, false
	end
	const stayed = (state.base - base).Magnitude
	const followed = ((spawnMove * state.base) - base).Magnitude
	const move = if stayed <= followed then CFrame.identity else spawnMove
	const rebuilt = math.min(stayed, followed) > SAME_BOX
		or (state.size - size).Magnitude > SAME_BOX
	return move, rebuilt
end

const function burialFilter(tower: TowerInfo): OverlapParams
	const parts: { Instance } = {}
	for _, child in tower.folder:GetChildren() do
		if child ~= tower.clientObjects then
			table.insert(parts, child)
		end
	end
	const params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = parts
	params.RespectCanCollide = true
	params.MaxParts = 1
	return params
end

const function placedCheckpoints(
	towerName: string,
	state: SavedRunState,
	move: CFrame,
	rebuilt: boolean
): ({ AllJumps.CheckpointState }, string?)
	const tower = TowerRegistry.get(towerName)
	const params = if rebuilt and tower ~= nil then burialFilter(tower) else nil
	const placed: { AllJumps.CheckpointState } = {}
	local objects: string? = nil
	for index, checkpoint in state.checkpoints do
		const character = move * checkpoint.character
		const position = character.Position
		if
			TowerRegistry.isWithinReach(towerName, position)
			and (
				params == nil
				or #Workspace:GetPartBoundsInBox(CFrame.new(position), BURIED_PROBE, params)
					== 0
			)
		then
			table.insert(placed, {
				CharacterCFrame = character,
				CameraCFrame = move * checkpoint.camera,
				LinearVelocity = move:VectorToWorldSpace(checkpoint.velocity),
				AngularVelocity = move:VectorToWorldSpace(checkpoint.spin),
				HumanoidState = checkpoint.state,
			})
			-- Only the newest saved checkpoint carries a snapshot of the tower's objects.
			if index == #state.checkpoints and state.objects ~= "" then
				objects = state.objects
			end
		end
	end
	return placed, objects
end

--[=[
	The next tower checkpoint the run must reach. Rebuilt checkpoints change
	what the saved number means, and an out-of-order win kicks, so the run is
	credited with those it passed that still stand, and those below it.
]=]
const function towerCheckpointOf(
	towerName: string,
	state: SavedRunState,
	move: CFrame,
	placed: { AllJumps.CheckpointState }
): number
	const tower = TowerRegistry.get(towerName)
	if tower == nil then
		return 1
	end
	const count = tower.checkpointCount
	const saved = math.clamp(state.towerCheckpoint, 1, count + 1)
	const layout = state.layout
	if state.towerName == "" or #layout == 0 then
		return saved
	end
	const worldFrame = move * state.anchor
	const positions: { Vector3 } = {}
	for index, point in layout do
		positions[index] = worldFrame * point
	end

	local unchanged = #layout == count
	if unchanged then
		for index, checkpoint in tower.checkpoints do
			if (positions[index] - checkpoint.Position).Magnitude > SAME_CHECKPOINT then
				unchanged = false
				break
			end
		end
	end
	if unchanged then
		return saved
	end

	local credited = 0
	const passed = math.min(state.towerCheckpoint - 1, #layout)
	for index, checkpoint in tower.checkpoints do
		for old = 1, passed do
			if (positions[old] - checkpoint.Position).Magnitude <= MOVED_CHECKPOINT then
				credited = index
				break
			end
		end
	end
	const last = placed[#placed]
	if last ~= nil then
		const height = last.CharacterCFrame.Position.Y + PASSED_HEIGHT
		for index, checkpoint in tower.checkpoints do
			if checkpoint.Position.Y > height then
				break
			end
			credited = math.max(credited, index)
		end
	end
	return credited + 1
end

function SavedRunPlacement.towerOf(run: SavedRun, state: SavedRunState): (string?, number)
	const saved = state.towerName
	if run.rushCount > 0 then
		const rush = TowersConfig.rushes[run.tower]
		if rush == nil then
			return nil, 0
		end
		const reached = rush.towers[run.rushIndex]
		if saved == "" or reached == saved then
			return reached, run.rushIndex
		end
		const index = table.find(rush.towers, saved)
		if index == nil then
			return nil, 0
		end
		return saved, index
	end
	if TowersConfig.towers[run.tower] ~= nil or TowerRegistry.get(run.tower) ~= nil then
		return run.tower, 0
	end
	return nil, 0
end

function SavedRunPlacement.record(towerName: string): Record
	const tower = TowerRegistry.get(towerName)
	const base, size = footprintOf(towerName)
	return {
		anchor = anchorOf(towerName),
		base = base,
		size = size,
		layout = if tower ~= nil then layoutOf(tower) else {},
	}
end

function SavedRunPlacement.place(
	towerName: string,
	state: SavedRunState
): ({ AllJumps.CheckpointState }, number, string?)
	const move, rebuilt = changeOf(towerName, state)
	const checkpoints, objects = placedCheckpoints(towerName, state, move, rebuilt)
	return checkpoints, towerCheckpointOf(towerName, state, move, checkpoints), objects
end

return SavedRunPlacement
