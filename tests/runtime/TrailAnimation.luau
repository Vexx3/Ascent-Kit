const Support = require("./Support")
const CFrame = Support.engine.CFrame
const Color3 = Support.engine.Color3
const ColorSequence = Support.engine.ColorSequence
const Enum = Support.engine.Enum
const Instance = Support.engine.Instance
const NumberSequence = Support.engine.NumberSequence
const Vector3 = Support.engine.Vector3

type Walk = { Length: number, TimePosition: number }

Support.roblox.implementMethod("Beam", "SetTextureOffset", function(beam, offset: number)
	beam:SetAttribute("TestTextureOffset", offset)
end)

const function startOf(beam: Beam): Attachment
	return assert(beam.Attachment0, "a ribbon section starts at an attachment")
end

const function endOf(beam: Beam): Attachment
	return assert(beam.Attachment1, "a ribbon section ends at an attachment")
end

const function textureOffset(beam: Beam): number
	return beam:GetAttribute("TestTextureOffset") :: number
end

const function fixture(maxLength: number, lifetime: number, walk: Walk?)
	const step = Support.signal()
	const bindings: { [string]: { Disconnect: () -> () }? } = {}
	const world = { CurrentCamera = { CFrame = CFrame.new(16, 9, 30) } }
	const model = Instance.new("Model")
	const root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.CFrame = CFrame.new(10, 5, 20)
	root.Parent = model
	const top = Instance.new("Attachment")
	top.Position = Vector3.new(0, 1, 0)
	top.WorldPosition = Vector3.new(10, 6, 20)
	top.Parent = root
	const bottom = Instance.new("Attachment")
	bottom.Position = Vector3.new(0, -1, 0)
	bottom.WorldPosition = Vector3.new(10, 4, 20)
	bottom.Parent = root
	const trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Lifetime = lifetime
	trail.MaxLength = maxLength
	trail.Texture = ""
	trail.FaceCamera = true
	trail.Color = ColorSequence.new(Color3.new(1, 0, 0))
	trail.Transparency = NumberSequence.new(0, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Parent = root
	const preview = Support.load("src/Client/Cosmetics/TrailPreview.luau", {
		["@Packages/trove"] = { new = Support.trove },
	}, {
		Workspace = world,
		RunService = {
			Heartbeat = step,
			BindToRenderStep = function(
				_self: unknown,
				name: string,
				priority: number,
				callback: () -> ()
			)
				assert(
					priority > Enum.RenderPriority.Camera.Value,
					"ribbon must use this frame's camera"
				)
				bindings[name] = step:Connect(callback)
			end,
			UnbindFromRenderStep = function(_self: unknown, name: string)
				assert(bindings[name], name).Disconnect()
				bindings[name] = nil
			end,
		},
	})
	const trove = Support.trove()
	preview.start(model, trove, walk)
	const function beams()
		const result: { Beam } = {}
		for _, child in model:GetDescendants() do
			if child:IsA("Beam") and child.Enabled then
				table.insert(result, child)
			end
		end
		table.sort(result, function(a: Beam, b: Beam): boolean
			return startOf(a).Position.Z < startOf(b).Position.Z
		end)
		return result
	end
	return {
		step = step,
		rig = model,
		root = root,
		top = top,
		bottom = bottom,
		trail = trail,
		trove = trove,
		beams = beams,
		world = world,
	}
end

const function edge(beam: Beam, atEnd: boolean, eye: Vector3): Vector3
	const a, b = startOf(beam), endOf(beam)
	const attachment = if atEnd then b else a
	local side = attachment.SecondaryAxis
	if beam.FaceCamera then
		side = (b.Position - a.Position):Cross(eye - attachment.Position).Unit
	end
	const width = if atEnd then beam.Width1 else beam.Width0
	return attachment.Position + side * width / 2
end

const join = fixture(8, 1)
join.step:Fire(0.1)
join.top.WorldPosition += Vector3.new(1, 0.5, 0)
join.bottom.WorldPosition += Vector3.new(1, 0.5, 0)
join.step:Fire(0.1)
for _, eye in
	{
		Vector3.new(6, 4, 10),
		Vector3.new(-5, 3, 6),
		Vector3.new(0, 12, 1),
	}
do
	join.world.CurrentCamera.CFrame = CFrame.new(eye + join.root.CFrame.Position)
	join.step:Fire(0)
	const sections = join.beams()
	assert(#sections > 2, "fixture must exercise multiple joins")
	for index = 1, #sections - 1 do
		const current, nextSection = sections[index], sections[index + 1]
		assert(
			(edge(current, true, eye) - edge(nextSection, false, eye)).Magnitude < 0.0001,
			"adjacent ribbon edges must meet around bends from every camera angle"
		)
		const endingUV = (
			textureOffset(current)
			+ (endOf(current).Position - startOf(current).Position).Magnitude
				/ current.TextureLength
		) % 1
		const nextUV = textureOffset(nextSection)
		const gap = math.abs(endingUV - nextUV)
		assert(math.min(gap, 1 - gap) < 0.0001, "texture coordinates must continue across joins")
	end
	for _, section in sections do
		const vertex = endOf(section)
		assert(
			math.abs(vertex.Axis:Dot(vertex.SecondaryAxis)) < 0.0001,
			"shared cross-sections must stay orthogonal"
		)
		assert(
			math.abs(vertex.SecondaryAxis:Dot(eye - vertex.Position)) < 0.0001,
			"shared edges must still face the current camera"
		)
	end
end
join.trail.FaceCamera = false
join.step:Fire(0)
for _, section in join.beams() do
	assert(
		(startOf(section).SecondaryAxis - Vector3.yAxis).Magnitude < 0.0001,
		"non-billboard trails must preserve their authored attachment orientation"
	)
end
join.trail.FaceCamera = true
join.world.CurrentCamera.CFrame = CFrame.new(join.root.CFrame.Position)
join.step:Fire(0)
for _, section in join.beams() do
	const axis = startOf(section).Axis
	assert(
		axis.Magnitude > 0.999 and axis.Magnitude < 1.001,
		"a camera at the trail must not create degenerate attachment axes"
	)
end
join.trove:Clean()

const f = fixture(8, 1)
assert(#f.beams() == 0, "a trail must be emitted over time rather than appear fully grown")
f.step:Fire(0.1)
local beams = f.beams()
assert(#beams > 0, "walking must emit visible segments")
assert(
	math.abs(endOf(beams[#beams]).Position.Z - 1.6) < 0.001,
	"new trail must grow at walking speed"
)
const head = startOf(beams[1]).Position
f.step:Fire(0.1)
beams = f.beams()
assert(
	(startOf(beams[1]).Position - head).Magnitude > 0.01,
	"even an untextured root-mounted trail must show walking motion"
)
assert(f.root.CFrame == CFrame.new(10, 5, 20), "the mannequin must remain fixed")
for _ = 1, 60 do
	f.step:Fire(1 / 60)
end
beams = f.beams()
assert(math.abs(endOf(beams[#beams]).Position.Z - 8) < 0.001, "old segments must stop at MaxLength")
assert(
	math.abs(beams[#beams].Width1 - 1) < 0.001,
	"MaxLength must not prematurely apply the end-of-lifetime taper"
)
assert(
	math.abs(beams[#beams].Transparency.Keypoints[2].Value - 0.5) < 0.001,
	"segments must fade according to actual age"
)
assert(
	beams[1].Color.Keypoints[1].Value == Color3.new(1, 0, 0),
	"emission must retain cosmetic color"
)
const instanceCount = #f.rig:GetDescendants()
for _ = 1, 120 do
	f.step:Fire(1 / 60)
end
assert(#f.rig:GetDescendants() == instanceCount, "continuous animation must reuse its geometry")
f.trove:Clean()
f.step:Fire(0.1)
assert(
	f.trail.Enabled and #f.beams() == 0,
	"cleanup must stop animation and restore the source trail"
)

const g = fixture(0, 0.4)
g.step:Fire(0.1)
g.top.WorldPosition += Vector3.new(0, 1, 0)
g.bottom.WorldPosition += Vector3.new(0, 1, 0)
g.step:Fire(0.1)
beams = g.beams()
assert(
	startOf(beams[1]).Position.Y - endOf(beams[#beams]).Position.Y > 0.7,
	"segments must retain attachment motion history"
)
for _ = 1, 60 do
	g.step:Fire(1 / 60)
end
beams = g.beams()
assert(math.abs(endOf(beams[#beams]).Position.Z - 6.4) < 0.001, "Lifetime must expire old segments")
assert(
	beams[#beams].Width1 < 0.001 and beams[#beams].Transparency.Keypoints[2].Value > 0.999,
	"expired trail ends must finish their taper and fade"
)
g.step:Fire(2)
assert(#g.beams() == 0, "resuming after a long pause must discard expired trail history")
g.step:Fire(0.1)
assert(#g.beams() > 0, "emission must resume after a long pause")
g.trove:Clean()

const walk = { Length = 1, TimePosition = 0 }
const h = fixture(8, 1, walk)
walk.TimePosition = 0.25
h.step:Fire(0.1)
assert(
	math.abs(startOf(h.beams()[1]).Position.X - 0.12) < 0.001,
	"stride must follow the walking animation's phase"
)
walk.TimePosition = 0.75
h.step:Fire(0.1)
assert(
	math.abs(startOf(h.beams()[1]).Position.X + 0.12) < 0.001,
	"opposite strides must swing the emitter in opposite directions"
)
h.trove:Clean()

const k = fixture(8, 1, { Length = 1, TimePosition = 0 })
k.trail.TextureMode = Enum.TextureMode.Static
k.trail.TextureLength = 2
k.step:Fire(0.1)
assert(
	math.abs(textureOffset(k.beams()[1]) - 0.2) < 0.001,
	"Static textures must advance with emitted material"
)
k.trail.TextureMode = Enum.TextureMode.Stretch
k.trail.TextureLength = 4
k.step:Fire(0.1)
assert(
	math.abs(k.beams()[1].TextureLength - 0.8) < 0.001,
	"Stretch must repeat the texture four times across the current 3.2-stud trail"
)
k.trove:Clean()
print(
	"PASS animated trail emission, walking motion, motion history, aging, length limits, pooling, and cleanup"
)

return nil
