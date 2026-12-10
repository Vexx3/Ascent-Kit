const Lighting = game:GetService("Lighting")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const SoundService = game:GetService("SoundService")
const StarterGui = game:GetService("StarterGui")
const Workspace = game:GetService("Workspace")

const PlaceConfig = require("@Plugin/PlaceConfig")
const RingCameras = require("@Plugin/RingCameras")
const Validate = require("@Plugin/Validate")
const Viewport = require("@Plugin/Viewport")

type Problem = Validate.Problem

const CAMERA_SIZE = Vector3.new(1, 1, 1)

const HubChecks = {}

const function settable(property: string, value: unknown): boolean
	const ok, current = pcall(function(): unknown
		return (Lighting :: any)[property]
	end)
	return ok and typeof(current) == typeof(value) and typeof(current) ~= "Instance"
end

const function useThisPlace(): ((() -> (boolean, string))?, string?)
	const placeId = game.PlaceId
	if placeId <= 0 then
		return nil, nil
	end
	return function()
		return PlaceConfig.setHubPlaceIdAsync(placeId)
	end, "Use this place's ID"
end

const function identity(problems: { Problem }): ()
	const hubPlaceId = PlaceConfig.hubPlaceId()
	const fix, label = useThisPlace()
	if hubPlaceId <= 0 then
		Validate.report(problems, {
			severity = "warning",
			title = "Config > Worlds has no hubPlaceId",
			detail = if fix ~= nil
				then "Tower places use it to send players back here."
				else "Tower places use it to send players back here. Publish this place, then set it.",
			fixLabel = label,
			fixAsync = fix,
		})
	elseif game.PlaceId > 0 and game.PlaceId ~= hubPlaceId then
		Validate.report(problems, {
			severity = "warning",
			title = "hubPlaceId is a different place",
			detail = `Config > Worlds says the hub is {hubPlaceId}, but this place is `
				.. `{game.PlaceId}. Players sent to the hub go there instead.`,
			fixLabel = label,
			fixAsync = fix,
		})
	end
end

const function addCamera(root: Instance, areaId: string, partName: string): BasePart
	local folder = root:FindFirstChild(areaId)
	if folder == nil then
		const made = Instance.new("Folder")
		made.Name = areaId
		made.Parent = root
		folder = made
	end
	const part = Instance.new("Part")
	part.Name = partName
	part.Size = CAMERA_SIZE
	part.Anchored = true
	part.CanCollide = false
	part.Transparency = 1
	RingCameras.moveToView(part)
	part.Parent = folder
	return part
end

const function cameras(problems: { Problem }): ()
	const folderName, partName = RingCameras.names()
	const root = RingCameras.root()
	if root == nil then
		Validate.report(problems, {
			severity = "error",
			title = `No Workspace > {folderName}`,
			detail = "Each Area's camera lives in a folder here named after the Area. Without it "
				.. "every ring shows the same view.",
			fixLabel = "Create it",
			fix = function()
				const made = Instance.new("Folder")
				made.Name = folderName
				made.Parent = Workspace
			end,
		})
		return
	end
	const cameraRoot: Instance = root

	const areaIds: { [string]: boolean } = {}
	for _, area in PlaceConfig.areas() do
		areaIds[area.id] = true
		const folder = root:FindFirstChild(area.id)
		const part = if folder ~= nil then folder:FindFirstChild(partName) else nil
		if part == nil or not part:IsA("BasePart") then
			Validate.report(problems, {
				severity = "warning",
				title = `{area.name} has no camera`,
				detail = `Point Studio's camera at the shot you want, then add it. It goes in `
					.. `{folderName} > {area.id}.`,
				fixLabel = "Add it from my view",
				fix = function()
					Viewport.show({ addCamera(cameraRoot, area.id, partName) })
				end,
			})
		elseif not part.Anchored then
			Validate.report(problems, {
				severity = "warning",
				title = `{area.name}'s camera isn't anchored`,
				detail = "It falls as soon as the hub starts.",
				fixLabel = "Anchor it",
				fix = function()
					part.Anchored = true
				end,
			})
		end
	end

	for _, folder in root:GetChildren() do
		if folder:FindFirstChild(partName) ~= nil and not areaIds[folder.Name] then
			Validate.report(problems, {
				severity = "warning",
				title = `{folderName} > {folder.Name} isn't an Area`,
				detail = "No Area in Config > Worlds has that ID, so the ring select never uses it. "
					.. "Rename it to the Area's ID.",
				show = { folder },
				showLabel = "Select it",
			})
		end

		const lighting = folder:FindFirstChild("Lighting")
		if lighting == nil then
			continue
		end
		for property, value in lighting:GetAttributes() do
			if not settable(property, value) then
				Validate.report(problems, {
					severity = "warning",
					title = `{folder.Name}'s lighting sets "{property}"`,
					detail = "Lighting has no property by that name and type, so it's ignored. Use "
						.. "the exact property name from Lighting.",
					show = { lighting },
					showLabel = "Select it",
				})
			end
		end
	end
end

const function sounds(problems: { Problem }): ()
	const folder = SoundService:FindFirstChild("RingSelect")
	if folder == nil then
		Validate.report(problems, {
			severity = "warning",
			title = "No SoundService > RingSelect",
			detail = "The ring select makes no sound without it. Copy it in from the kit's hub place.",
		})
		return
	end

	const music = folder:FindFirstChild("Music")
	if music ~= nil and music:IsA("Sound") and not (music.Looped and music.Playing) then
		Validate.report(problems, {
			severity = "warning",
			title = "The hub's music isn't playing",
			detail = "Tick Looped and Playing on SoundService > RingSelect > Music.",
			fixLabel = "Loop and play it",
			fix = function()
				music.Looped = true
				music.Playing = true
			end,
		})
	end
end

function HubChecks.all(): { Problem }
	const problems: { Problem } = {}
	if StarterGui:FindFirstChild("RingSelect") == nil then
		Validate.report(problems, {
			severity = "error",
			title = "No StarterGui > RingSelect",
			detail = "The ring select is the whole hub, so players can't pick a ring. Copy it in "
				.. "from the kit's hub place.",
		})
	end
	const design = ReplicatedStorage:FindFirstChild("Design")
	if design == nil or design:FindFirstChild("AscentStyle") == nil then
		Validate.report(problems, {
			severity = "warning",
			title = "No ReplicatedStorage > Design",
			detail = "It draws the ring select, which has no colours or fonts without it. Copy "
				.. "Design in from one of your tower places.",
		})
	end
	identity(problems)
	cameras(problems)
	sounds(problems)
	Validate.menuSounds(problems)
	return problems
end

return HubChecks
