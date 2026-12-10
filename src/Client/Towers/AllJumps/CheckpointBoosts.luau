const Players = game:GetService("Players")
const TweenService = game:GetService("TweenService")

const CheckpointPlaces = require("@Client/Towers/AllJumps/CheckpointPlaces")
const Framework = require("@Client/ClientObjects/Framework")

const CharacterManager = Framework.CharacterManager

type V5Kind = {
	name: string,
	speed: boolean,
	default: number,
}

type SavedBoost = {
	data: Framework.BoostData,
	left: number?,
}

type SavedV5Boost = {
	kind: V5Kind,
	left: number,
	value: number,
}

export type Snapshot = {
	boosts: { SavedBoost },
	legacy: { SavedV5Boost },
}

type EncodedTween = { unknown }

type EncodedBoost = {
	type: string,
	mode: string,
	power: number,
	duration: number,
	left: number?,
	timerDecimals: number,
	hideGUI: boolean,
	startTween: EncodedTween,
	endTween: EncodedTween,
	extra: { [string]: unknown },
}

type EncodedV5Boost = {
	name: string,
	left: number,
	value: number,
}

type Encoded = {
	boosts: { EncodedBoost },
	legacy: { EncodedV5Boost },
}

const TIMED_MODE = "Default"
const MINIMUM_LEFT = 0.05
const V5_KINDS: { V5Kind } = {
	{ name = "SpeedBoost", speed = true, default = 16 },
	{ name = "JumpBoost", speed = false, default = 50 },
}
const V5_TICK = 0.1
const V5_RETURN = TweenInfo.new(0.5, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
const INSTANT = TweenInfo.new(0)

local restores = 0

const CheckpointBoosts = {}

const function v5Property(humanoid: Humanoid, kind: V5Kind): number
	return if kind.speed then humanoid.WalkSpeed else humanoid.JumpPower
end

const function setV5Property(humanoid: Humanoid, kind: V5Kind, value: number): ()
	if kind.speed then
		humanoid.WalkSpeed = value
	else
		humanoid.JumpPower = value
	end
end

const function tweenV5Property(
	humanoid: Humanoid,
	kind: V5Kind,
	value: number,
	tweenInfo: TweenInfo
): ()
	const goal = if kind.speed then { WalkSpeed = value } else { JumpPower = value }
	TweenService:Create(humanoid, tweenInfo, goal):Play()
end

const function v5Values(humanoid: Humanoid, kind: V5Kind): { NumberValue }
	const values: { NumberValue } = {}
	for _, child in humanoid:GetChildren() do
		if child.Name == kind.name and child:IsA("NumberValue") then
			table.insert(values, child)
		end
	end
	return values
end

function CheckpointBoosts.capture(humanoid: Humanoid): Snapshot
	const now = os.clock()
	const boosts: { SavedBoost } = {}
	for _, boost in CharacterManager:GetActiveBoosts() do
		if boost.mode ~= TIMED_MODE then
			continue
		end
		const left = if CharacterManager:IsBoostInfinite(boost)
			then nil
			else boost.duration - (now - boost.startTime)
		if left == nil or left >= MINIMUM_LEFT then
			table.insert(boosts, { data = table.clone(boost), left = left })
		end
	end

	const legacy: { SavedV5Boost } = {}
	for _, kind in V5_KINDS do
		local left = 0
		for _, value in v5Values(humanoid, kind) do
			left = math.max(left, value.Value)
		end
		if left >= MINIMUM_LEFT then
			table.insert(legacy, { kind = kind, left = left, value = v5Property(humanoid, kind) })
		end
	end

	return { boosts = boosts, legacy = legacy }
end

const function restoreV6(saved: { SavedBoost }): ()
	const kept: { [string]: boolean } = {}
	for _, boost in saved do
		kept[boost.data.type] = true
	end
	for _, boost in table.clone(CharacterManager:GetActiveBoosts()) do
		if boost.mode == TIMED_MODE and not kept[boost.type] then
			CharacterManager:RemoveBoost(boost)
		end
	end

	const now = os.clock()
	for _, boost in saved do
		const data = table.clone(boost.data)
		data.startTime = now
		data.priority = nil
		data.frame = nil
		data.multiplier = nil
		const left = boost.left
		if left ~= nil then
			data.duration = left
			data.timeLeft = left
		end
		CharacterManager:StartBoost(data)
	end
end

const function countDownV5Async(humanoid: Humanoid, value: NumberValue, kind: V5Kind): ()
	repeat
		task.wait(V5_TICK)
		value.Value -= V5_TICK
	until value.Parent ~= humanoid or value.Value <= 0
	if humanoid.Parent == nil then
		return
	end
	for _, other in v5Values(humanoid, kind) do
		other:Destroy()
	end
	tweenV5Property(humanoid, kind, kind.default, V5_RETURN)
end

const function restoreV5(humanoid: Humanoid, saved: { SavedV5Boost }): ()
	for _, kind in V5_KINDS do
		local boost: SavedV5Boost? = nil
		for _, candidate in saved do
			if candidate.kind == kind then
				boost = candidate
			end
		end
		const values = v5Values(humanoid, kind)

		if boost == nil then
			for _, value in values do
				value:Destroy()
			end
			continue
		end

		setV5Property(humanoid, kind, boost.value)
		tweenV5Property(humanoid, kind, boost.value, INSTANT)
		if #values > 0 then
			for _, value in values do
				value.Value = boost.left
			end
			continue
		end
		const value = Instance.new("NumberValue")
		value.Name = kind.name
		value.Value = boost.left
		value.Parent = humanoid
		task.spawn(countDownV5Async, humanoid, value, kind)
	end
end

const function encodeTween(tweenInfo: TweenInfo): EncodedTween
	return { tweenInfo.Time, tweenInfo.EasingStyle.Name, tweenInfo.EasingDirection.Name }
end

const function decodeTween(value: unknown): TweenInfo
	const list = if type(value) == "table" then value :: { unknown } else {}
	const time = CheckpointPlaces.number(list[1]) or 0
	const style = if type(list[2]) == "string"
		then Enum.EasingStyle:FromName(list[2] :: string)
		else nil
	const direction = if type(list[3]) == "string"
		then Enum.EasingDirection:FromName(list[3] :: string)
		else nil
	return TweenInfo.new(
		math.max(time, 0),
		style or Enum.EasingStyle.Linear,
		direction or Enum.EasingDirection.Out
	)
end

const function plainValues(values: { [string]: unknown }?): { [string]: unknown }
	const kept: { [string]: unknown } = {}
	for key, value in values or {} do
		if
			type(key) == "string"
			and (
				type(value) == "string"
				or type(value) == "boolean"
				or CheckpointPlaces.number(value) ~= nil
			)
		then
			kept[key] = value
		end
	end
	return kept
end

function CheckpointBoosts.encode(snapshot: Snapshot): Encoded
	const boosts: { EncodedBoost } = {}
	for _, boost in snapshot.boosts do
		const data = boost.data
		table.insert(boosts, {
			type = data.type,
			mode = data.mode,
			power = data.power,
			duration = data.duration,
			left = boost.left,
			timerDecimals = data.timerDecimals,
			hideGUI = data.hideGUI,
			startTween = encodeTween(data.startTweenInfo),
			endTween = encodeTween(data.endTweenInfo),
			extra = plainValues(data.extraVariables),
		})
	end
	const legacy: { EncodedV5Boost } = {}
	for _, boost in snapshot.legacy do
		table.insert(legacy, { name = boost.kind.name, left = boost.left, value = boost.value })
	end
	return { boosts = boosts, legacy = legacy }
end

const function decodeBoost(entry: { [string]: unknown }): SavedBoost?
	const kind = entry.type
	const mode = entry.mode
	const power = CheckpointPlaces.number(entry.power)
	const duration = CheckpointPlaces.number(entry.duration)
	if type(kind) ~= "string" or type(mode) ~= "string" or power == nil or duration == nil then
		return nil
	end
	const module = CharacterManager:GetBoostModule(kind)
	if module == nil then
		return nil
	end
	const left = CheckpointPlaces.number(entry.left)
	const extra = if type(entry.extra) == "table" then entry.extra :: { [string]: unknown } else nil
	const data: Framework.BoostData = {
		type = kind,
		mode = mode,
		power = power,
		duration = duration,
		module = module,
		extraVariables = plainValues(extra),
		startTime = os.clock(),
		timeLeft = left or duration,
		infinite = left == nil,
		timerDecimals = CheckpointPlaces.number(entry.timerDecimals) or 1,
		hideGUI = entry.hideGUI == true,
		startTweenInfo = decodeTween(entry.startTween),
		endTweenInfo = decodeTween(entry.endTween),
	}
	return { data = data, left = if left ~= nil then math.max(left, MINIMUM_LEFT) else nil }
end

function CheckpointBoosts.decode(encoded: unknown): Snapshot?
	if type(encoded) ~= "table" then
		return nil
	end
	const values = encoded :: { [string]: unknown }
	const boosts: { SavedBoost } = {}
	if type(values.boosts) == "table" then
		for _, entry in values.boosts :: { unknown } do
			const boost = if type(entry) == "table"
				then decodeBoost(entry :: { [string]: unknown })
				else nil
			if boost ~= nil then
				table.insert(boosts, boost)
			end
		end
	end
	const legacy: { SavedV5Boost } = {}
	if type(values.legacy) == "table" then
		for _, entry in values.legacy :: { unknown } do
			if type(entry) ~= "table" then
				continue
			end
			const fields = entry :: { [string]: unknown }
			const left = CheckpointPlaces.number(fields.left)
			const value = CheckpointPlaces.number(fields.value)
			for _, kind in V5_KINDS do
				if kind.name == fields.name and left ~= nil and value ~= nil then
					table.insert(legacy, { kind = kind, left = left, value = value })
				end
			end
		end
	end
	return { boosts = boosts, legacy = legacy }
end

function CheckpointBoosts.restore(snapshot: Snapshot, character: Model): ()
	restores += 1
	const restore = restores
	task.spawn(function()
		Framework.waitForCharacterSetupAsync(character)
		if restore ~= restores or Players.LocalPlayer.Character ~= character then
			return
		end
		const humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid == nil or humanoid.Health <= 0 then
			return
		end
		restoreV6(snapshot.boosts)
		restoreV5(humanoid, snapshot.legacy)
	end)
end

return CheckpointBoosts
