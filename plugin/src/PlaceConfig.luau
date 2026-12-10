const ServerScriptService = game:GetService("ServerScriptService")
const StarterGui = game:GetService("StarterGui")

const ConfigModules = require("@Plugin/ConfigModules")
const ConfigWriter = require("@Plugin/ConfigWriter")
const PluginSettings = require("@Plugin/PluginSettings")

const PlaceConfig = {}

export type Area = {
	world: string,
	id: string,
	name: string,
	placeId: number,
}

const read = ConfigModules.read

const asText = ConfigModules.asText

function PlaceConfig.isReadable(): boolean
	return read("Project") ~= nil
end

function PlaceConfig.hubPlaceId(): number
	const config = read("Worlds")
	const id = if config ~= nil then config.hubPlaceId else nil
	return if type(id) == "number" then id else 0
end

function PlaceConfig.isHub(): boolean
	const server = ServerScriptService:FindFirstChild("Server")
	if server ~= nil and server:FindFirstChild("HubServer") ~= nil then
		return true
	end
	-- A hub handed out without its code still has its screen.
	if StarterGui:FindFirstChild("RingSelect") ~= nil then
		return true
	end
	const hub = PlaceConfig.hubPlaceId()
	return hub > 0 and game.PlaceId == hub
end

function PlaceConfig.practiceEnabled(): boolean
	const project = read("Project")
	if project == nil then
		return true
	end
	return project.practiceEnabled ~= false
end

function PlaceConfig.chatChannel(): string
	const chat = read("Chat")
	const messages = if chat ~= nil then chat.messages else nil
	const channel = if type(messages) == "table" then asText(messages.channel) else nil
	return channel or "RBXSystem"
end

function PlaceConfig.teamNames(): { string }
	const project = read("Project")
	const teams = if project ~= nil then project.teamNames else nil
	if type(teams) ~= "table" then
		return {}
	end

	const names: { string } = {}
	for _, key in { "start", "winners" } do
		const name = asText(teams[key])
		if name ~= nil then
			table.insert(names, name)
		end
	end
	return names
end

function PlaceConfig.areas(): { Area }
	const list: { Area } = {}
	const config = read("Worlds")
	const worlds = if config ~= nil then config.worlds else nil
	if type(worlds) ~= "table" then
		return list
	end

	for _, worldValue in worlds :: { unknown } do
		const world = ConfigModules.asTable(worldValue)
		if world == nil or type(world.areas) ~= "table" then
			continue
		end
		const worldId = asText(world.id)
		if worldId == nil then
			continue
		end
		for _, areaValue in world.areas :: { unknown } do
			const area = ConfigModules.asTable(areaValue)
			if area == nil then
				continue
			end
			const areaId = asText(area.id)
			if areaId == nil then
				continue
			end
			table.insert(list, {
				world = worldId,
				id = areaId,
				name = asText(area.name) or areaId,
				placeId = if type(area.placeId) == "number" then area.placeId else 0,
			})
		end
	end
	return list
end

function PlaceConfig.areaChoices(): ({ string }, { [string]: string })
	const ids: { string } = {}
	const names: { [string]: string } = {}
	for _, area in PlaceConfig.areas() do
		table.insert(ids, area.id)
		names[area.id] = area.name
	end
	return ids, names
end

function PlaceConfig.currentArea(): Area?
	const list = PlaceConfig.areas()

	const placeId = game.PlaceId
	if placeId > 0 then
		for _, area in list do
			if area.placeId == placeId then
				return area
			end
		end
	end

	const override = PluginSettings.areaOverride()
	if override == nil then
		return nil
	end
	for _, area in list do
		if area.id == override then
			return area
		end
	end
	return nil
end

function PlaceConfig.setHubPlaceIdAsync(placeId: number): (boolean, string)
	const ok, failure = ConfigWriter.editAsync("Worlds", function(source: string)
		const updated, count = string.gsub(source, "(\n%s*hubPlaceId%s*=%s*)%d+", `%1{placeId}`, 1)
		if count == 0 then
			return nil, "Couldn't find `hubPlaceId = ` in Config > Worlds."
		end
		return updated, nil
	end)
	if not ok then
		return false, failure or "Studio didn't save the change to Config > Worlds."
	end
	return true, ConfigWriter.said(`Config > Worlds now says the hub is {placeId}.`)
end

return PlaceConfig
