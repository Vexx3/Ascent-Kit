const DEFAULT_CHECKPOINT_SIZE = Vector3.new(8, 8, 8)

const CHECKPOINT_SIZE_KEY = "checkpointSize"

-- Which Area each place is, when its Place ID does not say. Kept here rather
-- than as an attribute because Save As would copy an attribute into the next
-- Ring. Every unpublished place shares the key 0.
const AREA_KEY = "areaByPlace"

const GUIDES_KEY = "cameraGuides"

local store: Plugin? = nil

const PluginSettings = {}

const function axis(value: unknown, fallback: number): number
	-- NaN would otherwise be written straight into a part's Size.
	if type(value) ~= "number" or math.isnan(value) then
		return fallback
	end
	return math.clamp(value, 0.05, 2048)
end

function PluginSettings.setStore(pluginObject: Plugin): ()
	store = pluginObject
end

function PluginSettings.checkpointSize(): Vector3
	const plugin = store
	if plugin == nil then
		return DEFAULT_CHECKPOINT_SIZE
	end

	const ok, saved = pcall(function()
		return plugin:GetSetting(CHECKPOINT_SIZE_KEY)
	end)
	if not ok or type(saved) ~= "table" then
		return DEFAULT_CHECKPOINT_SIZE
	end

	return Vector3.new(
		axis(saved.x, DEFAULT_CHECKPOINT_SIZE.X),
		axis(saved.y, DEFAULT_CHECKPOINT_SIZE.Y),
		axis(saved.z, DEFAULT_CHECKPOINT_SIZE.Z)
	)
end

function PluginSettings.setCheckpointSize(size: Vector3): ()
	const plugin = store
	if plugin == nil then
		return
	end
	pcall(function()
		plugin:SetSetting(CHECKPOINT_SIZE_KEY, { x = size.X, y = size.Y, z = size.Z })
	end)
end

function PluginSettings.areaOverride(): string?
	const plugin = store
	if plugin == nil then
		return nil
	end

	const ok, saved = pcall(function()
		return plugin:GetSetting(AREA_KEY)
	end)
	if not ok or type(saved) ~= "table" then
		return nil
	end

	const picked = saved[tostring(game.PlaceId)]
	return if type(picked) == "string" and picked ~= "" then picked else nil
end

function PluginSettings.setAreaOverride(areaId: string?): ()
	const plugin = store
	if plugin == nil then
		return
	end

	pcall(function()
		const existing = plugin:GetSetting(AREA_KEY)
		const byPlace: { [string]: string? } = if type(existing) == "table" then existing else {}
		byPlace[tostring(game.PlaceId)] = areaId
		plugin:SetSetting(AREA_KEY, byPlace)
	end)
end

function PluginSettings.cameraGuides(): boolean
	const plugin = store
	if plugin == nil then
		return true
	end
	const ok, saved = pcall(function()
		return plugin:GetSetting(GUIDES_KEY)
	end)
	return not (ok and saved == false)
end

function PluginSettings.setCameraGuides(on: boolean): ()
	const plugin = store
	if plugin == nil then
		return
	end
	pcall(function()
		plugin:SetSetting(GUIDES_KEY, on)
	end)
end

-- Plugin settings are shared by every DataModel the plugin runs in, which is how
-- a playtest's errors reach the report printed back in edit mode.
function PluginSettings.setPlaytestLog(role: string, log: unknown): ()
	const plugin = store
	if plugin == nil then
		return
	end
	pcall(function()
		plugin:SetSetting(`playtestLog_{role}`, log)
	end)
end

function PluginSettings.playtestLog(role: string): unknown
	const plugin = store
	if plugin == nil then
		return nil
	end
	const ok, saved = pcall(function(): unknown
		return plugin:GetSetting(`playtestLog_{role}`)
	end)
	return if ok then saved else nil
end

return PluginSettings
