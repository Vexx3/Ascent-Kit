const CheckpointPlaces = require("@Client/Towers/AllJumps/CheckpointPlaces")
const ClientObjects = require("@Client/ClientObjects")
const Framework = require("@Client/ClientObjects/Framework")

type SavedSpawner = {
	spawner: Instance,
	spawn: () -> (),
	pivot: CFrame?,
}

type SavedBox = {
	box: PVInstance,
	pivot: CFrame,
	parent: Instance?,
}

export type Snapshot = {
	spawners: { SavedSpawner },
	boxes: { SavedBox },
}

type Encoded = {
	spawners: { [string]: { number } | boolean },
	boxes: { [string]: { number } },
}

const BOX_NAME = "Pushbox"
const BOX_SELECTOR = "#Pushbox"

const CheckpointPushboxes = {}

const function firstBox(parent: Instance): PVInstance?
	for _, child in parent:GetChildren() do
		if child.Name == BOX_NAME and child:IsA("PVInstance") then
			return child
		end
	end
	return nil
end

const function place(box: PVInstance, pivot: CFrame): ()
	box:PivotTo(pivot)
	const parts: { Instance } = if box:IsA("BasePart") then { box } else box:GetDescendants()
	for _, part in parts do
		if part:IsA("BasePart") then
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
		end
	end
end

function CheckpointPushboxes.capture(): Snapshot
	const spawners: { SavedSpawner } = {}
	const counted: { [Instance]: boolean } = {}
	for _, scope in ClientObjects.getScopes() do
		const cache = Framework.pushboxSpawners(scope)
		if cache == nil then
			continue
		end
		for spawner, spawn in cache do
			counted[spawner] = true
			const box = firstBox(spawner)
			table.insert(spawners, {
				spawner = spawner,
				spawn = spawn,
				pivot = if box ~= nil then box:GetPivot() else nil,
			})
		end
	end

	const boxes: { SavedBox } = {}
	const boxCounts: { [Instance]: number } = {}
	for _, root in { ClientObjects.getObjectRoots() } do
		for _, box in root:QueryDescendants(BOX_SELECTOR) do
			const parent = box.Parent
			if parent == nil or counted[parent] or not box:IsA("PVInstance") then
				continue
			end
			boxCounts[parent] = (boxCounts[parent] or 0) + 1
			table.insert(boxes, {
				box = box,
				pivot = box:GetPivot(),
				parent = parent,
			})
		end
	end
	for _, saved in boxes do
		if saved.parent ~= nil and boxCounts[saved.parent] > 1 then
			saved.parent = nil
		end
	end

	return { spawners = spawners, boxes = boxes }
end

function CheckpointPushboxes.restore(snapshot: Snapshot): ()
	for _, saved in snapshot.spawners do
		if saved.spawner.Parent == nil then
			continue
		end
		local box = firstBox(saved.spawner)
		const pivot = saved.pivot
		if pivot == nil then
			if box ~= nil then
				box:Destroy()
			end
			continue
		end
		if box == nil then
			saved.spawn()
			box = firstBox(saved.spawner)
		end
		if box ~= nil then
			place(box, pivot)
		end
	end

	for _, saved in snapshot.boxes do
		local box: PVInstance? = saved.box
		const parent = saved.parent
		if box ~= nil and box.Parent == nil then
			box = if parent ~= nil and parent.Parent ~= nil then firstBox(parent) else nil
		end
		if box ~= nil then
			place(box, saved.pivot)
		end
	end
end

const function placeOf(instance: Instance): Vector3
	return if instance:IsA("PVInstance") then instance:GetPivot().Position else Vector3.zero
end

const function spawnerPlaces(snapshot: Snapshot, frame: CFrame): { string }
	const positions: { Vector3 } = {}
	for _, saved in snapshot.spawners do
		table.insert(positions, placeOf(saved.spawner))
	end
	return CheckpointPlaces.keys(positions, frame)
end

const function boxPlaces(snapshot: Snapshot, frame: CFrame): { string }
	const positions: { Vector3 } = {}
	for _, saved in snapshot.boxes do
		const parent = saved.box.Parent or saved.parent
		table.insert(positions, if parent ~= nil then placeOf(parent) else Vector3.zero)
	end
	return CheckpointPlaces.keys(positions, frame)
end

function CheckpointPushboxes.encode(snapshot: Snapshot, frame: CFrame): Encoded
	const encoded: Encoded = { spawners = {}, boxes = {} }
	for index, key in spawnerPlaces(snapshot, frame) do
		const pivot = snapshot.spawners[index].pivot
		encoded.spawners[key] = if pivot ~= nil
			then CheckpointPlaces.encodeCFrame(pivot, frame)
			else false
	end
	for index, key in boxPlaces(snapshot, frame) do
		encoded.boxes[key] = CheckpointPlaces.encodeCFrame(snapshot.boxes[index].pivot, frame)
	end
	return encoded
end

function CheckpointPushboxes.decode(encoded: unknown, frame: CFrame): Snapshot?
	if type(encoded) ~= "table" then
		return nil
	end
	const values = encoded :: { [string]: unknown }
	const spawners = if type(values.spawners) == "table"
		then values.spawners :: { [string]: unknown }
		else {}
	const boxes = if type(values.boxes) == "table"
		then values.boxes :: { [string]: unknown }
		else {}

	const snapshot = CheckpointPushboxes.capture()
	for index, key in spawnerPlaces(snapshot, frame) do
		const value = spawners[key]
		const saved = snapshot.spawners[index]
		if value == false then
			saved.pivot = nil
		elseif value ~= nil then
			saved.pivot = CheckpointPlaces.decodeCFrame(value, frame) or saved.pivot
		end
	end
	for index, key in boxPlaces(snapshot, frame) do
		const pivot = CheckpointPlaces.decodeCFrame(boxes[key], frame)
		if pivot ~= nil then
			snapshot.boxes[index].pivot = pivot
		end
	end
	return snapshot
end

return CheckpointPushboxes
