const RunService = game:GetService("RunService")
const TweenService = game:GetService("TweenService")

const AccountTypes = require("@Shared/Accounts/AccountTypes")
const Areas = require("@Shared/Teleport/Areas")
const ConfigTypes = require("@Shared/ConfigTypes")
const Instances = require("@Shared/Instances")
const RingLayout = require("@Shared/RingSelect/RingLayout")
const RingSelectConfig = require("@Config/RingSelect")
const RingSelectUI = require("@Client/RingSelect/RingSelectUI")
const Tags = require("@Shared/Tags")

type Area = ConfigTypes.TeleportArea
type Card = RingLayout.Card
type PlayerData = AccountTypes.PlayerData

export type Row = {
	card: Card,
	frame: Frame,
	mainButton: GuiButton,
	subButton: GuiButton,
}

local scrollTween: Tween? = nil
local scrollGeneration = 0
local warnedCanvas = false

const AreaCards = {}

const function dressButton(button: GuiButton, area: Area): ()
	if const name = Instances.findLabel(button, "AreaName", true) then
		name.Text = area.name
	end

	if button:IsA("ImageButton") then
		button.Image = Areas.image(area)
	end

	const emblem = button:FindFirstChild("AreaEmblem", true)
	if emblem ~= nil and emblem:IsA("ImageLabel") then
		const asset = area.emblem
		emblem.Image = asset or ""
		emblem.Visible = asset ~= nil and asset ~= ""
	end
end

const function warnAboutCanvas(list: ScrollingFrame): ()
	if warnedCanvas or list.AutomaticCanvasSize ~= Enum.AutomaticSize.None then
		return
	end
	const canvas = list.CanvasSize.Y
	if canvas.Scale ~= 0 or canvas.Offset ~= 0 then
		return
	end

	warnedCanvas = true
	warn(
		`Ring Select: {list:GetFullName()} has no canvas to scroll -- set its AutomaticCanvasSize to Y so it grows with the rings put in it.`
	)
end

function AreaCards.build(
	list: ScrollingFrame,
	template: Frame,
	world: ConfigTypes.TeleportWorld,
	onPick: (number, boolean) -> ()
): { Row }
	Instances.sweepGenerated(list)
	template.Visible = false
	warnAboutCanvas(list)

	const rows: { Row } = {}
	for index, card in RingLayout.cards(world) do
		const frame = template:Clone()
		frame.Name = card.area.id
		frame.LayoutOrder = index
		frame.Visible = true
		Instances.markGenerated(frame)

		const mainButton = Instances.expectButton(frame, "MainButton")
		const subButton = Instances.expectButton(frame, "SubButton")

		dressButton(mainButton, card.area)
		mainButton.Activated:Connect(function()
			onPick(index, false)
		end)

		if card.sub ~= nil then
			dressButton(subButton, card.sub)
			subButton.Visible = true
			subButton.Activated:Connect(function()
				onPick(index, true)
			end)
		else
			subButton.Visible = false
		end

		frame.Parent = list
		table.insert(rows, {
			card = card,
			frame = frame,
			mainButton = mainButton,
			subButton = subButton,
		})
	end
	return rows
end

const function showStanding(button: GuiButton, area: Area, data: PlayerData?, locked: boolean): ()
	if const count = Instances.findLabel(button, "AreaCount", true) then
		const beaten, total = RingLayout.areaProgress(area.id, data)
		count.Text = if data ~= nil and total > 0 then `{beaten}/{total}` else ""
	end
	Instances.setTag(button, Tags.locked, locked)
end

function AreaCards.showStanding(rows: { Row }, data: PlayerData?, isLocked: (Area) -> boolean): ()
	for _, row in rows do
		showStanding(row.mainButton, row.card.area, data, isLocked(row.card.area))
		const sub = row.card.sub
		if sub ~= nil then
			showStanding(row.subButton, sub, data, isLocked(sub))
		end
	end
end

function AreaCards.highlight(rows: { Row }, cardIndex: number, onSub: boolean): ()
	for index, row in rows do
		const selected = index == cardIndex
		RingSelectUI.setSelected(row.mainButton, selected and not onSub)
		if row.card.sub ~= nil then
			RingSelectUI.setSelected(row.subButton, selected and onSub)
		end
	end
end

--[=[
	Scrolls the picked row to the top of the list, from its real position, a
	frame late: a World change parents the rows in the same frame, before the
	`UIListLayout` places them.
]=]
function AreaCards.scrollTo(list: ScrollingFrame, rows: { Row }, cardIndex: number): ()
	const row = rows[cardIndex]
	if row == nil then
		return
	end

	scrollGeneration += 1
	const generation = scrollGeneration
	const frame = row.frame

	task.spawn(function()
		RunService.Heartbeat:Wait()
		if generation ~= scrollGeneration or frame.Parent == nil then
			return
		end

		const offset = frame.AbsolutePosition.Y - list.AbsolutePosition.Y + list.CanvasPosition.Y
		const furthest = math.max(list.AbsoluteCanvasSize.Y - list.AbsoluteWindowSize.Y, 0)
		const goal = Vector2.new(list.CanvasPosition.X, math.clamp(offset, 0, furthest))

		if scrollTween ~= nil then
			scrollTween:Cancel()
			scrollTween = nil
		end

		const tween =
			TweenService:Create(list, RingSelectConfig.scrollTween, { CanvasPosition = goal })
		scrollTween = tween
		tween:Play()
	end)
end

return AreaCards
