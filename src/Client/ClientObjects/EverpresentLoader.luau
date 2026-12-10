const LogService = game:GetService("LogService")
const Players = game:GetService("Players")

const BlinkClient = require("@SharedNetwork/BlinkClient")
const ClientObjects = require("@Client/ClientObjects")
const InstanceDelivery = require("@Shared/InstanceDelivery")
const LoadingScreen = require("@Client/Towers/Hud/LoadingScreen")
const MessagesConfig = require("@Config/Messages")

const DELIVERY_TIMEOUT = 30

local started = false
const EverpresentLoader = {}

function EverpresentLoader.startAsync(): ()
	if started then
		return
	end
	started = true

	const player = Players.LocalPlayer
	const function isPresent(): boolean
		return player.Parent == Players
	end

	const ok, descriptor = pcall(function()
		return BlinkClient.RequestEverpresentCOs.Invoke()
	end)
	if not isPresent() then
		return
	end
	if not ok then
		LogService:Warn(
			"Could not ask for the everpresent client objects: {reason}",
			{ reason = tostring(descriptor) }
		)
		return
	end
	if descriptor == nil then
		return
	end

	LoadingScreen.presentAsync(
		"Everpresent",
		MessagesConfig.loading.clientObjects or "Loading client objects",
		descriptor.descendants
	)
	const inbox = InstanceDelivery.waitForInboxAsync(player, DELIVERY_TIMEOUT)
	const delivery = if inbox ~= nil
		then InstanceDelivery.waitAsync(inbox, descriptor, DELIVERY_TIMEOUT, isPresent)
		else nil
	if delivery == nil then
		LoadingScreen.setStage("Everpresent", nil)
		LogService:Warn("The everpresent client objects did not finish replicating.")
		return
	end
	const success, installed = pcall(function()
		return delivery:IsA("Folder") and ClientObjects.installEverpresent(delivery)
	end)
	LoadingScreen.setStage("Everpresent", nil)
	if not success or not installed then
		LogService:Warn("The everpresent client objects arrived but could not be initialized.")
	end
end

return EverpresentLoader
