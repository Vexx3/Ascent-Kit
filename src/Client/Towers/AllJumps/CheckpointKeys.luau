const CheckpointPlaces = require("@Client/Towers/AllJumps/CheckpointPlaces")
const ClientObjects = require("@Client/ClientObjects")
const Framework = require("@Client/ClientObjects/Framework")

type SavedKey = {
	held: boolean,
	used: boolean,
	elapsed: number?,
}

type SavedCache = {
	cache: Framework.KeyCache,
	keys: { [string]: SavedKey },
	doors: { [string]: boolean },
}

export type Snapshot = { SavedCache }

type Encoded = {
	keys: { [string]: { held: boolean, used: boolean, elapsed: number? } },
	doors: { [string]: boolean },
}

const RESTORED_KEY = "restored"

const CheckpointKeys = {}

function CheckpointKeys.capture(): Snapshot
	const snapshot: Snapshot = {}
	const now = os.clock()
	for _, scope in ClientObjects.getScopes() do
		const cache = Framework.keyCache(scope)
		if cache == nil then
			continue
		end
		const keys: { [string]: SavedKey } = {}
		for id, key in cache.keys do
			const data = if key ~= nil then key.__private else nil
			if data == nil then
				continue
			end
			const start = data.startTimer
			keys[id] = {
				held = data.active and not data.used,
				used = data.used,
				elapsed = if data.active and start ~= nil then now - start else nil,
			}
		end
		const doors: { [string]: boolean } = {}
		for id, door in cache.doors do
			const data = if door ~= nil then door.__private else nil
			if data ~= nil then
				doors[id] = data.unlocked
			end
		end
		table.insert(snapshot, { cache = cache, keys = keys, doors = doors })
	end
	return snapshot
end

const function spendKey(key: Framework.Key): ()
	const data = key.__private
	if data == nil then
		return
	end
	if data.active then
		data.returnKey(key)
	end
	data.used = true
	key.hitbox.CanTouch = false
	const instance = key.instance
	if instance ~= nil then
		key.instance = nil
		instance:Destroy()
	end
end

function CheckpointKeys.restore(snapshot: Snapshot): ()
	const now = os.clock()
	for _, saved in snapshot do
		const cache = saved.cache
		for id, savedKey in saved.keys do
			const key = cache.keys[id]
			const data = if key ~= nil then key.__private else nil
			if key == nil or data == nil or data.used or key.instance == nil then
				continue
			end

			if savedKey.used then
				spendKey(key)
				continue
			end
			if not savedKey.held then
				if data.active then
					data.returnKey(key)
				end
				continue
			end

			if not data.active then
				data.active = true
				data.cooldown = false
				table.insert(cache.activeKeys, id)
				if key.config.Timer > 0 then
					key.timerBillboard.Enabled = true
				end
			end
			const elapsed = savedKey.elapsed
			if elapsed ~= nil then
				data.startTimer = now - elapsed
			end
		end

		for id, open in saved.doors do
			const door = cache.doors[id]
			const data = if door ~= nil then door.__private else nil
			if not open or door == nil or data == nil or data.unlocked then
				continue
			end
			while #data.usedKeys < door.config.RequiredKeys do
				table.insert(data.usedKeys, RESTORED_KEY)
			end
			data.unlockDoor(door)
		end
	end
end

const function keyPlaces(cache: Framework.KeyCache, frame: CFrame): ({ string }, { string })
	const ids: { string } = {}
	const positions: { Vector3 } = {}
	for id, key in cache.keys do
		if key ~= nil then
			table.insert(ids, id)
			table.insert(positions, key.originalCFrame.Position)
		end
	end
	return ids, CheckpointPlaces.keys(positions, frame)
end

const function doorPlaces(cache: Framework.KeyCache, frame: CFrame): ({ string }, { string })
	const ids: { string } = {}
	const positions: { Vector3 } = {}
	for id, door in cache.doors do
		if door ~= nil then
			table.insert(ids, id)
			table.insert(positions, door.hitbox.Position)
		end
	end
	return ids, CheckpointPlaces.keys(positions, frame)
end

function CheckpointKeys.encode(snapshot: Snapshot, frame: CFrame): Encoded
	const encoded: Encoded = { keys = {}, doors = {} }
	for _, saved in snapshot do
		const ids, places = keyPlaces(saved.cache, frame)
		for index, id in ids do
			const key = saved.keys[id]
			if key ~= nil then
				encoded.keys[places[index]] =
					{ held = key.held, used = key.used, elapsed = key.elapsed }
			end
		end
		const doorIds, doorKeys = doorPlaces(saved.cache, frame)
		for index, id in doorIds do
			const open = saved.doors[id]
			if open ~= nil then
				encoded.doors[doorKeys[index]] = open
			end
		end
	end
	return encoded
end

function CheckpointKeys.decode(encoded: unknown, frame: CFrame): Snapshot?
	if type(encoded) ~= "table" then
		return nil
	end
	const values = encoded :: { [string]: unknown }
	const keys = if type(values.keys) == "table" then values.keys :: { [string]: unknown } else {}
	const doors = if type(values.doors) == "table"
		then values.doors :: { [string]: unknown }
		else {}

	const snapshot = CheckpointKeys.capture()
	for _, saved in snapshot do
		const ids, places = keyPlaces(saved.cache, frame)
		for index, id in ids do
			const entry = keys[places[index]]
			const fields: { [string]: unknown } = if type(entry) == "table"
				then entry :: { [string]: unknown }
				else {}
			saved.keys[id] = {
				held = fields.held == true,
				used = fields.used == true,
				elapsed = CheckpointPlaces.number(fields.elapsed),
			}
		end
		const doorIds, doorKeys = doorPlaces(saved.cache, frame)
		for index, id in doorIds do
			saved.doors[id] = doors[doorKeys[index]] == true
		end
	end
	return snapshot
end

return CheckpointKeys
