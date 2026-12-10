const EconomyFeatures = require("@Shared/Shop/EconomyFeatures")
const Instances = require("@Shared/Instances")
const RingFriends = require("@Client/RingSelect/RingFriends")
const RingServers = require("@Client/RingSelect/RingServers")
const Tags = require("@Shared/Tags")
const Trove = require("@Packages/trove")

type Context = RingFriends.Context & RingServers.Context

type Showing = "Friends" | "Servers"

const trove = Trove.new()
local started = false

const RingLists = {}

function RingLists.setup(bar: Instance, context: Context): ()
	if started then
		return
	end
	const friendButton = bar:FindFirstChild("FriendButton", true)
	const serverButton = bar:FindFirstChild("ServerButton", true)
	const lists = bar:FindFirstChild("Lists", true)
	if
		friendButton == nil
		or not friendButton:IsA("GuiButton")
		or serverButton == nil
		or not serverButton:IsA("GuiButton")
		or lists == nil
		or not lists:IsA("GuiObject")
	then
		return
	end
	started = true

	const friendList = Instances.expectScrollingFrame(lists, "FriendList")
	const refreshButton = Instances.expectButton(lists, "RefreshButton", true)
	RingFriends.setup(friendList, context)
	const serversOn = EconomyFeatures.personalServersEnabled()
	if serversOn then
		RingServers.setup(
			Instances.expectFrame(lists, "ServerList"),
			Instances.expectFrame(lists, "JoinServerFrame"),
			context
		)
	else
		serverButton.Visible = false
	end

	const title = Instances.findLabel(lists, "ListTitle", true)
	const function titleOf(button: GuiButton): string
		return if const label = Instances.findLabel(button, "Label", true)
			then label.Text
			else button.Name
	end

	local showing: Showing? = nil
	const function show(which: Showing?): ()
		showing = which
		lists.Visible = which ~= nil
		friendList.Visible = which == "Friends"
		refreshButton.Visible = which == "Friends"
		Instances.setTag(friendButton, Tags.selected, which == "Friends")
		Instances.setTag(serverButton, Tags.selected, which == "Servers")
		if title ~= nil and which ~= nil then
			title.Text = titleOf(if which == "Friends" then friendButton else serverButton)
		end
		if serversOn and which == "Servers" then
			RingServers.open()
		elseif serversOn then
			RingServers.close()
		end
		if which == "Friends" then
			task.spawn(RingFriends.openAsync)
		end
	end

	const function toggle(which: Showing): ()
		show(if showing == which then nil else which)
	end

	trove:Add(friendButton.Activated:Connect(function()
		toggle("Friends")
	end))
	trove:Add(serverButton.Activated:Connect(function()
		toggle("Servers")
	end))
	trove:Add(refreshButton.Activated:Connect(function()
		task.spawn(RingFriends.refreshAsync)
	end))
	show(nil)
end

function RingLists.showMessage(message: string): boolean
	if not started then
		return false
	end
	return RingServers.showMessage(message) or RingFriends.showMessage(message)
end

function RingLists.destroy(): ()
	trove:Clean()
	RingFriends.destroy()
	RingServers.destroy()
	started = false
end

return RingLists
