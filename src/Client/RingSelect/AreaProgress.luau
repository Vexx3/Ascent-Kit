const AccountTypes = require("@Shared/Accounts/AccountTypes")
const Catalog = require("@Client/Towers/Completions/Catalog")
const Difficulty = require("@Shared/Towers/Difficulty")
const Instances = require("@Shared/Instances")
const Rainbow = require("@Client/UI/Rainbow")
const RingHighlight = require("@Client/RingSelect/RingHighlight")
const RingLayout = require("@Shared/RingSelect/RingLayout")
const RingSelectConfig = require("@Config/RingSelect")
const RingSelectUI = require("@Client/RingSelect/RingSelectUI")
const Trove = require("@Packages/trove")
const VisualsConfig = require("@Config/Visuals")

type PlayerData = AccountTypes.PlayerData

export type Refs = {
	bar: Frame,
	fill: Frame,
	currentProgress: TextLabel,
	detailed: Frame,
	barTemplate: Frame,
}

const AreaProgress = {}

const trove = Trove.new()
local detailedShown = RingSelectConfig.detailedProgress

const function addHover(target: GuiObject, changed: (boolean) -> ()): ()
	for _, connection in RingSelectUI.bindHover(target, changed) do
		trove:Add(connection)
	end
end

function AreaProgress.fitBarWidth(
	templateWidth: number,
	count: number,
	gap: number,
	available: number
): number
	if count <= 0 then
		return templateWidth
	end
	const fits = (available - gap * (count - 1)) / count
	return math.clamp(fits, 0, templateWidth)
end

function AreaProgress.widenLabel(size: UDim2, position: UDim2, stretch: number): (UDim2, UDim2)
	return UDim2.new(size.X.Scale * stretch, size.X.Offset, size.Y.Scale, size.Y.Offset),
		UDim2.new(
			0.5 + (position.X.Scale - 0.5) * stretch,
			position.X.Offset,
			position.Y.Scale,
			position.Y.Offset
		)
end

const function rowSpace(detailed: Frame): (number, number)
	const width = detailed.AbsoluteSize.X
	const function share(dimension: UDim): number
		return dimension.Scale + (if width > 0 then dimension.Offset / width else 0)
	end

	local available = 1
	const padding = detailed:FindFirstChildOfClass("UIPadding")
	if padding ~= nil then
		available -= share(padding.PaddingLeft) + share(padding.PaddingRight)
	end

	const layout = detailed:FindFirstChildOfClass("UIListLayout")
	const gap = if layout ~= nil then share(layout.Padding) else 0
	return available, gap
end

function AreaProgress.read(topRightBar: Frame): Refs
	const bar = Instances.expectFrame(topRightBar, "AreaProgress", true)
	const detailed = Instances.expectFrame(topRightBar, "DetailedProgress", true)
	return {
		bar = bar,
		fill = Instances.expectFrame(bar, "Fill"),
		currentProgress = Instances.expectLabel(bar, "CurrentProgress"),
		detailed = detailed,
		barTemplate = Instances.expectFrame(detailed, "DifficultyBar"),
	}
end

const function hoverLabel(bar: Frame, color: Color3, outline: Color3, acronym: string): TextLabel?
	const label = bar:FindFirstChild("HoverTower")
	if label == nil or not label:IsA("TextLabel") then
		return nil
	end

	label.Text = acronym
	label.TextColor3 = color
	label.Visible = false

	const stroke = label:FindFirstChildOfClass("UIStroke")
	if stroke ~= nil then
		stroke.Color = outline
	end
	return label
end

const function buildDetailed(refs: Refs, areaId: string, data: PlayerData?): { Frame }
	Instances.sweepGenerated(refs.detailed)
	const template = refs.barTemplate
	template.Visible = false
	const statuses: { Frame } = {}

	const entries = RingLayout.towers(areaId)
	const available, gap = rowSpace(refs.detailed)
	const templateWidth = template.Size.X.Scale
	const width = AreaProgress.fitBarWidth(templateWidth, #entries, gap, available)
	const stretch = if width > 0 and width < templateWidth then templateWidth / width else 1

	for index, entry in entries do
		const bar = template:Clone()
		bar.Name = entry.acronym
		bar.LayoutOrder = index
		bar.Size =
			UDim2.new(width, template.Size.X.Offset, template.Size.Y.Scale, template.Size.Y.Offset)
		bar.Visible = true
		Instances.markGenerated(bar)

		const color, outline = Difficulty.getTowerColors(entry.acronym)
		const beaten = data ~= nil and RingLayout.isBeaten(data, entry.acronym)
		const allJumpsOnly = not beaten
			and data ~= nil
			and RingLayout.isAllJumpsOnly(data, entry.acronym)
		bar.BackgroundColor3 = color

		const stroke = bar:FindFirstChildOfClass("UIStroke")
		if stroke ~= nil then
			stroke.Color = outline
		end

		const status = bar:FindFirstChild("Status")
		if status ~= nil and status:IsA("Frame") then
			status.BackgroundColor3 = if beaten
				then RingSelectConfig.beatenColor
				elseif allJumpsOnly then VisualsConfig.completions.allJumpsBeaten
				else RingSelectConfig.notBeatenColor
			table.insert(statuses, status)
		end

		const label = hoverLabel(bar, color, outline, entry.acronym)
		if label ~= nil and stretch ~= 1 then
			label.Size, label.Position =
				AreaProgress.widenLabel(label.Size, label.Position, stretch)
		end

		const restingZIndex = bar.ZIndex
		const acronym = entry.acronym
		addHover(bar, function(hovering)
			if label ~= nil then
				label.Visible = hovering
				bar.ZIndex = if hovering then restingZIndex + 1 else restingZIndex
			end
			if hovering then
				RingHighlight.show(areaId, acronym)
			else
				RingHighlight.hide(acronym)
			end
		end)

		bar.Parent = refs.detailed
	end
	return statuses
end

function AreaProgress.setDetailed(refs: Refs, shown: boolean): ()
	detailedShown = shown
	refs.bar.Visible = not shown
	refs.detailed.Visible = shown
end

function AreaProgress.apply(refs: Refs, areaId: string, data: PlayerData?): ()
	trove:Clean()
	RingHighlight.hide()

	const beaten, total = RingLayout.areaProgress(areaId, data)
	const detailedText, ratio = Catalog.formatProgress(beaten, total)

	refs.fill.Size = UDim2.fromScale(ratio, 1)
	refs.fill:ResetPropertyToDefault("BackgroundColor3")
	refs.currentProgress.Text = `{beaten}/{total}`

	addHover(refs.currentProgress, function(hovering)
		refs.currentProgress.Text = if hovering then detailedText else `{beaten}/{total}`
	end)

	const statuses = buildDetailed(refs, areaId, data)
	AreaProgress.setDetailed(refs, detailedShown)

	if ratio >= 1 then
		-- Each strip a step further round the wheel, so the colours run along
		-- the bar rather than flashing together.
		trove:Add(Rainbow.run(function(color)
			if detailedShown then
				for index, status in statuses do
					status.BackgroundColor3 = Rainbow.at(-index / #statuses)
				end
			else
				refs.fill.BackgroundColor3 = color
			end
		end))
	end
end

function AreaProgress.destroy(): ()
	trove:Clean()
	RingHighlight.destroy()
end

return AreaProgress
