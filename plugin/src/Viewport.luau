const Selection = game:GetService("Selection")
const Workspace = game:GetService("Workspace")

type Box = { min: Vector3, max: Vector3 }

const MIN_SPAN = 8
const DISTANCE_PER_SPAN = 1.2

const Viewport = {}

const function grow(box: Box?, centre: Vector3, half: Vector3): Box
	const low, high = centre - half, centre + half
	if box == nil then
		return { min = low, max = high }
	end
	return { min = box.min:Min(low), max = box.max:Max(high) }
end

function Viewport.show(instances: { Instance }): ()
	Selection:Set(instances)

	local box: Box? = nil
	for _, instance in instances do
		if instance:IsA("BasePart") then
			box = grow(box, instance.Position, instance.Size / 2)
		elseif instance:IsA("Model") then
			const centre, size = instance:GetBoundingBox()
			box = grow(box, centre.Position, size / 2)
		else
			for _, descendant in instance:GetDescendants() do
				if descendant:IsA("BasePart") then
					box = grow(box, descendant.Position, descendant.Size / 2)
				end
			end
		end
	end
	if box == nil then
		return
	end

	const camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	const centre = (box.min + box.max) / 2
	const distance = math.max((box.max - box.min).Magnitude, MIN_SPAN) * DISTANCE_PER_SPAN
	camera.CFrame = CFrame.lookAt(centre - camera.CFrame.LookVector * distance, centre)
	camera.Focus = CFrame.new(centre)
end

return Viewport
