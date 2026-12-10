const Players = game:GetService("Players")

const PlayerAttributes = require("@Shared/PlayerAttributes")
const PracticeTools = require("@Server/Towers/PracticeTools")
const SessionStore = require("@Server/Accounts/SessionStore")

const TOOL_NAME = "Godmode"
const FIELD_NAME = "PracticeGodmodeField"

const TEMPLATE_NAME_ATTRIBUTE = "PracticeToolName"

const enabled: { [Player]: boolean? } = {}
local started = false

const Godmode = {}

const function inPractice(player: Player): boolean
	const session = SessionStore.get(player)
	return session ~= nil and session.mode == "Practice" and session.currentTower ~= ""
end

const function getOwner(tool: Instance): Player?
	const parent = tool.Parent
	if parent == nil then
		return nil
	end
	if parent:IsA("Model") then
		return Players:GetPlayerFromCharacter(parent)
	end
	const owner = parent.Parent
	return if owner ~= nil and owner:IsA("Player") then owner else nil
end

const function isGodmodeTool(tool: Instance): boolean
	return tool:IsA("Tool")
		and (tool.Name == TOOL_NAME or tool:GetAttribute(TEMPLATE_NAME_ATTRIBUTE) == TOOL_NAME)
end

const function godmodeToolName(on: boolean): string
	return `Godmode [{if on then "ON" else "OFF"}]`
end

const function updateToolNames(player: Player, on: boolean): ()
	for _, tool in PracticeTools.tagged() do
		if isGodmodeTool(tool) and getOwner(tool) == player then
			tool.Name = godmodeToolName(on)
		end
	end
end

const function applyField(player: Player, on: boolean): ()
	const character = player.Character
	if character == nil then
		return
	end

	const existing = character:FindFirstChild(FIELD_NAME)
	if not on then
		if existing ~= nil then
			existing:Destroy()
		end
		return
	end

	if existing ~= nil then
		return
	end
	const field = Instance.new("ForceField")
	field.Name = FIELD_NAME
	field.Visible = false
	field.Parent = character
end

const function isOn(player: Player): boolean
	return enabled[player] == true and inPractice(player)
end

const function setEnabled(player: Player, on: boolean): ()
	if on and not inPractice(player) then
		return
	end
	enabled[player] = if on then true else nil
	applyField(player, on)
	updateToolNames(player, on)
end

function Godmode.clear(player: Player): ()
	setEnabled(player, false)
end

const function onActivated(player: Player): ()
	setEnabled(player, not isOn(player))
end

const function bindTool(tool: Instance): ()
	if not tool:IsA("Tool") or not isGodmodeTool(tool) then
		return
	end
	tool:SetAttribute(TEMPLATE_NAME_ATTRIBUTE, TOOL_NAME)
	const owner = getOwner(tool)
	tool.Name = godmodeToolName(owner ~= nil and isOn(owner))
	tool.Activated:Connect(function()
		const character = tool.Parent
		const player = if character ~= nil and character:IsA("Model")
			then Players:GetPlayerFromCharacter(character)
			else nil
		if player ~= nil then
			onActivated(player)
		end
	end)
	tool.Destroying:Connect(function()
		const player = owner or getOwner(tool)
		if player ~= nil then
			setEnabled(player, false)
		end
	end)
end

function Godmode.start(): ()
	if started then
		return
	end
	started = true

	for _, tool in PracticeTools.tagged() do
		bindTool(tool)
	end
	PracticeTools.toolAdded(bindTool)

	Players.PlayerRemoving:Connect(function(player)
		enabled[player] = nil
	end)
	const function bindPlayer(player: Player): ()
		player.CharacterAdded:Connect(function()
			applyField(player, isOn(player))
		end)
		PlayerAttributes.changed(player, "RunMode"):Connect(function()
			if not inPractice(player) then
				Godmode.clear(player)
			end
		end)
	end
	Players.PlayerAdded:Connect(bindPlayer)
	for _, player in Players:GetPlayers() do
		bindPlayer(player)
	end
end

return Godmode
