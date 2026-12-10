const LogService = game:GetService("LogService")
const Workspace = game:GetService("Workspace")

const LagFree = require("@Shared/Teleport/LagFree")
const ServerCodes = require("@Server/Teleport/PersonalServers/ServerCodes")
const TeleportService = require("@Server/Teleport/TeleportService")
const TowersConfig = require("@Config/Towers")

const READ_ATTEMPTS = 3

const LagFreeService = {}

local kept: { string }? = nil
const removedTowers: { [string]: true? } = {}
local started = false

function LagFreeService.removed(name: string): boolean
	if removedTowers[name] == true then
		return true
	end
	const rush = TowersConfig.rushes[name]
	if rush == nil then
		return false
	end
	for _, tower in rush.towers do
		if removedTowers[tower] == true then
			return true
		end
	end
	return false
end

function LagFreeService.towers(): { string }?
	return kept
end

const function readAsync(privateServerId: string): { string }?
	for attempt = 1, READ_ATTEMPTS do
		const answered, towers = ServerCodes.readTowersAsync(privateServerId)
		if answered then
			return towers
		end
		if attempt < READ_ATTEMPTS then
			task.wait(attempt)
		end
	end
	LogService:Warn("A lag free server could not read its towers, so it keeps every tower")
	return nil
end

const function destination(portal: Instance): string?
	for _, name in { "TowerPortal", "TowerRush" } do
		const value = portal:FindFirstChild(name)
		if value ~= nil and value:IsA("StringValue") then
			return value.Value
		end
	end
	return nil
end

const function apply(towers: { string }): ()
	const folder = Workspace:FindFirstChild("Towers")
	if folder == nil then
		return
	end

	const keep: { [string]: true } = {}
	const here: { string } = {}
	for _, name in towers do
		keep[name] = true
		if folder:FindFirstChild(name) ~= nil then
			table.insert(here, name)
		end
	end
	if #here == 0 then
		LogService:Warn(
			"A lag free server was asked for {towers}, none of which this place has, "
				.. "so it keeps every tower",
			{ towers = table.concat(towers, ", ") }
		)
		return
	end

	for _, child in folder:GetChildren() do
		if TowersConfig.towers[child.Name] ~= nil and keep[child.Name] == nil then
			removedTowers[child.Name] = true
			child:Destroy()
		end
	end

	const portals = Workspace:FindFirstChild("Portals")
	if portals ~= nil then
		for _, portal in portals:GetChildren() do
			const target = destination(portal)
			if target ~= nil and LagFreeService.removed(target) then
				portal:Destroy()
			end
		end
	end

	kept = towers
	LagFree.publish(here)
end

function LagFreeService.startAsync(): ()
	if started then
		return
	end
	started = true
	if not TeleportService.isReservedServer() then
		return
	end
	const towers = readAsync(game.PrivateServerId)
	if towers ~= nil then
		apply(towers)
	end
end

function LagFreeService.refreshAsync(expiration: number): ()
	const towers = kept
	if towers ~= nil then
		ServerCodes.saveTowersAsync(game.PrivateServerId, towers, expiration)
	end
end

return LagFreeService
