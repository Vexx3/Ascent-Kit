const WorldsConfig = require("@Config/Worlds")

const PersonalServerCode = {
	length = math.clamp(math.floor(WorldsConfig.personalServers.codeLength), 8, 30),
}

function PersonalServerCode.normalize(text: string): string?
	if #text > PersonalServerCode.length + 8 then
		return nil
	end
	const code = string.lower((string.gsub(text, "%s+", "")))
	if #code ~= PersonalServerCode.length or string.match(code, "^[0-9a-f]+$") == nil then
		return nil
	end
	return code
end

return PersonalServerCode
