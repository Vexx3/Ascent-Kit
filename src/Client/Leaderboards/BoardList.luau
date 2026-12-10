const Players = game:GetService("Players")

const Formatting = require("@Shared/Formatting")
const Instances = require("@Shared/Instances")
const Tags = require("@Shared/Tags")

export type Row = {
	rank: number,
	userId: number,
	name: string,
	value: string,
}

export type You = {
	rank: number?,
	value: string?,
}

export type BoardList = {
	show: (rows: { Row }, you: You) -> (),
	setStatus: (text: string?) -> (),
}

const HEADSHOT_SIZE = 60

const BoardList = {}

const function fill(row: GuiObject, rank: string, userId: number, name: string, value: string): ()
	Instances.expectLabel(row, "Rank").Text = rank
	Instances.expectLabel(row, "PlayerName").Text = name
	Instances.expectLabel(row, "Value").Text = value
	Instances.expectImage(row, "Avatar").Image = Formatting.headshot(userId, HEADSHOT_SIZE)
end

function BoardList.new(frame: GuiObject, none: string, youName: string): BoardList
	const list = Instances.expectScrollingFrame(frame, "List")
	const template = Instances.expectFrame(list, "RowTemplate")
	const youRow = Instances.expectFrame(frame, "YouRow")
	const status = Instances.expectLabel(frame, "Status")
	const localPlayer = Players.LocalPlayer
	const rows: { Frame } = {}
	template.Visible = false
	status.Visible = false
	Instances.setTag(youRow, Tags.mine, true)

	const function rowAt(index: number): Frame
		while #rows < index do
			const row = template:Clone()
			row.Name = "Row"
			row.LayoutOrder = #rows + 1
			row.Parent = list
			table.insert(rows, row)
		end
		return rows[index]
	end

	const function show(entries: { Row }, you: You): ()
		for index, entry in entries do
			const row = rowAt(index)
			fill(row, `#{entry.rank}`, entry.userId, entry.name, entry.value)
			Instances.setTag(row, Tags.gold, entry.rank == 1)
			Instances.setTag(row, Tags.silver, entry.rank == 2)
			Instances.setTag(row, Tags.bronze, entry.rank == 3)
			Instances.setTag(row, Tags.mine, entry.userId == localPlayer.UserId)
			row.Visible = true
		end
		for index = #entries + 1, #rows do
			rows[index].Visible = false
		end

		const rank = you.rank
		fill(
			youRow,
			if rank ~= nil then `#{rank}` else none,
			localPlayer.UserId,
			youName,
			you.value or none
		)
	end

	const function setStatus(text: string?): ()
		status.Text = text or ""
		status.Visible = text ~= nil
		list.Visible = text == nil
	end

	return {
		show = show,
		setStatus = setStatus,
	}
end

return BoardList
