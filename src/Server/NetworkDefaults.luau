--[=[
	A listener for every client-sent message before any feature claims it.
	Blink keeps unheard messages forever, so a switched-off feature or the hub
	would let a client grow that pile; a request gets a refusal like its answer.
]=]

const BlinkServer = require("@ServerNetwork/BlinkServer")

local started = false

const function drop(): () end

const function noAnswer(): nil
	return nil
end

const NO_PERSONAL_SERVER: BlinkServer.PersonalServerSettingsState = {
	inPersonalServer = false,
	isOwner = false,
	sharingEnabled = false,
	code = nil,
}

const function savedRunsOff(): BlinkServer.SavedRunResult
	return "Unavailable"
end

const function modifiersOff(): BlinkServer.ModifierRunResult
	return "Unavailable"
end

const function refusedSettings(): BlinkServer.PersonalServerSettingsResult
	return { success = false, message = "", state = NO_PERSONAL_SERVER }
end

const NetworkDefaults = {}

--- Must run before any feature starts, or it would replace their listeners.
function NetworkDefaults.start(): ()
	if started then
		return
	end
	started = true

	BlinkServer.RequestResetClientObjects.On(drop)
	BlinkServer.SavedRunOverwriteAnswer.On(drop)
	BlinkServer.DismissTowerWarning.On(drop)
	BlinkServer.RequestRestart.On(drop)
	BlinkServer.RequestReset.On(drop)
	BlinkServer.RequestRejoin.On(drop)
	BlinkServer.RequestReturnToHub.On(drop)
	BlinkServer.RequestPlaceTeleport.On(drop)
	BlinkServer.RequestPersonalServer.On(drop)
	BlinkServer.RequestFriendTeleport.On(drop)
	BlinkServer.JoinPersonalServer.On(drop)
	BlinkServer.RejoinLastPersonalServer.On(drop)
	BlinkServer.ReportSpectateStatus.On(drop)
	BlinkServer.SetSpectateTarget.On(drop)
	BlinkServer.ReadyTower.On(drop)
	BlinkServer.SetAllJumpsMode.On(drop)
	BlinkServer.RequestExitTower.On(drop)
	BlinkServer.UpdateUILayout.On(drop)
	BlinkServer.UpdateBackpackFilters.On(drop)
	BlinkServer.UpdateBackpackSlots.On(drop)
	BlinkServer.UpdateSettings.On(drop)
	BlinkServer.SetPracticeMode.On(drop)
	BlinkServer.AllJumpsSetCheckpoint.On(drop)
	BlinkServer.AllJumpsRemoveCheckpoint.On(drop)
	BlinkServer.StopCosmeticPreview.On(drop)
	BlinkServer.CleanupClientObjects.On(drop)

	BlinkServer.RequestEverpresentCOs.On(noAnswer)
	BlinkServer.GetCompletionData.On(noAnswer)
	BlinkServer.GetTimesBoard.On(noAnswer)
	BlinkServer.PreviewCosmetic.On(noAnswer)
	BlinkServer.GetPersonalServerSettingsState.On(function()
		return NO_PERSONAL_SERVER
	end)
	BlinkServer.GetLastPersonalServer.On(noAnswer)
	BlinkServer.SavedRunSave.On(savedRunsOff)
	BlinkServer.SavedRunLoad.On(savedRunsOff)
	BlinkServer.SavedRunDelete.On(savedRunsOff)
	BlinkServer.SavedRunEdit.On(savedRunsOff)
	BlinkServer.StartModifierRun.On(modifiersOff)
	BlinkServer.SetPersonalServerSharing.On(refusedSettings)
	BlinkServer.RegeneratePersonalServerCode.On(refusedSettings)
	BlinkServer.GetTicketShopState.On(function()
		return {
			success = false,
			tickets = 0,
			ownedShopItems = {},
			items = {},
			featured = {
				serverTime = 0,
				refreshStartedAt = 0,
				refreshEndsAt = 0,
				seed = 0,
				discountPercent = 0,
			},
		}
	end)
	BlinkServer.PurchaseTicketShopItem.On(function()
		return {
			success = false,
			code = "Unavailable",
			message = "",
			tickets = 0,
			ownedShopItems = {},
		}
	end)
	BlinkServer.GiftGamePass.On(function()
		return { sent = false, message = "" }
	end)
	BlinkServer.GetCosmeticsState.On(function()
		return {
			success = false,
			catalog = { Trails = {}, Auras = {} },
			equippedCosmetics = {},
		}
	end)
	BlinkServer.SetEquippedCosmetic.On(function()
		return { success = false, code = "Unavailable", message = "", state = nil }
	end)
end

return NetworkDefaults
