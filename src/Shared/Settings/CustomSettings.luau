const ClientInput = require("@Shared/ClientInput")
const ConfigTypes = require("@Shared/ConfigTypes")
const CustomSettingsConfig = require("@Config/CustomSettings")

type CustomSetting = ConfigTypes.CustomSetting
type CustomSettingValues = ConfigTypes.CustomSettingValues
type Settings = ConfigTypes.Settings

const CustomSettings = {}

const NONE: CustomSettingValues = { toggles = {}, numbers = {}, choices = {} }

const warned: { [string]: boolean? } = {}

function CustomSettings.keys(): { string }
	const keys: { string } = {}
	for key in CustomSettingsConfig do
		table.insert(keys, key)
	end
	table.sort(keys)
	return keys
end

function CustomSettings.declaration(key: string): CustomSetting?
	return CustomSettingsConfig[key]
end

const function valuesOf(settings: Settings?): CustomSettingValues
	const custom = if settings ~= nil then settings.custom else nil
	return if custom ~= nil then custom else NONE
end

--[=[
	One saved value from either side: the client reads a plain table and the
	server a Scribe accessor, which would otherwise pass for a saved value.
]=]
const function read(map: unknown, key: string): unknown
	const stored = (map :: { [string]: unknown })[key]
	if type(stored) == "table" then
		const get = (stored :: { [string]: unknown }).Get
		if type(get) == "function" then
			return (get :: () -> unknown)()
		end
	end
	return stored
end

const function missing(key: string, wanted: string): ()
	if warned[key] then
		return
	end
	warned[key] = true
	warn(`Config > CustomSettings has no {wanted} called "{key}". Check the spelling.`)
end

function CustomSettings.toggle(settings: Settings?, key: string): boolean
	const declaration = CustomSettingsConfig[key]
	if declaration == nil or declaration.kind ~= "toggle" then
		missing(key, "toggle")
		return false
	end
	const stored = read(valuesOf(settings).toggles, key)
	return if type(stored) == "boolean" then stored else declaration.default
end

function CustomSettings.number(settings: Settings?, key: string): number
	const declaration = CustomSettingsConfig[key]
	if declaration == nil or declaration.kind ~= "number" then
		missing(key, "number setting")
		return 0
	end
	const stored = read(valuesOf(settings).numbers, key)
	return if type(stored) == "number" then stored else declaration.default
end

function CustomSettings.choice(settings: Settings?, key: string): string
	const declaration = CustomSettingsConfig[key]
	if declaration == nil or declaration.kind ~= "choice" then
		missing(key, "choice setting")
		return ""
	end
	const stored = read(valuesOf(settings).choices, key)
	return if type(stored) == "string" then stored else declaration.default
end

function CustomSettings.key(settings: Settings?, key: string): string
	const declaration = CustomSettingsConfig[key]
	if declaration == nil or declaration.kind ~= "key" then
		missing(key, "key setting")
		return ""
	end
	const stored = read(valuesOf(settings).choices, key)
	return if type(stored) == "string" then stored else declaration.default
end

function CustomSettings.accept(key: string, value: unknown): (boolean | number | string)?
	const declaration = CustomSettingsConfig[key]
	if declaration == nil then
		return nil
	end

	if declaration.kind == "toggle" then
		return if type(value) == "boolean" then value else nil
	end

	if declaration.kind == "number" then
		if not ClientInput.isFinite(value) then
			return nil
		end
		return math.clamp(value :: number, declaration.min, declaration.max)
	end

	if declaration.kind == "key" then
		return ClientInput.keyCode(value)
	end

	if type(value) ~= "string" then
		return nil
	end
	return if table.find(declaration.options, value) ~= nil then value else nil
end

return CustomSettings
