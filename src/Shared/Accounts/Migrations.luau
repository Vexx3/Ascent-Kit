--[=[
	Carries older saves forward, fanofpixels' Multi-Tower Kit's among them,
	never destroying what cannot be rebuilt nor granting what cannot be proved.
	Step numbers are append-only: Scribe needs every number from 2 up.
]=]

const Formatting = require("@Shared/Formatting")
const ProjectConfig = require("@Config/Project")
const SettingsConfig = require("@Config/Settings")
const TowersConfig = require("@Config/Towers")

const Migrations = {}

const function normalise(name: string): string
	return string.lower(Formatting.trim(name))
end

const acronymByName: { [string]: string? } = {}
for acronym, tower in TowersConfig.towers do
	const name = normalise(tower.name)
	const existing = acronymByName[name]
	if name ~= "" and (existing == nil or acronym < existing) then
		acronymByName[name] = acronym
	end
end

const function acronymFor(key: string): string
	if TowersConfig.towers[key] ~= nil then
		return key
	end
	return acronymByName[normalise(key)] or key
end

const function fromProfileServiceKit(data: { [string]: any }): ()
	if data.Towers == nil and data.CompletedTowers == nil and data.Settings == nil then
		return
	end

	if data.eloHistoryImported == true then
		return
	end

	if type(data.Towers) == "number" then
		data.towers = math.max(math.floor(data.Towers), 0)
	end

	if type(data.CompletedTowers) == "table" then
		const completed: { string } = {}
		const seen: { [string]: boolean } = {}
		for key in data.CompletedTowers do
			if type(key) ~= "string" or key == "" then
				continue
			end
			const acronym = acronymFor(key)
			if not seen[acronym] then
				seen[acronym] = true
				table.insert(completed, acronym)
			end
		end
		table.sort(completed)
		data.completedTowers = completed

		data.eloTowers = table.clone(completed)
	end

	data.Towers = nil
	data.CompletedTowers = nil
	data.Inventory = nil
	data.Settings = nil

	data.eloHistoryImported = true
end

function Migrations.repairTowerKeys(data: { [string]: any }): ()
	for _, field in { "completedTowers", "completedAjTowers", "eloTowers", "eloAjTowers" } do
		const saved = data[field]
		if type(saved) ~= "table" then
			continue
		end

		const repaired: { string } = {}
		const seen: { [string]: boolean } = {}
		local changed = false
		for _, key in saved do
			if type(key) ~= "string" or key == "" then
				changed = true
				continue
			end

			const acronym = acronymFor(key)
			if acronym ~= key or seen[acronym] then
				changed = true
			end
			if not seen[acronym] then
				seen[acronym] = true
				table.insert(repaired, acronym)
			end
		end

		if changed then
			table.sort(repaired)
			data[field] = repaired
		end
	end
end

const function renameRestartOnDeath(data: { [string]: any }): ()
	const settings = data.settings
	if type(settings) ~= "table" or settings.resetOnDeath == nil then
		return
	end
	if settings.restartOnDeath == nil then
		settings.restartOnDeath = settings.resetOnDeath == true
	end
	settings.resetOnDeath = nil
end

const function restartModeFromDelay(data: { [string]: any }): ()
	const settings = data.settings
	if type(settings) ~= "table" or type(settings.quickResetDelay) ~= "number" then
		return
	end
	if settings.quickResetDelay > ProjectConfig.timings.maximumQuickResetDelay then
		settings.restartMode = "Off"
		settings.quickResetDelay = SettingsConfig.quickResetDelay
	end
end

Migrations.steps = {
	[2] = fromProfileServiceKit,
	[3] = renameRestartOnDeath,
	[4] = restartModeFromDelay,
}

-- Also run on a save read offline, which Scribe hands back unmigrated. Safe to
-- repeat: it does nothing to a save that is not in the old kit's shape.
Migrations.fromProfileServiceKit = fromProfileServiceKit

return Migrations
