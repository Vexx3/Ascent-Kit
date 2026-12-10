const HttpService = game:GetService("HttpService")

const CheckpointBoosts = require("@Client/Towers/AllJumps/CheckpointBoosts")
const CheckpointButtons = require("@Client/Towers/AllJumps/CheckpointButtons")
const CheckpointKeys = require("@Client/Towers/AllJumps/CheckpointKeys")
const CheckpointLighting = require("@Client/Towers/AllJumps/CheckpointLighting")
const CheckpointMorphers = require("@Client/Towers/AllJumps/CheckpointMorphers")
const CheckpointPushboxes = require("@Client/Towers/AllJumps/CheckpointPushboxes")

export type TowerState = {
	buttons: CheckpointButtons.Snapshot?,
	lighting: CheckpointLighting.Snapshot?,
	boosts: CheckpointBoosts.Snapshot?,
	keys: CheckpointKeys.Snapshot?,
	morphers: CheckpointMorphers.Snapshot?,
	pushboxes: CheckpointPushboxes.Snapshot?,
}

const VERSION = 2
const MAX_LENGTH = 4096

const CheckpointCodec = {}

function CheckpointCodec.capture(humanoid: Humanoid): TowerState
	return {
		buttons = CheckpointButtons.capture(),
		lighting = CheckpointLighting.capture(),
		boosts = CheckpointBoosts.capture(humanoid),
		keys = CheckpointKeys.capture(),
		morphers = CheckpointMorphers.capture(),
		pushboxes = CheckpointPushboxes.capture(),
	}
end

function CheckpointCodec.encode(state: TowerState, frame: CFrame): string?
	const buttons = state.buttons
	const lighting = state.lighting
	const boosts = state.boosts
	const keys = state.keys
	const morphers = state.morphers
	const pushboxes = state.pushboxes
	const encoded, text = pcall(function(): string
		return HttpService:JSONEncode({
			v = VERSION,
			buttons = if buttons ~= nil then CheckpointButtons.encode(buttons, frame) else nil,
			lighting = if lighting ~= nil then CheckpointLighting.encode(lighting) else nil,
			boosts = if boosts ~= nil then CheckpointBoosts.encode(boosts) else nil,
			keys = if keys ~= nil then CheckpointKeys.encode(keys, frame) else nil,
			morphers = if morphers ~= nil then CheckpointMorphers.encode(morphers, frame) else nil,
			pushboxes = if pushboxes ~= nil
				then CheckpointPushboxes.encode(pushboxes, frame)
				else nil,
		})
	end)
	if not encoded or #text > MAX_LENGTH then
		return nil
	end
	return text
end

function CheckpointCodec.decode(text: string, frame: CFrame): TowerState?
	const decoded, value = pcall(function(): unknown
		return HttpService:JSONDecode(text)
	end)
	if not decoded or type(value) ~= "table" then
		return nil
	end
	const data = value :: { [string]: unknown }
	if data.v ~= VERSION then
		return nil
	end
	return {
		buttons = CheckpointButtons.decode(data.buttons, frame),
		lighting = CheckpointLighting.decode(data.lighting),
		boosts = CheckpointBoosts.decode(data.boosts),
		keys = CheckpointKeys.decode(data.keys, frame),
		morphers = CheckpointMorphers.decode(data.morphers, frame),
		pushboxes = CheckpointPushboxes.decode(data.pushboxes, frame),
	}
end

return CheckpointCodec
