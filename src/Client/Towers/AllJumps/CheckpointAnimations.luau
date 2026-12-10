--[=[
	What a checkpoint remembers of the character's animations. A teleport fires
	no Humanoid event the Animate script acts on, so restored tracks play over
	its own until it catches up; its own are never stopped, or it would not
	start them again.
]=]

const Trove = require("@Packages/trove")

type SavedTrack = {
	animationId: string,
	timePosition: number,
	speed: number,
	weight: number,
	priority: Enum.AnimationPriority,
	looped: boolean,
}

export type Snapshot = { SavedTrack }

const LIFTED: { [Enum.AnimationPriority]: Enum.AnimationPriority } = {
	[Enum.AnimationPriority.Core] = Enum.AnimationPriority.Movement,
	[Enum.AnimationPriority.Idle] = Enum.AnimationPriority.Action,
	[Enum.AnimationPriority.Movement] = Enum.AnimationPriority.Action2,
	[Enum.AnimationPriority.Action] = Enum.AnimationPriority.Action3,
}
const SETTLE_SECONDS = 0.2
const HANDOVER_FADE = 0.1

const restored: { [AnimationTrack]: Enum.AnimationPriority? } = {}
const trove = Trove.new()

const CheckpointAnimations = {}

const function retire(track: AnimationTrack, fade: number): ()
	restored[track] = nil
	track:Stop(fade)
	task.delay(fade, function()
		track:Destroy()
	end)
end

const function retireAll(fade: number): ()
	trove:Clean()
	for track in restored do
		retire(track, fade)
	end
end

function CheckpointAnimations.capture(humanoid: Humanoid): Snapshot
	const snapshot: Snapshot = {}
	const animator = humanoid:FindFirstChildOfClass("Animator")
	if animator == nil then
		return snapshot
	end
	for _, track in animator:GetPlayingAnimationTracks() do
		if track.WeightTarget <= 0 then
			continue
		end
		table.insert(snapshot, {
			animationId = track.Animation.AnimationId,
			timePosition = track.TimePosition,
			speed = track.Speed,
			weight = track.WeightTarget,
			priority = restored[track] or track.Priority,
			looped = track.Looped,
		})
	end
	return snapshot
end

function CheckpointAnimations.restore(
	humanoid: Humanoid,
	snapshot: Snapshot,
	state: Enum.HumanoidStateType
): ()
	retireAll(0)
	const animator = humanoid:FindFirstChildOfClass("Animator")
	if animator == nil then
		return
	end

	const playing: { [string]: AnimationTrack } = {}
	for _, track in animator:GetPlayingAnimationTracks() do
		if track.WeightTarget > 0 then
			playing[track.Animation.AnimationId] = track
		end
	end

	for _, saved in snapshot do
		const existing: AnimationTrack? = playing[saved.animationId]
		if existing ~= nil then
			existing:AdjustWeight(saved.weight, 0)
			existing.TimePosition = saved.timePosition
			continue
		end
		const animation = Instance.new("Animation")
		animation.AnimationId = saved.animationId
		const track = animator:LoadAnimation(animation)
		track.Priority = LIFTED[saved.priority] or Enum.AnimationPriority.Action4
		track.Looped = saved.looped
		track:Play(0, saved.weight, saved.speed)
		track.TimePosition = saved.timePosition
		restored[track] = saved.priority
		trove:Add(track.Stopped:Connect(function()
			if restored[track] ~= nil then
				retire(track, 0)
			end
		end))
	end
	if next(restored) == nil then
		return
	end

	const settlesAt = os.clock() + SETTLE_SECONDS
	trove:Add(animator.AnimationPlayed:Connect(function(track)
		if restored[track] ~= nil then
			return
		end
		for own in restored do
			if own.Animation.AnimationId == track.Animation.AnimationId then
				track.TimePosition = own.TimePosition
				retire(own, HANDOVER_FADE)
				return
			end
		end
		if os.clock() >= settlesAt then
			retireAll(HANDOVER_FADE)
		end
	end))
	trove:Add(humanoid.StateChanged:Connect(function(_, newState)
		if newState ~= state then
			retireAll(HANDOVER_FADE)
		end
	end))
end

function CheckpointAnimations.stop(): ()
	retireAll(0)
end

return CheckpointAnimations
