const Workspace = game:GetService("Workspace")

const ConfigTypes = require("@Shared/ConfigTypes")
const Difficulty = require("@Shared/Towers/Difficulty")
const Formatting = require("@Shared/Formatting")
const MessagesConfig = require("@Config/Messages")
const WorldsConfig = require("@Config/Worlds")

type Area = ConfigTypes.TeleportArea

const MAX_TOWERS = 30
const MAX_LENGTH = 32
const SEPARATOR = ","
const ATTRIBUTE = "AscentLagFree"

const LagFree = {
	MAX_TOWERS = MAX_TOWERS,
	MAX_LENGTH = MAX_LENGTH,
}

function LagFree.enabled(): boolean
	const personal = WorldsConfig.personalServers
	return personal.enabled ~= false and personal.lagFree == true and MessagesConfig.lagFree ~= nil
end

function LagFree.split(text: string): { string }
	const entries: { string } = {}
	for _, piece in string.split(text, SEPARATOR) do
		const entry = Formatting.trim(piece)
		if entry ~= "" then
			table.insert(entries, entry)
		end
	end
	return entries
end

function LagFree.match(entry: string): string?
	if #entry > MAX_LENGTH then
		return nil
	end
	const lowered = string.lower(entry)
	for acronym in Difficulty.allTowers() do
		if string.lower(acronym) == lowered then
			return acronym
		end
	end
	return nil
end

function LagFree.describe(names: { string }): string
	const described: { string } = {}
	for _, name in names do
		table.insert(described, Formatting.escapeRichText(string.sub(name, 1, MAX_LENGTH)))
	end
	return table.concat(described, ", ")
end

function LagFree.choose(entries: { string }, area: Area): ({ string }?, string?)
	const messages = MessagesConfig.lagFree
	if #entries == 0 or messages == nil or not LagFree.enabled() then
		return {}, nil
	end
	if #entries > MAX_TOWERS then
		return nil, Formatting.fill(messages.tooMany, { Count = tostring(MAX_TOWERS) })
	end

	const inArea = Difficulty.towersInArea(area.id)
	const towers: { string } = {}
	const unknown: { string } = {}
	const elsewhere: { string } = {}
	for _, entry in entries do
		const acronym = LagFree.match(entry)
		if acronym == nil then
			table.insert(unknown, entry)
		elseif inArea[acronym] == nil then
			table.insert(elsewhere, acronym)
		elseif table.find(towers, acronym) == nil then
			table.insert(towers, acronym)
		end
	end

	if #unknown > 0 then
		return nil, Formatting.fill(messages.unknown, { Towers = LagFree.describe(unknown) })
	end
	if #elsewhere > 0 then
		return nil,
			Formatting.fill(messages.elsewhere, {
				Towers = LagFree.describe(elsewhere),
				Area = Formatting.escapeRichText(area.name),
			})
	end
	return towers, nil
end

function LagFree.publish(towers: { string }): ()
	const folder = Workspace:FindFirstChild("Towers")
	if folder ~= nil then
		folder:SetAttribute(ATTRIBUTE, table.concat(towers, SEPARATOR))
	end
end

function LagFree.here(): { string }?
	const folder = Workspace:FindFirstChild("Towers")
	const value = if folder ~= nil then folder:GetAttribute(ATTRIBUTE) else nil
	if type(value) ~= "string" or value == "" then
		return nil
	end
	return string.split(value, SEPARATOR)
end

function LagFree.changed(): RBXScriptSignal?
	const folder = Workspace:FindFirstChild("Towers")
	return if folder ~= nil then folder:GetAttributeChangedSignal(ATTRIBUTE) else nil
end

return LagFree
