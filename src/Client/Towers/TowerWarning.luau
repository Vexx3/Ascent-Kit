const Players = game:GetService("Players")

const AccountData = require("@Shared/Accounts/AccountData")
const BlinkClient = require("@SharedNetwork/BlinkClient")
const Difficulty = require("@Shared/Towers/Difficulty")
const Events = require("@Client/Events")
const Formatting = require("@Shared/Formatting")
const MessagesConfig = require("@Config/Messages")
const PlayerAttributes = require("@Shared/PlayerAttributes")
const PromptDialog = require("@Client/UI/Components/PromptDialog")
const RunController = require("@Client/Towers/RunController")

const localPlayer = Players.LocalPlayer
local shownFor: string? = nil
local started = false

const TowerWarning = {}

const function dismissed(acronym: string): boolean
	const ok, list = pcall(function()
		return (AccountData.Client.dismissedWarnings.Get() :: unknown) :: { string }
	end)
	return ok and type(list) == "table" and table.find(list, acronym) ~= nil
end

const function warningOf(acronym: string): string?
	const messages = MessagesConfig.towerWarning
	const tower = Difficulty.getTower(acronym)
	const warning = if tower ~= nil then tower.warning else nil
	if messages == nil or tower == nil or warning == nil or warning == false or warning == "" then
		return nil
	end
	const text = if type(warning) == "string" then warning else messages.default
	return Formatting.fill(text, { TowerName = Formatting.escapeRichText(tower.name) })
end

const function show(acronym: string): ()
	const messages = MessagesConfig.towerWarning
	const text = warningOf(acronym)
	if messages == nil or text == nil or dismissed(acronym) then
		return
	end
	PromptDialog.show({
		title = messages.title,
		body = text,
		confirm = messages.proceed,
		cancel = messages.exit,
		checkbox = messages.dontShowAgain,
		onAnswer = function(proceed, checked)
			if checked then
				BlinkClient.DismissTowerWarning.Fire(acronym)
			end
			if not proceed and PlayerAttributes.currentTower(localPlayer) == acronym then
				BlinkClient.RequestExitTower.Fire()
			end
		end,
	})
end

function TowerWarning.start(): ()
	if started then
		return
	end
	started = true
	RunController.runStarted:Connect(function(acronym)
		if acronym ~= shownFor then
			shownFor = acronym
			show(acronym)
		end
	end)
	Events.towerLeft:Connect(function()
		shownFor = nil
	end)
end

return TowerWarning
