const HttpService = game:GetService("HttpService")
const LogService = game:GetService("LogService")
const MemoryStoreService = game:GetService("MemoryStoreService")

const LagFree = require("@Shared/Teleport/LagFree")
const PersonalServerCode = require("@Shared/Teleport/PersonalServerCode")

export type Record = {
	privateServerId: string,
	placeId: number,
	worldId: string,
	areaId: string,
	ownerUserId: number,
	sharingEnabled: boolean,
	closesAt: number?,
}

type UpdateStatus = "Updated" | "Missing" | "Failed"

-- v1 records carried ReserveServerAsync access codes, which this version never reads.
const codeMap = MemoryStoreService:GetHashMap("Ascent_PersonalServers_v2")

const ServerCodes = {}

const function parseRecord(value: unknown): Record?
	if typeof(value) ~= "table" then
		return nil
	end

	const record = (value :: unknown) :: { [string]: unknown }
	if
		type(record.privateServerId) ~= "string"
		or type(record.placeId) ~= "number"
		or type(record.worldId) ~= "string"
		or type(record.areaId) ~= "string"
		or type(record.ownerUserId) ~= "number"
		or (record.sharingEnabled ~= nil and type(record.sharingEnabled) ~= "boolean")
		or (record.closesAt ~= nil and type(record.closesAt) ~= "number")
	then
		return nil
	end
	const rawSharingEnabled = record.sharingEnabled
	const rawClosesAt = record.closesAt

	return {
		privateServerId = record.privateServerId,
		placeId = record.placeId,
		worldId = record.worldId,
		areaId = record.areaId,
		ownerUserId = record.ownerUserId,
		sharingEnabled = if type(rawSharingEnabled) == "boolean" then rawSharingEnabled else true,
		closesAt = if type(rawClosesAt) == "number" then rawClosesAt else nil,
	}
end

const function matches(left: Record, right: Record): boolean
	return left.privateServerId == right.privateServerId
		and left.placeId == right.placeId
		and left.worldId == right.worldId
		and left.areaId == right.areaId
		and left.ownerUserId == right.ownerUserId
end

const function makeCode(): string
	const compactGuid = string.gsub(string.lower(HttpService:GenerateGUID(false)), "-", "")
	const randomHex = string.sub(compactGuid, 1, 12)
		.. string.sub(compactGuid, 14, 16)
		.. string.sub(compactGuid, 18)
	return string.sub(randomHex, 1, PersonalServerCode.length)
end

function ServerCodes.removeAsync(code: string, expectedRecord: Record): ()
	const success, errorMessage = pcall(function()
		-- nil cancels UpdateAsync. A short-lived false value expires the matching
		-- record without a separate removal that could delete its replacement.
		codeMap:UpdateAsync(code, function(existing: unknown): unknown
			const current = parseRecord(existing)
			return if current ~= nil and matches(current, expectedRecord) then false else nil
		end, 1)
	end)
	if not success then
		LogService:Warn(
			"Could not remove a personal server code: {reason}",
			{ reason = tostring(errorMessage) }
		)
	end
end

function ServerCodes.claimAsync(record: Record, expiration: number): string?
	for _ = 1, 8 do
		const code = makeCode()
		const success, value = pcall(function()
			return codeMap:UpdateAsync(code, function(existing: unknown): unknown
				if existing ~= nil then
					return nil
				end
				return record
			end, expiration)
		end)
		if not success then
			LogService:Warn(
				"Could not save a personal server code: {reason}",
				{ reason = tostring(value) }
			)
			return nil
		end

		const saved = parseRecord(value)
		if
			saved ~= nil
			and matches(saved, record)
			and saved.sharingEnabled == record.sharingEnabled
		then
			return code
		end
	end
	return nil
end

function ServerCodes.updateExistingAsync(
	code: string,
	record: Record,
	expiration: number,
	wasSharing: boolean
): UpdateStatus
	local updated = false
	const success, reason = pcall(function()
		codeMap:UpdateAsync(code, function(existing: unknown): unknown
			const current = parseRecord(existing)
			updated = current ~= nil
				and matches(current, record)
				and current.sharingEnabled == wasSharing
			return if updated then record else nil
		end, expiration)
	end)
	if not success then
		LogService:Warn(
			"Could not update a personal server code: {reason}",
			{ reason = tostring(reason) }
		)
		return "Failed"
	end
	return if updated then "Updated" else "Missing"
end

const function ownerKey(userId: number): string
	return `owner:{userId}`
end

function ServerCodes.saveOwnerAsync(record: Record, expiration: number): ()
	const success, errorMessage = pcall(function()
		codeMap:SetAsync(ownerKey(record.ownerUserId), record, expiration)
	end)
	if not success then
		LogService:Warn(
			"Could not save where a personal server's owner can return to: {reason}",
			{ reason = tostring(errorMessage) }
		)
	end
end

function ServerCodes.readOwnerAsync(userId: number): Record?
	const success, value = pcall(function()
		return codeMap:GetAsync(ownerKey(userId))
	end)
	if not success then
		LogService:Warn(
			"Could not read where a player can return to: {reason}",
			{ reason = tostring(value) }
		)
		return nil
	end
	return parseRecord(value)
end

function ServerCodes.removeOwnerAsync(record: Record): ()
	ServerCodes.removeAsync(ownerKey(record.ownerUserId), record)
end

const function towersKey(privateServerId: string): string
	return `towers:{privateServerId}`
end

const function parseTowers(value: unknown): { string }?
	if typeof(value) ~= "table" then
		return nil
	end
	const towers: { string } = {}
	for _, name in (value :: unknown) :: { unknown } do
		if type(name) ~= "string" or name == "" or #name > LagFree.MAX_LENGTH then
			return nil
		end
		table.insert(towers, name)
	end
	if #towers == 0 or #towers > LagFree.MAX_TOWERS then
		return nil
	end
	return towers
end

function ServerCodes.saveTowersAsync(
	privateServerId: string,
	towers: { string },
	expiration: number
): boolean
	const success, errorMessage = pcall(function()
		codeMap:SetAsync(towersKey(privateServerId), towers, expiration)
	end)
	if not success then
		LogService:Warn(
			"Could not save the towers a lag free server keeps: {reason}",
			{ reason = tostring(errorMessage) }
		)
	end
	return success
end

function ServerCodes.readTowersAsync(privateServerId: string): (boolean, { string }?)
	const success, value = pcall(function()
		return codeMap:GetAsync(towersKey(privateServerId))
	end)
	if not success then
		LogService:Warn(
			"Could not read the towers a lag free server keeps: {reason}",
			{ reason = tostring(value) }
		)
		return false, nil
	end
	return true, parseTowers(value)
end

function ServerCodes.readAsync(code: string): Record?
	const success, value = pcall(function()
		return codeMap:GetAsync(code)
	end)
	if not success then
		LogService:Warn(
			"Could not read a personal server code: {reason}",
			{ reason = tostring(value) }
		)
		return nil
	end
	return parseRecord(value)
end

return ServerCodes
