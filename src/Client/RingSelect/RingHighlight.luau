const Workspace = game:GetService("Workspace")

const RingSelectConfig = require("@Config/RingSelect")

const OUTLINE_COLOR = RingSelectConfig.hoverColor or Color3.new(1, 1, 1)

-- One for every frame: Roblox draws only so many Highlights at once, and only
-- one bar is ever hovered.
local highlight: Highlight? = nil
local shownAcronym: string? = nil

const RingHighlight = {}

const function findFrame(areaId: string, acronym: string): (Instance?, Instance?)
	const root = Workspace:FindFirstChild(RingSelectConfig.cameraFolder)
	const folder = if root ~= nil then root:FindFirstChild(areaId) else nil
	if folder == nil then
		return nil, nil
	end
	const frame = folder:FindFirstChild(acronym, true)
	if frame == nil or not (frame:IsA("Model") or frame:IsA("BasePart")) then
		return nil, nil
	end
	return frame, root
end

const function create(): Highlight
	const created = Instance.new("Highlight")
	created.Name = "AscentTowerHighlight"
	created.FillColor = OUTLINE_COLOR
	created.FillTransparency = 1
	created.OutlineColor = OUTLINE_COLOR
	created.OutlineTransparency = 0
	created.Enabled = false
	return created
end

function RingHighlight.show(areaId: string, acronym: string): ()
	const frame, root = findFrame(areaId, acronym)
	if frame == nil then
		RingHighlight.hide()
		return
	end

	const current = highlight or create()
	highlight = current
	shownAcronym = acronym
	current.Adornee = frame
	current.Parent = root
	current.Enabled = true
end

function RingHighlight.hide(acronym: string?): ()
	if acronym ~= nil and acronym ~= shownAcronym then
		return
	end
	shownAcronym = nil
	const current = highlight
	if current ~= nil then
		current.Enabled = false
		current.Adornee = nil
	end
end

function RingHighlight.destroy(): ()
	const current = highlight
	if current ~= nil then
		current:Destroy()
	end
	highlight = nil
	shownAcronym = nil
end

return RingHighlight
