const LogService = game:GetService("LogService")
const Players = game:GetService("Players")

const AccountData = require("@Shared/Accounts/AccountData")
const AccountTypes = require("@Shared/Accounts/AccountTypes")
const BlinkClient = require("@SharedNetwork/BlinkClient")
const ConfigTypes = require("@Shared/ConfigTypes")
const EconomyFeatures = require("@Shared/Shop/EconomyFeatures")
const Formatting = require("@Shared/Formatting")
const Instances = require("@Shared/Instances")
const MessagesConfig = require("@Config/Messages")
const PersonalServerCode = require("@Shared/Teleport/PersonalServerCode")
const Tags = require("@Shared/Tags")
const TeleportRequirements = require("@Shared/Teleport/TeleportRequirements")
const Trove = require("@Packages/trove")

type Area = ConfigTypes.TeleportArea
type PlayerData = AccountTypes.PlayerData
type World = ConfigTypes.TeleportWorld

export type Context = {
	playerData: () -> PlayerData?,
	destination: () -> (World?, Area?),
	notify: (string) -> (),
}

const passName = EconomyFeatures.personalServersPass()
const free = EconomyFeatures.personalServersFree()
const localPlayer = Players.LocalPlayer
const trove = Trove.new()

type Parts = {
	serverList: GuiObject,
	joinFrame: GuiObject,
	codeBox: TextBox,
	warning: TextLabel,
	createButton: TextButton,
	joinLast: GuiButton,
	createLabel: string,
}

local parts: Parts? = nil
local context: Context? = nil
local ownsPass = false

const RingServers = {}

const function drawCreateButton(): ()
	const current = parts
	if current == nil then
		return
	end
	const button = current.createButton
	button.Visible = free or passName ~= nil
	const mayCreate = free or ownsPass
	button.Text = if mayCreate
		then current.createLabel
		else Formatting.fill(
			MessagesConfig.ringSelect.requiresPass,
			{ Label = current.createLabel }
		)
	Instances.setTag(button, Tags.locked, not mayCreate)
end

const function createServer(): ()
	const current = context
	if current == nil or (passName == nil and not free) then
		return
	end
	const world, area = current.destination()
	if world == nil or area == nil then
		return
	end
	const data = current.playerData()
	if data == nil then
		current.notify(MessagesConfig.teleports.dataStillLoading)
		return
	end
	const lock = TeleportRequirements.getLock(localPlayer, data, world, area)
	if lock ~= nil then
		current.notify(lock.richText)
		return
	end

	if not free and not ownsPass and passName ~= nil then
		const ok, problem = AccountData.Client.PromptPurchase(passName)
		if not ok then
			LogService:Warn(
				"Could not open the Personal Servers purchase prompt: {reason}",
				{ reason = tostring(problem) }
			)
			current.notify(MessagesConfig.shop.promptFailed)
		end
		return
	end

	BlinkClient.RequestPersonalServer.Fire(world.id, area.id, {})
end

const function showWarning(message: string?): ()
	const current = parts
	if current ~= nil then
		current.warning.Text = message or ""
		current.warning.Visible = message ~= nil
	end
end

const function showCodeBox(shown: boolean): ()
	const current = parts
	if current == nil then
		return
	end
	current.serverList.Visible = not shown
	current.joinFrame.Visible = shown
	showWarning(nil)
end

const function joinByCode(): ()
	const current = parts
	if current == nil then
		return
	end
	const code = PersonalServerCode.normalize(current.codeBox.Text)
	if code == nil then
		showWarning(
			Formatting.fill(
				MessagesConfig.teleportMenu.invalidCode,
				{ Length = tostring(PersonalServerCode.length) }
			)
		)
		return
	end
	current.codeBox.Text = code
	showWarning(nil)
	BlinkClient.JoinPersonalServer.Fire(code)
end

const function checkLastServerAsync(): ()
	const ok, last = pcall(function()
		return BlinkClient.GetLastPersonalServer.Invoke()
	end)
	const current = parts
	if current ~= nil then
		current.joinLast.Visible = ok and last ~= nil
	end
end

function RingServers.open(): ()
	showCodeBox(false)
	task.spawn(checkLastServerAsync)
end

function RingServers.close(): ()
	const current = parts
	if current ~= nil then
		current.serverList.Visible = false
		current.joinFrame.Visible = false
	end
end

function RingServers.showMessage(message: string): boolean
	const current = parts
	if current == nil or not current.joinFrame.Visible then
		return false
	end
	showWarning(message)
	return true
end

function RingServers.setup(serverList: GuiObject, joinFrame: GuiObject, given: Context): ()
	const createButton = Instances.expectChild(serverList, "CreateServer")
	if not createButton:IsA("TextButton") then
		error(`{createButton:GetFullName()} must be a TextButton`)
	end
	const codeBox = Instances.expectTextBox(joinFrame, "CodeBox")
	codeBox.ClearTextOnFocus = false

	const current: Parts = {
		serverList = serverList,
		joinFrame = joinFrame,
		codeBox = codeBox,
		warning = Instances.expectLabel(joinFrame, "Warning"),
		createButton = createButton,
		joinLast = Instances.expectButton(serverList, "JoinLast"),
		createLabel = createButton.Text,
	}
	parts = current
	context = given
	current.joinLast.Visible = false
	current.warning.RichText = true
	showWarning(nil)
	drawCreateButton()

	trove:Add(createButton.Activated:Connect(createServer))
	trove:Add(Instances.expectButton(serverList, "EnterServerCode").Activated:Connect(function()
		showCodeBox(true)
	end))
	trove:Add(current.joinLast.Activated:Connect(function()
		BlinkClient.RejoinLastPersonalServer.Fire()
	end))
	trove:Add(Instances.expectButton(joinFrame, "Join", true).Activated:Connect(function()
		joinByCode()
	end))
	trove:Add(codeBox.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			joinByCode()
		end
	end))
	trove:Add(Instances.expectButton(joinFrame, "Cancel", true).Activated:Connect(function()
		showCodeBox(false)
	end))

	const name = passName
	if name ~= nil then
		const Data = AccountData.Client
		trove:Add(Data.ObserveOwned(name, function(owned)
			ownsPass = owned
			drawCreateButton()
		end) :: Trove.Trackable)
	end
end

function RingServers.destroy(): ()
	trove:Clean()
	parts = nil
	context = nil
	ownsPass = false
end

return RingServers
