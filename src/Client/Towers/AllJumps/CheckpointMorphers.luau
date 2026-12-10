const CheckpointPlaces = require("@Client/Towers/AllJumps/CheckpointPlaces")
const ClientObjects = require("@Client/ClientObjects")
const Framework = require("@Client/ClientObjects/Framework")

type SavedMorpher = {
	button: Framework.MorpherButton?,
	elapsed: number?,
}

type SavedCache = {
	cache: Framework.MorpherCache,
	morphers: { [string]: SavedMorpher },
}

export type Snapshot = { SavedCache }

type Encoded = { [string]: number | boolean }

const CheckpointMorphers = {}

function CheckpointMorphers.capture(): Snapshot
	const snapshot: Snapshot = {}
	const now = os.clock()
	for _, scope in ClientObjects.getScopes() do
		const cache = Framework.morpherCache(scope)
		if cache == nil then
			continue
		end
		const morphers: { [string]: SavedMorpher } = {}
		for id in cache.morpherButtons do
			const button = cache.currentMorpherButtons[id]
			const timer = if button ~= nil then button.timerData else nil
			morphers[id] = {
				button = button,
				elapsed = if timer ~= nil then now - timer.startTime else nil,
			}
		end
		table.insert(snapshot, { cache = cache, morphers = morphers })
	end
	return snapshot
end

function CheckpointMorphers.restore(snapshot: Snapshot): ()
	const now = os.clock()
	for _, saved in snapshot do
		const cache = saved.cache
		for id, morpher in saved.morphers do
			if cache.morpherButtons[id] == nil then
				continue
			end
			const current = cache.currentMorpherButtons[id]
			const button = morpher.button

			if button == nil then
				const timer = if current ~= nil then current.timerData else nil
				if timer ~= nil then
					timer.startTime = -math.huge
				end
				continue
			end

			const activate = button.activate
			if activate == nil then
				continue
			end
			if current ~= button then
				activate()
			end
			const timer = button.timerData
			const elapsed = morpher.elapsed
			if timer ~= nil and elapsed ~= nil then
				timer.startTime = now - elapsed
			end
		end
	end
end

const function buttonPlaces(
	cache: Framework.MorpherCache,
	frame: CFrame
): ({ Framework.MorpherButton }, { string })
	const buttons: { Framework.MorpherButton } = {}
	const positions: { Vector3 } = {}
	for _, list in cache.morpherButtons do
		for _, button in list do
			const model = button.button
			if model ~= nil then
				table.insert(buttons, button)
				table.insert(positions, model:GetPivot().Position)
			end
		end
	end
	return buttons, CheckpointPlaces.keys(positions, frame)
end

function CheckpointMorphers.encode(snapshot: Snapshot, frame: CFrame): Encoded
	const encoded: Encoded = {}
	for _, saved in snapshot do
		const buttons, places = buttonPlaces(saved.cache, frame)
		for _, morpher in saved.morphers do
			const index = if morpher.button ~= nil then table.find(buttons, morpher.button) else nil
			if index ~= nil then
				encoded[places[index]] = morpher.elapsed or true
			end
		end
	end
	return encoded
end

function CheckpointMorphers.decode(encoded: unknown, frame: CFrame): Snapshot?
	if type(encoded) ~= "table" then
		return nil
	end
	const morphed = encoded :: { [string]: unknown }
	const snapshot = CheckpointMorphers.capture()
	for _, saved in snapshot do
		const buttons, places = buttonPlaces(saved.cache, frame)
		for id in saved.morphers do
			saved.morphers[id] = { button = nil, elapsed = nil }
		end
		for index, button in buttons do
			const value = morphed[places[index]]
			if value == nil then
				continue
			end
			for id, list in saved.cache.morpherButtons do
				if table.find(list, button) ~= nil then
					saved.morphers[id] =
						{ button = button, elapsed = CheckpointPlaces.number(value) }
				end
			end
		end
	end
	return snapshot
end

return CheckpointMorphers
