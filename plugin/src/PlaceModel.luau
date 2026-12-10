const ServerStorage = game:GetService("ServerStorage")
const TextChatService = game:GetService("TextChatService")
const Workspace = game:GetService("Workspace")

const ItemConfig = require("@Plugin/ItemConfig")

const PlaceModel = {}

type Container = {
	name: string,
	parentName: string,
	parent: Instance,
	instance: Instance?,
	makes: string?,
	severity: ("error" | "warning")?,
	consequence: string,
}

PlaceModel.SPAWN_MARKER = "SpawnLocation"
PlaceModel.WINROOM_MARKER = "WinroomSpawn"
PlaceModel.LOBBY_MARKER = "LobbyTP"

const DEFAULT_CHANNELS: { [string]: boolean } = {
	RBXGeneral = true,
	RBXSystem = true,
	RBXTeam = true,
	RBXWhisper = true,
}

PlaceModel.CONFIG_MODULES = {
	"Admin",
	"Chat",
	"Credits",
	"CustomSettings",
	"Economy",
	"Elo",
	"GamePasses",
	"Messages",
	"Modifiers",
	"Project",
	"RingSelect",
	"Settings",
	"Towers",
	"Visuals",
	"Worlds",
}

const PRACTICE_TOOLS = { "Noclip", "Heal", "Godmode" }

function PlaceModel.missingPracticeTools(): { string }
	const folder = ServerStorage:FindFirstChild("PracticeTools")
	const missing: { string } = {}
	for _, name in PRACTICE_TOOLS do
		const tool = if folder ~= nil then folder:FindFirstChild(name) else nil
		if tool == nil or not tool:IsA("Tool") then
			table.insert(missing, name)
		end
	end
	return missing
end

function PlaceModel.containers(): { Container }
	const cosmeticsOn = ItemConfig.categoryEnabled("Trails") or ItemConfig.categoryEnabled("Auras")

	return {
		{
			name = "Towers",
			parentName = "Workspace",
			parent = Workspace,
			instance = Workspace:FindFirstChild("Towers"),
			makes = "Folder",
			severity = "error",
			consequence = "The game won't start without it.",
		},
		{
			name = "Markers",
			parentName = "Workspace",
			parent = Workspace,
			instance = Workspace:FindFirstChild("Markers"),
			makes = "Folder",
			severity = "error",
			consequence = "The game won't start without it.",
		},
		{
			name = "Portals",
			parentName = "Workspace",
			parent = Workspace,
			instance = Workspace:FindFirstChild("Portals"),
			makes = "Folder",
			severity = "warning",
			consequence = "Without it no portal works, so players can't get into any tower.",
		},
		{
			name = "TowerCheckpoints",
			parentName = "ServerStorage",
			parent = ServerStorage,
			instance = ServerStorage:FindFirstChild("TowerCheckpoints"),
			makes = "Folder",
			severity = "error",
			consequence = "The game won't start without it.",
		},
		{
			name = "TowerClientObjects",
			parentName = "ServerStorage",
			parent = ServerStorage,
			instance = ServerStorage:FindFirstChild("TowerClientObjects"),
			makes = "Folder",
			severity = "error",
			consequence = "The game won't start without it, even if your towers keep their client "
				.. "objects in Workspace.",
		},
		{
			name = "WinpadParticles",
			parentName = "ServerStorage",
			parent = ServerStorage,
			instance = ServerStorage:FindFirstChild("WinpadParticles"),
			makes = "ParticleEmitter",
			severity = "error",
			consequence = "The game won't start without it.",
		},
		{
			name = "Rig",
			parentName = "Workspace",
			parent = Workspace,
			instance = Workspace:FindFirstChild("Rig"),
			severity = if cosmeticsOn then "warning" else nil,
			consequence = "The shop's Preview button shows trails and auras on it. Any R6 or R15 "
				.. "character model works.",
		},
		{
			name = "EverpresentCOs",
			parentName = "ServerStorage",
			parent = ServerStorage,
			instance = ServerStorage:FindFirstChild("EverpresentCOs"),
			makes = "Folder",
			consequence = "Client objects that load in every tower go here. The game makes an empty "
				.. "one if it's missing.",
		},
	}
end

function PlaceModel.container(name: string): Container?
	for _, container in PlaceModel.containers() do
		if container.name == name then
			return container
		end
	end
	return nil
end

function PlaceModel.markerFolder(): Folder?
	const folder = Workspace:FindFirstChild("Markers")
	return if folder ~= nil and folder:IsA("Folder") then folder else nil
end

function PlaceModel.marker(name: string): BasePart?
	const folder = PlaceModel.markerFolder()
	if folder == nil then
		return nil
	end
	const found = folder:FindFirstChild(name, true)
	return if found ~= nil and found:IsA("BasePart") then found else nil
end

function PlaceModel.makeMarker(name: string, position: Vector3): BasePart?
	const folder = PlaceModel.markerFolder()
	if folder == nil then
		return nil
	end
	const marker = Instance.new("Part")
	marker.Name = name
	marker.Size = Vector3.new(6, 1, 6)
	marker.Position = position
	marker.Anchored = true
	marker.CanCollide = false
	marker.Transparency = 1
	marker.Parent = folder
	return marker
end

const function makeWinpadParticles(parent: Instance): ParticleEmitter
	const emitter = Instance.new("ParticleEmitter")
	emitter.Name = "WinpadParticles"
	emitter.Size = NumberSequence.new(0.2)
	emitter.Speed = NumberRange.new(16, 16)
	emitter.SpreadAngle = Vector2.new(360, 360)
	emitter.Lifetime = NumberRange.new(0.5, 1)
	emitter.LightInfluence = 1
	emitter.Rate = 500
	emitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.new(1, 0, 0.015686275)),
		ColorSequenceKeypoint.new(0.09983361, Color3.new(1, 0, 0.8352941)),
		ColorSequenceKeypoint.new(0.22462562, Color3.new(0.5019608, 0, 1)),
		ColorSequenceKeypoint.new(0.33943427, Color3.new(0.06666667, 0, 1)),
		ColorSequenceKeypoint.new(0.47920132, Color3.new(0, 0.81960785, 1)),
		ColorSequenceKeypoint.new(0.59567386, Color3.new(0, 1, 0.41568628)),
		ColorSequenceKeypoint.new(0.7321131, Color3.new(0.8352941, 1, 0)),
		ColorSequenceKeypoint.new(0.87520796, Color3.new(1, 0.7019608, 0)),
		ColorSequenceKeypoint.new(1.0, Color3.new(1, 0, 0)),
	})
	emitter.Parent = parent
	return emitter
end

function PlaceModel.create(container: Container): Instance?
	if container.makes == nil then
		return nil
	end
	if container.makes == "ParticleEmitter" then
		return makeWinpadParticles(container.parent)
	end
	const made = Instance.new("Folder")
	made.Name = container.name
	made.Parent = container.parent
	return made
end

function PlaceModel.isDefaultChannel(name: string): boolean
	return DEFAULT_CHANNELS[name] == true
end

function PlaceModel.chatChannelWillExist(name: string): boolean
	if DEFAULT_CHANNELS[name] == true then
		return TextChatService.CreateDefaultTextChannels
	end
	const authored = TextChatService:FindFirstChild(name, true)
	return authored ~= nil and authored:IsA("TextChannel")
end

function PlaceModel.usingTextChatService(): boolean
	return TextChatService.ChatVersion == Enum.ChatVersion.TextChatService
end

return PlaceModel
