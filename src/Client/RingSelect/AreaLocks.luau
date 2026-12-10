const Players = game:GetService("Players")

const AccountTypes = require("@Shared/Accounts/AccountTypes")
const ConfigTypes = require("@Shared/ConfigTypes")
const Instances = require("@Shared/Instances")
const MessagesConfig = require("@Config/Messages")
const Tags = require("@Shared/Tags")
const TeleportRequirements = require("@Shared/Teleport/TeleportRequirements")
const VisualsConfig = require("@Config/Visuals")

type Area = ConfigTypes.TeleportArea
type PlayerData = AccountTypes.PlayerData
type Progress = TeleportRequirements.Progress
type World = ConfigTypes.TeleportWorld

export type Refs = {
	frame: Frame,
	list: GuiObject,
	template: TextLabel,
}

const localPlayer = Players.LocalPlayer

local standing: { Progress }? = nil
local messageGeneration = 0

const AreaLocks = {}

const function plain(message: string): Progress
	return { text = message, richText = message, met = false }
end

const function draw(refs: Refs, lines: { Progress }?): ()
	Instances.sweepGenerated(refs.list)
	if lines == nil then
		refs.frame.Visible = false
		return
	end

	for order, progress in lines do
		const label = refs.template:Clone()
		label.Name = `Requirement{order}`
		label.LayoutOrder = order
		label.RichText = true
		label.Text = progress.richText
		Instances.setTag(label, Tags.success, progress.met)
		label.Visible = true
		Instances.markGenerated(label)
		label.Parent = refs.list
	end
	if refs.list:IsA("ScrollingFrame") then
		refs.list.CanvasPosition = Vector2.zero
	end
	refs.frame.Visible = true
end

function AreaLocks.read(root: Instance): Refs
	const frame = Instances.expectFrame(root, "Requirements", true)
	const list = Instances.expectChild(frame, "RequirementsList")
	if not list:IsA("GuiObject") then
		error(`{list:GetFullName()} must be a GuiObject`)
	end
	const template = Instances.expectLabel(list, "AreaReqLabel")
	template.Visible = false
	return { frame = frame, list = list, template = template }
end

function AreaLocks.reason(data: PlayerData?, world: World, area: Area): string?
	if data == nil then
		return MessagesConfig.teleports.dataStillLoading
	end
	return TeleportRequirements.getLockReason(localPlayer, data, world, area)
end

function AreaLocks.progress(data: PlayerData?, world: World, area: Area): { Progress }?
	if data == nil then
		return { plain(MessagesConfig.teleports.dataStillLoading) }
	end
	const lines = TeleportRequirements.getProgress(localPlayer, data, world, area)
	for _, progress in lines do
		if not progress.met then
			return lines
		end
	end
	return nil
end

function AreaLocks.apply(refs: Refs, lines: { Progress }?): ()
	messageGeneration += 1
	standing = lines
	draw(refs, lines)
end

function AreaLocks.flash(refs: Refs, message: string): ()
	messageGeneration += 1
	const generation = messageGeneration
	draw(refs, { plain(message) })

	task.delay(VisualsConfig.timing.notification, function()
		if generation ~= messageGeneration then
			return
		end
		draw(refs, standing)
	end)
end

return AreaLocks
