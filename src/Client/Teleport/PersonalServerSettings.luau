const LogService = game:GetService("LogService")

const BlinkClient = require("@SharedNetwork/BlinkClient")
const MenuUI = require("@Client/UI/Components/MenuUI")
const MessagesConfig = require("@Config/Messages")
const Notification = require("@Client/UI/Components/Notification")
const Toggle = require("@Client/UI/Components/Toggle")
const Trove = require("@Packages/trove")

type PersonalServerSettingsResult = BlinkClient.PersonalServerSettingsResult
type PersonalServerSettingsState = BlinkClient.PersonalServerSettingsState
type Refs = {
	section: GuiObject,
	toggleRow: Frame,
	toggleButton: TextButton,
	serverCodeFrame: Frame,
	codeBox: TextBox,
	regenButton: TextButton,
}

const trove = Trove.new()

local refs: Refs? = nil
local setToggle: ((boolean) -> ())? = nil
local state: PersonalServerSettingsState = {
	inPersonalServer = false,
	isOwner = false,
	sharingEnabled = false,
	code = nil,
}
local pending = false
local started = false

const function resolveRefs(root: Instance): Refs?
	const section = root:FindFirstChild("YourServer", true)
	if section == nil then
		return nil
	end
	const function misshapen(): nil
		warn(
			`{section:GetFullName()} cannot be used, so an owner never sees it. It needs `
				.. "ToggleServerCode > ToggleButton and ServerCodeFrame > CodeBox and RegenButton."
		)
		return nil
	end
	if not section:IsA("GuiObject") then
		return misshapen()
	end

	const toggleRow = section:FindFirstChild("ToggleServerCode")
	const serverCodeFrame = section:FindFirstChild("ServerCodeFrame")
	if
		toggleRow == nil
		or not toggleRow:IsA("Frame")
		or serverCodeFrame == nil
		or not serverCodeFrame:IsA("Frame")
	then
		return misshapen()
	end

	const toggleButton = toggleRow:FindFirstChild("ToggleButton")
	const codeBox = serverCodeFrame:FindFirstChild("CodeBox")
	const regenButton = serverCodeFrame:FindFirstChild("RegenButton")
	if
		toggleButton == nil
		or not toggleButton:IsA("TextButton")
		or codeBox == nil
		or not codeBox:IsA("TextBox")
		or regenButton == nil
		or not regenButton:IsA("TextButton")
	then
		return misshapen()
	end

	return {
		section = section,
		toggleRow = toggleRow,
		toggleButton = toggleButton,
		serverCodeFrame = serverCodeFrame,
		codeBox = codeBox,
		regenButton = regenButton,
	}
end

const function setButtonEnabled(button: GuiButton, enabled: boolean): ()
	button.Active = enabled
	button.Interactable = enabled
	button.Selectable = enabled
end

const function render(): ()
	const currentRefs = refs
	if currentRefs == nil then
		return
	end

	const canSee = state.inPersonalServer and state.isOwner
	currentRefs.section.Visible = canSee

	const canManage = canSee and not pending
	setButtonEnabled(currentRefs.toggleButton, canManage)

	const code = state.code
	const showCode = canSee and state.sharingEnabled and code ~= nil and code ~= ""
	currentRefs.serverCodeFrame.Visible = showCode
	currentRefs.codeBox.Text = if showCode and code ~= nil then code else ""
	setButtonEnabled(currentRefs.regenButton, canManage and showCode)

	const setter = setToggle
	if setter ~= nil then
		setter(state.sharingEnabled)
	end
end

const function applyState(nextState: PersonalServerSettingsState): ()
	state = nextState
	render()
end

const function finishRequest(ok: boolean, result: PersonalServerSettingsResult?): ()
	if not started then
		return
	end

	pending = false
	if ok and result ~= nil then
		applyState(result.state)
		if result.message ~= "" then
			Notification.show(result.message, nil, if result.success then nil else "Error")
		end
		return
	end

	render()
	Notification.showError(MessagesConfig.personalServers.changeFailed)
end

const function requestSharing(enabled: boolean): ()
	if pending or not state.inPersonalServer or not state.isOwner then
		render()
		return
	end

	pending = true
	const currentRefs = refs
	if currentRefs ~= nil then
		setButtonEnabled(currentRefs.toggleButton, false)
		setButtonEnabled(currentRefs.regenButton, false)
	end

	task.spawn(function()
		local result: PersonalServerSettingsResult? = nil
		const ok = pcall(function()
			result = BlinkClient.SetPersonalServerSharing.Invoke(enabled)
		end)
		finishRequest(ok, result)
	end)
end

const function regenerateCode(): ()
	if pending or not state.inPersonalServer or not state.isOwner or not state.sharingEnabled then
		return
	end

	pending = true
	const currentRefs = refs
	if currentRefs ~= nil then
		setButtonEnabled(currentRefs.toggleButton, false)
		setButtonEnabled(currentRefs.regenButton, false)
	end

	task.spawn(function()
		local result: PersonalServerSettingsResult? = nil
		const ok = pcall(function()
			result = BlinkClient.RegeneratePersonalServerCode.Invoke()
		end)
		finishRequest(ok, result)
	end)
end

const PersonalServerSettings = {}

function PersonalServerSettings.setup(root: Instance): ()
	if started then
		return
	end

	const resolved = resolveRefs(root)
	if resolved == nil then
		return
	end

	started = true
	refs = resolved
	resolved.codeBox.ClearTextOnFocus = false
	resolved.codeBox.TextEditable = false

	const toggleSetter, toggleCleanup = Toggle(resolved.toggleButton, requestSharing)
	setToggle = toggleSetter
	if toggleCleanup ~= nil then
		trove:Add(toggleCleanup :: Trove.Trackable)
	end

	trove:Add(resolved.regenButton.Activated:Connect(function()
		MenuUI.playClick()
		regenerateCode()
	end))
	trove:Add(resolved.regenButton.MouseEnter:Connect(MenuUI.playHover))
	trove:Add(BlinkClient.PersonalServerSettingsStateUpdate.On(applyState) :: Trove.Trackable)
	render()

	task.spawn(function()
		local nextState: PersonalServerSettingsState? = nil
		const ok, errorMessage = pcall(function()
			nextState = BlinkClient.GetPersonalServerSettingsState.Invoke()
		end)
		if ok and started and nextState ~= nil then
			applyState(nextState)
		elseif not ok then
			LogService:Warn(
				"Could not load personal server settings: {reason}",
				{ reason = tostring(errorMessage) }
			)
		end
	end)
end

function PersonalServerSettings.destroy(): ()
	if not started then
		return
	end

	started = false
	pending = false
	trove:Clean()
	if refs ~= nil then
		refs.codeBox.Text = ""
	end
	refs = nil
	setToggle = nil
	state = {
		inPersonalServer = false,
		isOwner = false,
		sharingEnabled = false,
		code = nil,
	}
end

return PersonalServerSettings
