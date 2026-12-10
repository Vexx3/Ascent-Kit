const AccountData = require("@Shared/Accounts/AccountData")
const BlinkServer = require("@ServerNetwork/BlinkServer")
const ClientInput = require("@Shared/ClientInput")
const Cooldown = require("@Server/Cooldown")
const CustomSettings = require("@Shared/Settings/CustomSettings")
const Schema = require("@Shared/Settings/Schema")

type SettingsPatch = BlinkServer.SettingsPatch

type Accessor<T> = { Set: (T) -> () }

const CUSTOM_MAPS = {
	toggle = { sent = "customToggles", stored = "toggles" },
	number = { sent = "customNumbers", stored = "numbers" },
	choice = { sent = "customChoices", stored = "choices" },
	key = { sent = "customChoices", stored = "choices" },
}

const Data = AccountData.Server
const updates = Cooldown.burst(30, 10)

const SettingsService = {}
local started = false

const function setBoolean(accessor: Accessor<boolean>, value: boolean?): ()
	if value ~= nil then
		accessor.Set(value)
	end
end

const function setNumber(
	accessor: Accessor<number>,
	value: number?,
	range: Schema.Range,
	whole: boolean?
): ()
	if not ClientInput.isFinite(value) then
		return
	end
	const number = value :: number
	const rounded = if whole then math.floor(number) else number
	accessor.Set(math.clamp(rounded, range.min, range.max))
end

const function setChoice(accessor: Accessor<string>, value: string?, options: { string }): ()
	if value ~= nil and Schema.allows(options, value) then
		accessor.Set(value)
	end
end

const function setKey(accessor: Accessor<string>, value: string?): ()
	const binding = ClientInput.binding(value)
	if binding ~= nil then
		accessor.Set(binding)
	end
end

--[=[
	Walked from the declarations rather than from what arrived, so a client
	cannot save under a key the game never declared.
]=]
const function updateCustom(settings: any, values: any): ()
	for _, key in CustomSettings.keys() do
		const declaration = CustomSettings.declaration(key)
		if declaration == nil then
			continue
		end

		const route = CUSTOM_MAPS[declaration.kind]
		const sent = values[route.sent]
		const accepted = if sent ~= nil then CustomSettings.accept(key, sent[key]) else nil
		if accepted ~= nil then
			-- `Child`, because a key spelled like one of Scribe's methods, such as
			-- `Toggle` or `Default`, would reach the method rather than the entry.
			settings.custom[route.stored].Child(key).Set(accepted)
		end
	end
end

const function updateSettings(player: Player, patch: SettingsPatch): ()
	if Data.GetState(player) ~= "Ready" or not updates.allow(player) then
		return
	end

	Data.Batch(player, function()
		-- Both are walked by name from the schema, which a type of fixed fields
		-- cannot be indexed with.
		const settings = Data.Get(player).settings :: any
		const values = patch :: any

		for _, key in Schema.booleanSettings do
			setBoolean(settings[key], values[key])
		end
		for _, setting in Schema.numberSettings do
			setNumber(settings[setting.key], values[setting.key], setting.range, setting.whole)
		end
		for _, setting in Schema.choiceSettings do
			setChoice(settings[setting.key], values[setting.key], setting.options)
		end
		if patch.fpsCapSkipped ~= nil then
			settings.fpsCapSkipped.Set(
				Schema.fpsCapSkips(patch.fpsCapSkipped) :: AccountData.NameSet
			)
		end

		updateCustom(settings, values)

		const keybinds = patch.keybinds
		if keybinds ~= nil then
			for _, action in Schema.keybindActions do
				setKey(settings.keybinds[action], (keybinds :: any)[action])
			end

			-- Walked from the configured emotes rather than from what arrived, so a
			-- client cannot save a key under a name this game has never heard of.
			const emotes = keybinds.emotes
			if emotes ~= nil then
				for _, emote in Schema.emoteKeybinds do
					setKey(settings.keybinds.emotes.Child(emote), emotes[emote])
				end
			end
		end
	end)
end

function SettingsService.start(): ()
	if started then
		return
	end
	started = true

	BlinkServer.UpdateSettings.On(updateSettings)
end

return SettingsService
