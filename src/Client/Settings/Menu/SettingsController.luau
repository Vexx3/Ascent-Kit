const BlinkClient = require("@SharedNetwork/BlinkClient")
const ConfigTypes = require("@Shared/ConfigTypes")

type KeybindAction = ConfigTypes.KeybindAction
type SettingKey = ConfigTypes.SettingKey
type Settings = ConfigTypes.Settings
type SettingsPatch = BlinkClient.SettingsPatch

const PENDING_SECONDS = 5

local cachedSettings: { [string]: unknown } = {}
local cachedKeybinds: { [string]: unknown } = {}
local cachedCustom: { [string]: unknown } = {}
const pending: { [string]: { value: unknown, sentAt: number }? } = {}

const SettingsController = {}

function SettingsController.applySettings(settings: Settings?): ()
	if settings == nil then
		return
	end

	cachedSettings = table.clone((settings :: unknown) :: { [string]: unknown })
	const now = os.clock()
	for key, sent in pending do
		if cachedSettings[key] == sent.value or now - sent.sentAt > PENDING_SECONDS then
			pending[key] = nil
		else
			cachedSettings[key] = sent.value
		end
	end
	cachedKeybinds = table.clone((settings.keybinds :: unknown) :: { [string]: unknown })

	cachedCustom = {}
	const custom = settings.custom
	if custom ~= nil then
		for key, value in custom.toggles do
			cachedCustom[key] = value
		end
		for key, value in custom.numbers do
			cachedCustom[key] = value
		end
		for key, value in custom.choices do
			cachedCustom[key] = value
		end
	end
end

function SettingsController.set(key: SettingKey, value: unknown): ()
	if cachedSettings[key] == value then
		return
	end

	const patch: { [string]: unknown } = { [key :: string] = value }
	cachedSettings[key] = value
	pending[key] = { value = value, sentAt = os.clock() }
	BlinkClient.UpdateSettings.Fire((patch :: unknown) :: SettingsPatch)
end

function SettingsController.isPending(key: string): boolean
	return pending[key] ~= nil
end

function SettingsController.setCustom(key: string, kind: string, value: unknown): ()
	if cachedCustom[key] == value then
		return
	end
	cachedCustom[key] = value

	const field = if kind == "toggle"
		then "customToggles"
		elseif kind == "number" then "customNumbers"
		else "customChoices"
	BlinkClient.UpdateSettings.Fire(({ [field] = { [key] = value } } :: unknown) :: SettingsPatch)
end

function SettingsController.setKeybind(action: KeybindAction, keyName: string): ()
	if cachedKeybinds[action] == keyName then
		return
	end

	const keybinds: { [string]: unknown } = { [action :: string] = keyName }
	cachedKeybinds[action] = keyName
	BlinkClient.UpdateSettings.Fire({ keybinds = (keybinds :: unknown) :: BlinkClient.KeybindPatch })
end

function SettingsController.setEmoteKeybind(emote: string, keyName: string): ()
	const cacheKey = `emote:{emote}`
	if cachedKeybinds[cacheKey] == keyName then
		return
	end

	cachedKeybinds[cacheKey] = keyName
	BlinkClient.UpdateSettings.Fire({
		keybinds = { emotes = { [emote] = keyName } },
	})
end

return SettingsController
