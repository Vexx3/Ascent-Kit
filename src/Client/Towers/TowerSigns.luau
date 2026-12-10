const Workspace = game:GetService("Workspace")

const Instances = require("@Shared/Instances")
const VisualsConfig = require("@Config/Visuals")

type State = "none" | "normal" | "alljumps"

type Tower = {
	signs: { ObjectValue },
	state: State,
}

const TOWERS = Instances.waitForChildAsync(Workspace, "Towers")

const SIGN_SELECTOR = "ObjectValue#Sign, ObjectValue#PortalSign, ObjectValue#ChartLine"

-- The first of these a sign's target has, as a Color3 or ColorSequence, is what a
-- win colours. The plugin's SignModel keeps the same list, to say which can't.
const COLOR_PROPERTIES = {
	"Color",
	"Color3",
	"FillColor",
	"TextColor3",
	"ImageColor3",
	"BackgroundColor3",
}

const towers: { [string]: Tower? } = {}

const TowerSigns = {}

const function setColor(target: Instance, property: string, color: Color3): boolean
	const readable, current = Instances.readProperty(target, property)
	if not readable then
		return false
	end
	const value: unknown = if typeof(current) == "Color3"
		then color
		elseif typeof(current) == "ColorSequence" then ColorSequence.new(color)
		else nil
	if value == nil then
		return false
	end
	return Instances.writeProperty(target, property, value)
end

const function propertiesOf(sign: ObjectValue): { string }?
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

const function colorOf(sign: ObjectValue, state: State): Color3
	const override =
		sign:GetAttribute(if state == "alljumps" then "AllJumpsColor" else "BeatenColor")
	if typeof(override) == "Color3" then
		return override
	end
	return if state == "alljumps"
		then VisualsConfig.towerSigns.allJumpsBeaten
		else VisualsConfig.towerSigns.beaten
end

const function paint(target: Instance, properties: { string }?, color: Color3): ()
	if properties ~= nil then
		for _, property in properties do
			setColor(target, property, color)
		end
		return
	end
	for _, property in COLOR_PROPERTIES do
		if setColor(target, property, color) then
			return
		end
	end
	for _, part in target:QueryDescendants("BasePart") do
		(part :: BasePart).Color = color
	end
end

const function paintSign(tower: Tower, sign: ObjectValue): ()
	const target = sign.Value
	if tower.state == "none" or target == nil then
		return
	end
	paint(target, propertiesOf(sign), colorOf(sign, tower.state))
end

-- A sign's target may be outside the streaming radius: its ObjectValue is empty
-- until it streams in, and a model's parts can arrive after the model does.
const function follow(tower: Tower, sign: ObjectValue): ()
	local watching: RBXScriptConnection? = nil
	const function watch(): ()
		if watching ~= nil then
			watching:Disconnect()
			watching = nil
		end
		const target = sign.Value
		if target == nil or target:IsA("BasePart") then
			return
		end
		watching = target.DescendantAdded:Connect(function(descendant)
			if
				tower.state ~= "none"
				and descendant:IsA("BasePart")
				and propertiesOf(sign) == nil
			then
				descendant.Color = colorOf(sign, tower.state)
			end
		end)
	end
	sign.Changed:Connect(function()
		watch()
		paintSign(tower, sign)
	end)
	watch()
end

const function markCompleted(acronym: string, allJumps: boolean): ()
	const tower = towers[acronym]
	if tower == nil then
		return
	end
	if allJumps then
		if tower.state == "normal" then
			return
		end
		tower.state = "alljumps"
	else
		tower.state = "normal"
	end
	for _, sign in tower.signs do
		paintSign(tower, sign)
	end
end

function TowerSigns.updateCompletedTowers(data: {
	read completedTowers: { string }?,
	read completedAjTowers: { string }?,
}?): ()
	if data == nil then
		return
	end
	if data.completedAjTowers ~= nil then
		for _, acronym in data.completedAjTowers do
			markCompleted(acronym, true)
		end
	end
	if data.completedTowers ~= nil then
		for _, acronym in data.completedTowers do
			markCompleted(acronym, false)
		end
	end
end

function TowerSigns.start(): ()
	for _, towerFolder in TOWERS:GetChildren() do
		const tower: Tower = { signs = {}, state = "none" }
		for _, descendant in towerFolder:QueryDescendants(SIGN_SELECTOR) do
			const sign = descendant :: ObjectValue
			table.insert(tower.signs, sign)
			follow(tower, sign)
		end
		towers[towerFolder.Name] = tower
	end
end

return TowerSigns
