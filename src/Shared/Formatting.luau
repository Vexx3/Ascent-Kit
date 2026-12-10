const ConfigTypes = require("@Shared/ConfigTypes")
const MessagesConfig = require("@Config/Messages")
const ProjectConfig = require("@Config/Project")

const RICH_TEXT_ESCAPES = {
	["&"] = "&amp;",
	["<"] = "&lt;",
	[">"] = "&gt;",
	['"'] = "&quot;",
	["'"] = "&apos;",
}

const Formatting = {}

function Formatting.fill(template: string, values: { [string]: string }): string
	return (string.gsub(template, "{(%w+)}", values))
end

function Formatting.trim(text: string): string
	return string.match(text, "^%s*(.-)%s*$") or ""
end

function Formatting.escapeRichText(text: string): string
	return (string.gsub(text, "[&<>\"']", RICH_TEXT_ESCAPES))
end

function Formatting.headshot(userId: number, size: number): string
	return `rbxthumb://type=AvatarHeadShot&id={userId}&w={size}&h={size}`
end

function Formatting.hasImage(asset: string?): boolean
	return asset ~= nil and asset ~= "" and asset ~= "rbxassetid://0"
end

const function colorAlong(colors: { Color3 }, t: number): Color3
	const position = t * (#colors - 1)
	const index = math.min(math.floor(position), #colors - 2)
	return colors[index + 1]:Lerp(colors[index + 2], position - index)
end

function Formatting.chatTag(style: ConfigTypes.ChatTag): string
	const colors = style.colors
	if colors ~= nil and #colors >= 2 then
		const characters: { string } = {}
		for _, codepoint in utf8.codes(style.text) do
			table.insert(characters, utf8.char(codepoint))
		end
		const last = math.max(#characters - 1, 1)
		for index, character in characters do
			const color = colorAlong(colors, (index - 1) / last)
			characters[index] =
				`<font color="#{color:ToHex()}">{Formatting.escapeRichText(character)}</font>`
		end
		return table.concat(characters)
	end

	local color = if colors ~= nil then colors[1] else nil
	if color == nil then
		color = style.color
	end
	if color == nil then
		return style.text
	end
	return `<font color="#{color:ToHex()}">{style.text}</font>`
end

function Formatting.currencyWord(amount: number): string
	return if amount == 1 then ProjectConfig.currencyWord else ProjectConfig.currencyWordPlural
end

function Formatting.formatCooldown(seconds: number): string
	const words = MessagesConfig.durations
	const function amount(count: number, one: string, many: string): string
		return if count == 1 then one else Formatting.fill(many, { Count = tostring(count) })
	end

	const days = math.floor(seconds / 86400)
	if days >= 7 then
		return amount(math.floor(days / 7), words.week, words.weeks)
	elseif days >= 1 then
		return amount(days, words.day, words.days)
	end
	const hours = math.floor(seconds / 3600)
	if hours >= 1 then
		return amount(hours, words.hour, words.hours)
	end
	const minutes = math.floor(seconds / 60)
	if minutes >= 1 then
		return amount(minutes, words.minute, words.minutes)
	end
	return Formatting.fill(words.seconds, { Count = tostring(math.max(0, math.floor(seconds))) })
end

function Formatting.formatBoosts(boosts: { [string]: string }): string
	const names = {}
	for _, displayName in boosts do
		table.insert(names, displayName)
	end

	return table.concat(names, ", ")
end

return Formatting
