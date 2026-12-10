const Lighting = game:GetService("Lighting")
const TweenService = game:GetService("TweenService")
const Workspace = game:GetService("Workspace")

const Instances = require("@Shared/Instances")
const RingSelectConfig = require("@Config/RingSelect")
const WarnOnce = require("@Client/UI/WarnOnce")

const FOLDER_NAME = "Lighting"

const TWEENABLE: { [string]: true? } = {
	Ambient = true,
	Brightness = true,
	ColorShift_Bottom = true,
	ColorShift_Top = true,
	ExposureCompensation = true,
	FogColor = true,
	FogEnd = true,
	FogStart = true,
	OutdoorAmbient = true,
	ClockTime = true,
	GeographicLatitude = true,
	EnvironmentDiffuseScale = true,
	EnvironmentSpecularScale = true,
	ShadowSoftness = true,
}

const placeDefaults: { [string]: unknown } = {}
local currentTween: Tween? = nil
local warnOnce = WarnOnce.forPrefix("Ring Select:")

const RingLighting = {}

const function settingsFor(areaId: string): { [string]: unknown }?
	const root = Workspace:FindFirstChild(RingSelectConfig.cameraFolder)
	if root == nil then
		return nil
	end

	const folder = root:FindFirstChild(areaId)
	if folder == nil then
		return nil
	end

	const settings = folder:FindFirstChild(FOLDER_NAME)
	if settings == nil then
		return nil
	end
	return settings:GetAttributes()
end

const function warnNotLighting(areaId: string, property: string): ()
	warnOnce(
		`{areaId}.{property}`,
		`Rings > {areaId} > {FOLDER_NAME} has an attribute "{property}", which is not a Lighting property.`
	)
end

function RingLighting.apply(areaId: string, immediate: boolean?): ()
	if currentTween ~= nil then
		currentTween:Cancel()
		currentTween = nil
	end

	const wanted = settingsFor(areaId) or {}
	const goal = table.clone(placeDefaults)

	for property, value in wanted do
		if placeDefaults[property] == nil then
			warnNotLighting(areaId, property)
			continue
		end
		goal[property] = value
	end

	const tweenGoal: { [string]: unknown } = {}
	for property, value in goal do
		if immediate ~= true and TWEENABLE[property] then
			tweenGoal[property] = value
		elseif not Instances.writeProperty(Lighting, property, value) then
			warnNotLighting(areaId, property)
		end
	end

	if next(tweenGoal) ~= nil then
		const tween = TweenService:Create(Lighting, RingSelectConfig.cameraTween, tweenGoal)
		currentTween = tween
		tween:Play()
	end
end

function RingLighting.start(): ()
	if next(placeDefaults) ~= nil then
		return
	end

	const root = Workspace:FindFirstChild(RingSelectConfig.cameraFolder)
	if root == nil then
		return
	end

	for _, folder in root:GetChildren() do
		const settings = folder:FindFirstChild(FOLDER_NAME)
		if settings == nil then
			continue
		end
		for property in settings:GetAttributes() do
			if placeDefaults[property] ~= nil then
				continue
			end
			const found, value = Instances.readProperty(Lighting, property)
			if found then
				placeDefaults[property] = value
			else
				warnNotLighting(folder.Name, property)
			end
		end
	end
end

function RingLighting.destroy(): ()
	if currentTween ~= nil then
		currentTween:Cancel()
		currentTween = nil
	end
	for property, value in placeDefaults do
		Instances.writeProperty(Lighting, property, value)
	end
	table.clear(placeDefaults)
	warnOnce = WarnOnce.forPrefix("Ring Select:")
end

return RingLighting
