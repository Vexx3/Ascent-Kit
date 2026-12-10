const RunService = game:GetService("RunService")
const Workspace = game:GetService("Workspace")

const Trove = require("@Packages/trove")

type Sample = { time: number, center: Vector3, across: Vector3 }

type Source = {
	root: BasePart,
	first: Attachment,
	second: Attachment,
	walk: AnimationTrack?,
}

type Ribbon = {
	source: Source,
	trail: Trail,
	lifetime: number,
	window: number,
	interval: number,
	attachments: { Attachment },
	beams: { Beam },
	elapsed: number,
	previous: Sample,
	nextSample: number,
	history: { Sample },
	visible: { Sample },
	positions: { Vector3 },
}

const SPEED = 16
const SAMPLE_RATE = 60
const MAX_PREVIEW_LENGTH = 32
const FALLBACK_STRIDE_SECONDS = 0.7
const TrailPreview = {}
local nextBinding = 0

const function crossSection(
	tangent: Vector3,
	across: Vector3,
	view: Vector3?,
	previousSide: Vector3?
): (Vector3, Vector3)
	local side = across
	if view ~= nil then
		const facing = tangent:Cross(view)
		if facing.Magnitude > 0.0001 then
			side = facing
		end
		if side:Dot(previousSide or across) < 0 then
			side = -side
		end
	end
	side = if side.Magnitude > 0.0001 then side.Unit else Vector3.yAxis
	local axis = tangent - side * tangent:Dot(side)
	if axis.Magnitude < 0.0001 then
		const fallback = if math.abs(side.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis
		axis = fallback - side * fallback:Dot(side)
	end
	return axis.Unit, side
end

const function sample(sequence: NumberSequence, alpha: number): number
	const keys = sequence.Keypoints
	for index = 2, #keys do
		const left, right = keys[index - 1], keys[index]
		if alpha <= right.Time then
			return left.Value
				+ (right.Value - left.Value) * (alpha - left.Time) / (right.Time - left.Time)
		end
	end
	return keys[#keys].Value
end

const function sampleColor(sequence: ColorSequence, alpha: number): Color3
	const keys = sequence.Keypoints
	for index = 2, #keys do
		const left, right = keys[index - 1], keys[index]
		if alpha <= right.Time then
			return left.Value:Lerp(right.Value, (alpha - left.Time) / (right.Time - left.Time))
		end
	end
	return keys[#keys].Value
end

const function interpolate(left: Sample, right: Sample, time: number): Sample
	const span = right.time - left.time
	const alpha = if span > 0 then math.clamp((time - left.time) / span, 0, 1) else 0
	return {
		time = time,
		center = left.center:Lerp(right.center, alpha),
		across = left.across:Lerp(right.across, alpha),
	}
end

const function measure(trail: Trail): (number, number, number)
	const length = if trail.MaxLength > 0
		then math.min(trail.MaxLength, MAX_PREVIEW_LENGTH)
		else MAX_PREVIEW_LENGTH
	const window = math.min(trail.Lifetime, length / SPEED)
	const interval = math.max(1 / SAMPLE_RATE, trail.MinLength / SPEED)
	return window, interval, math.ceil(window / interval) + 2
end

const function buildPool(
	root: BasePart,
	trail: Trail,
	size: number,
	trove: Trove.Trove
): ({ Attachment }, { Beam })
	const container = Instance.new("Folder")
	container.Name = "TrailPreviewRibbon"
	container.Parent = root.Parent
	trove:Add(container, "Destroy")
	const attachments: { Attachment } = {}
	const beams: { Beam } = {}
	for index = 1, size + 1 do
		const attachment = Instance.new("Attachment")
		attachment.Parent = root
		trove:Add(attachment, "Destroy")
		attachments[index] = attachment
	end
	for index = 1, size do
		const beam = Instance.new("Beam")
		beam.Attachment0 = attachments[index]
		beam.Attachment1 = attachments[index + 1]
		beam.Enabled = false
		beam.TextureMode = Enum.TextureMode.Wrap
		beam.TextureSpeed = 0
		beam.Texture = trail.Texture
		beam.FaceCamera = false
		beam.LightEmission = trail.LightEmission
		beam.LightInfluence = trail.LightInfluence
		beam.Brightness = trail.Brightness
		beam.Segments = 1
		beam.Parent = container
		beams[index] = beam
	end
	return attachments, beams
end

const function capture(source: Source, time: number): Sample
	const root, first, second = source.root, source.first, source.second
	local center = root.CFrame:PointToObjectSpace((first.WorldPosition + second.WorldPosition) / 2)
	if first.Parent == root and second.Parent == root then
		const walk = source.walk
		const cycle = if walk ~= nil and walk.Length > 0
			then walk.TimePosition / walk.Length
			else time / FALLBACK_STRIDE_SECONDS
		const phase = cycle * 2 * math.pi
		center += Vector3.new(math.sin(phase) * 0.12, (math.cos(phase * 2) - 1) * 0.06, 0)
	end
	return {
		time = time,
		center = center,
		across = root.CFrame:VectorToObjectSpace(first.WorldPosition - second.WorldPosition),
	}
end

const function record(ribbon: Ribbon, head: Sample, delta: number, cutoff: number): ()
	const history = ribbon.history
	if delta > ribbon.window then
		table.clear(history)
		ribbon.nextSample = ribbon.elapsed
	end
	while ribbon.nextSample <= ribbon.elapsed do
		table.insert(history, interpolate(ribbon.previous, head, ribbon.nextSample))
		ribbon.nextSample += ribbon.interval
	end
	ribbon.previous = head
	while #history > 1 and history[2].time <= cutoff do
		table.remove(history, 1)
	end
end

const function trace(ribbon: Ribbon, head: Sample, cutoff: number): number
	const history, visible, positions = ribbon.history, ribbon.visible, ribbon.positions
	const elapsed = ribbon.elapsed
	table.clear(visible)
	table.insert(visible, head)
	for index = #history, 1, -1 do
		const point = history[index]
		if point.time >= elapsed - 0.00001 then
			continue
		end
		if point.time < cutoff then
			table.insert(visible, interpolate(point, history[index + 1] or head, cutoff))
			break
		end
		table.insert(visible, point)
	end
	local totalLength = 0
	for index, point in visible do
		positions[index] = point.center + Vector3.new(0, 0, SPEED * (elapsed - point.time))
		if index > 1 then
			totalLength += (positions[index] - positions[index - 1]).Magnitude
		end
	end
	return totalLength
end

const function orient(ribbon: Ribbon): ()
	const root, trail = ribbon.source.root, ribbon.trail
	const visible, positions = ribbon.visible, ribbon.positions
	const camera = Workspace.CurrentCamera
	const eye = if trail.FaceCamera and camera ~= nil
		then root.CFrame:PointToObjectSpace(camera.CFrame.Position)
		else nil
	local previousSide: Vector3? = nil
	for index, point in visible do
		const position = positions[index]
		const tangent = positions[math.min(index + 1, #visible)] - positions[math.max(index - 1, 1)]
		const axis, side = crossSection(
			tangent,
			point.across,
			if eye ~= nil then eye - position else nil,
			previousSide
		)
		const attachment = ribbon.attachments[index]
		attachment.Position = position
		attachment.Axis = axis
		attachment.SecondaryAxis = side
		previousSide = side
	end
end

const function paint(ribbon: Ribbon, totalLength: number): ()
	const trail, visible, attachments = ribbon.trail, ribbon.visible, ribbon.attachments
	const elapsed, lifetime = ribbon.elapsed, ribbon.lifetime
	const flatColor = if #trail.Color.Keypoints == 1
		then ColorSequence.new(trail.Color.Keypoints[1].Value)
		else nil
	const flatTransparency = if #trail.Transparency.Keypoints == 1
		then NumberSequence.new(trail.Transparency.Keypoints[1].Value)
		else nil

	local distanceAlong = 0
	for index, beam in ribbon.beams do
		const near, far = visible[index], visible[index + 1]
		if near == nil or far == nil or totalLength < trail.MinLength then
			beam.Enabled = false
			continue
		end
		const nearAge = math.clamp((elapsed - near.time) / lifetime, 0, 1)
		const farAge = math.clamp((elapsed - far.time) / lifetime, 0, 1)
		beam.Width0 = near.across.Magnitude * sample(trail.WidthScale, nearAge)
		beam.Width1 = far.across.Magnitude * sample(trail.WidthScale, farAge)
		beam.Color = if flatColor ~= nil
			then flatColor
			else ColorSequence.new(
				sampleColor(trail.Color, nearAge),
				sampleColor(trail.Color, farAge)
			)
		beam.Transparency = if flatTransparency ~= nil
			then flatTransparency
			else NumberSequence.new(
				sample(trail.Transparency, nearAge),
				sample(trail.Transparency, farAge)
			)
		beam.TextureLength = if trail.TextureMode == Enum.TextureMode.Stretch
			then math.max(totalLength / math.max(trail.TextureLength, 0.01), 0.01)
			else math.max(trail.TextureLength, 0.01)
		const offset = if trail.TextureMode == Enum.TextureMode.Static
			then distanceAlong - elapsed * SPEED
			else distanceAlong
		beam:SetTextureOffset((offset / beam.TextureLength) % 1)
		beam.Enabled = true
		distanceAlong += (attachments[index + 1].Position - attachments[index].Position).Magnitude
	end
end

const function step(ribbon: Ribbon, delta: number): ()
	const source = ribbon.source
	if
		source.root.Parent == nil
		or ribbon.trail.Parent == nil
		or source.first.Parent == nil
		or source.second.Parent == nil
	then
		for _, beam in ribbon.beams do
			beam.Enabled = false
		end
		return
	end
	ribbon.elapsed += delta
	const head = capture(source, ribbon.elapsed)
	const cutoff = math.max(0, ribbon.elapsed - ribbon.window)
	record(ribbon, head, delta, cutoff)
	const totalLength = trace(ribbon, head, cutoff)
	orient(ribbon)
	paint(ribbon, totalLength)
end

const function animateTrail(
	root: BasePart,
	trail: Trail,
	trove: Trove.Trove,
	walk: AnimationTrack?
): ()
	const first, second = trail.Attachment0, trail.Attachment1
	if first == nil or second == nil or trail.Lifetime <= 0 then
		return
	end
	const window, interval, poolSize = measure(trail)
	const attachments, beams = buildPool(root, trail, poolSize, trove)
	trail.Enabled = false
	trove:Add(function()
		if trail.Parent ~= nil then
			trail.Enabled = true
		end
	end)

	const source: Source = { root = root, first = first, second = second, walk = walk }
	const start = capture(source, 0)
	const ribbon: Ribbon = {
		source = source,
		trail = trail,
		lifetime = trail.Lifetime,
		window = window,
		interval = interval,
		attachments = attachments,
		beams = beams,
		elapsed = 0,
		previous = start,
		nextSample = interval,
		history = { start },
		visible = {},
		positions = {},
	}
	nextBinding += 1
	const binding = "AscentTrailPreview" .. tostring(nextBinding)
	RunService:BindToRenderStep(binding, Enum.RenderPriority.Camera.Value + 1, function(delta)
		step(ribbon, delta)
	end)
	trove:Add(function()
		RunService:UnbindFromRenderStep(binding)
	end)
end

function TrailPreview.start(rig: Model, trove: Trove.Trove, walk: AnimationTrack?): ()
	const root = rig:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return
	end
	for _, descendant in rig:GetDescendants() do
		if descendant:IsA("Trail") and descendant.Enabled then
			animateTrail(root, descendant, trove, walk)
		end
	end
end

return TrailPreview
