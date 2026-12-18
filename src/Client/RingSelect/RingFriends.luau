const Players = game:GetService("Players")

const AccountTypes = require("@Shared/Accounts/AccountTypes")
const BlinkClient = require("@SharedNetwork/BlinkClient")
const Formatting = require("@Shared/Formatting")
const Instances = require("@Shared/Instances")
const MessagesConfig = require("@Config/Messages")
const OnlineFriends = require("@Client/Teleport/OnlineFriends")
const TeleportRequirements = require("@Shared/Teleport/TeleportRequirements")
const Trove = require("@Packages/trove")

type PlayerData = AccountTypes.PlayerData
type OnlineFriend = OnlineFriends.OnlineFriend

export type Context = {
	playerData: () -> PlayerData?,
}

const HEADSHOT_SIZE = 150
const REFRESH_COOLDOWN = 5

const localPlayer = Players.LocalPlayer
const rowTrove = Trove.new()
local list: ScrollingFrame? = nil
local template: GuiObject? = nil
local warning: TextLabel? = nil
local context: Context? = nil
local standing: string? = nil
local pendingRequest: thread? = nil
local loadedAt = -math.huge

const RingFriends = {}

const function say(message: string?): ()
	const label = warning
	if label ~= nil then
		label.Text = message or ""
		label.Visible = message ~= nil
	end
end

const function join(friend: OnlineFriend): ()
	const current = context
	if current == nil then
		return
	end
	const data = current.playerData()
	if data == nil then
		say(MessagesConfig.teleports.dataStillLoading)
		return
	end
	const lock = TeleportRequirements.getLock(localPlayer, data, friend.world, friend.area)
	if lock ~= nil then
		say(lock.richText)
		return
	end

	BlinkClient.RequestFriendTeleport.Fire({
		userId = friend.userId,
		displayName = friend.displayName,
		worldId = friend.world.id,
		areaId = friend.area.id,
		jobId = friend.jobId,
	})
end

const function addRow(
	parent: ScrollingFrame,
	rowTemplate: GuiObject,
	friend: OnlineFriend,
	order: number
): ()
	const row = rowTemplate:Clone()
	row.Name = `Friend{order}`
	row.LayoutOrder = order

	Instances.expectImage(row, "PlayerImage").Image =
		Formatting.headshot(friend.userId, HEADSHOT_SIZE)
	Instances.expectLabel(row, "PlayerDisplayName").Text = friend.displayName
	const button = Instances.expectButton(row, "JoinButton")
	Instances.setButtonText(button, friend.area.name)
	rowTrove:Add(button.Activated:Connect(function()
		join(friend)
	end))

	row.Visible = true
	row.Parent = parent
	rowTrove:Add(row)
end

function RingFriends.refreshAsync(): ()
	const frame = list
	const rowTemplate = template
	if
		frame == nil
		or rowTemplate == nil
		or pendingRequest ~= nil
		or os.clock() - loadedAt < REFRESH_COOLDOWN
	then
		return
	end

	loadedAt = os.clock()
	pendingRequest = coroutine.running()
	const friends = OnlineFriends.loadAsync()
	if pendingRequest ~= coroutine.running() then
		return
	end
	pendingRequest = nil
	if friends == nil then
		standing = MessagesConfig.friends.loadFailed
		say(standing)
		return
	end

	rowTrove:Clean()
	for order, friend in friends do
		addRow(frame, rowTemplate, friend, order)
	end
	standing = if #friends == 0 then MessagesConfig.friends.nonePlaying else nil
	say(standing)
end

function RingFriends.openAsync(): ()
	say(standing)
	RingFriends.refreshAsync()
end

function RingFriends.showMessage(message: string): boolean
	const frame = list
	if frame == nil or not frame.Visible then
		return false
	end
	say(message)
	return true
end

function RingFriends.setup(friendList: ScrollingFrame, given: Context): ()
	const rowTemplate = Instances.expectChild(friendList, "FriendFrame")
	if not rowTemplate:IsA("GuiObject") then
		error(`{rowTemplate:GetFullName()} must be a GuiObject`)
	end
	rowTemplate.Visible = false

	list = friendList
	template = rowTemplate
	const label = Instances.expectLabel(friendList, "Warning")
	label.RichText = true
	warning = label
	context = given
	say(nil)
end

function RingFriends.destroy(): ()
	pendingRequest = nil
	loadedAt = -math.huge
	rowTrove:Clean()
	list = nil
	template = nil
	warning = nil
	context = nil
	standing = nil
end

return RingFriends
