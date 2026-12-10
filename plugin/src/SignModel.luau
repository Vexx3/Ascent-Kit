const SignModel = {}

export type Sign = {
	instance: Instance,
	target: Instance?,
}

const NAMES: { [string]: boolean } = {
	Sign = true,
	PortalSign = true,
	ChartLine = true,
}

const FOLDER_NAME = "Signs"
const SIGN_NAME = "Sign"

-- The same list, in the same order, as the kit's Client/Towers/TowerSigns.
const COLOR_PROPERTIES = {
	"Color",
	"Color3",
	"FillColor",
	"TextColor3",
	"ImageColor3",
	"BackgroundColor3",
}

const function isColor(target: Instance, property: string): boolean
	const ok, current = pcall(function(): unknown
		return (target :: any)[property]
	end)
	return ok and (typeof(current) == "Color3" or typeof(current) == "ColorSequence")
end

function SignModel.properties(sign: Instance): { string }?
	const named = sign:GetAttribute("SignProperty")
	if type(named) ~= "string" then
		return nil
	end
	const list: { string } = {}
	for property in string.gmatch(named, "[^,%s]+") do
		table.insert(list, property)
	end
	return if #list > 0 then list else nil
end

function SignModel.changes(sign: Instance, target: Instance): string?
	const properties = SignModel.properties(sign)
	if properties ~= nil then
		const usable: { string } = {}
		for _, property in properties do
			if isColor(target, property) then
				table.insert(usable, property)
			end
		end
		return if #usable > 0 then table.concat(usable, ", ") else nil
	end
	for _, property in COLOR_PROPERTIES do
		if isColor(target, property) then
			return property
		end
	end
	if target:FindFirstChildWhichIsA("BasePart", true) ~= nil then
		return "every part in it"
	end
	return nil
end

function SignModel.read(tower: Instance): { Sign }
	const signs: { Sign } = {}
	for _, descendant in tower:GetDescendants() do
		if NAMES[descendant.Name] ~= true then
			continue
		end
		if descendant:IsA("ObjectValue") then
			table.insert(signs, { instance = descendant, target = descendant.Value })
		elseif descendant.Name ~= SIGN_NAME then
			-- A part called Sign is just a sign. One called PortalSign was meant to be this.
			table.insert(signs, { instance = descendant, target = nil })
		end
	end
	return signs
end

function SignModel.add(tower: Instance, targets: { Instance }): number
	const taken: { [Instance]: boolean } = {}
	for _, sign in SignModel.read(tower) do
		const target = sign.target
		if target ~= nil then
			taken[target] = true
		end
	end

	local folder = tower:FindFirstChild(FOLDER_NAME)
	local added = 0
	for _, target in targets do
		if taken[target] or target == tower or tower:IsDescendantOf(target) then
			continue
		end
		if folder == nil then
			const made = Instance.new("Folder")
			made.Name = FOLDER_NAME
			made.Parent = tower
			folder = made
		end
		const pointer = Instance.new("ObjectValue")
		pointer.Name = SIGN_NAME
		pointer.Value = target
		pointer.Parent = folder
		taken[target] = true
		added += 1
	end
	return added
end

return SignModel
