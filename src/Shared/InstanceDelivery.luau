--[=[
	Describes instances a remote is about to hand over, so the receiver can
	wait for them: Roblox does not promise they have replicated by the time the
	remote arrives. It fixes a race, and is no security measure.
]=]

const Tags = require("@Shared/Tags")

export type Descriptor = {
	name: string,
	descendants: number,
}

const INBOX_NAME = "AscentDeliveries"
const PAUSED_ATTRIBUTE = "AscentDeliveryPaused"

const InstanceDelivery = {}

--[=[
	Where the server puts something meant for one player: a ScreenGui in their
	PlayerGui, the one place that replicates to its owner alone. A ScreenGui so
	ResetOnSpawn can be off. Nil when the player is leaving.
]=]
function InstanceDelivery.inbox(player: Player): Instance?
	const playerGui = player:FindFirstChildOfClass("PlayerGui")
	if playerGui == nil then
		return nil
	end
	const existing = playerGui:FindFirstChild(INBOX_NAME)
	if existing ~= nil then
		return existing
	end
	const inbox = Instance.new("ScreenGui")
	inbox.Name = INBOX_NAME
	inbox.ResetOnSpawn = false
	inbox.Enabled = false
	inbox.Parent = playerGui
	return inbox
end

function InstanceDelivery.waitForInboxAsync(player: Player, timeout: number): Instance?
	const deadline = os.clock() + timeout
	const playerGui = player:WaitForChild("PlayerGui", timeout)
	if playerGui == nil then
		return nil
	end
	return playerGui:WaitForChild(INBOX_NAME, math.max(deadline - os.clock(), 0))
end

function InstanceDelivery.send(player: Player, root: Instance): Descriptor?
	const inbox = InstanceDelivery.inbox(player)
	if inbox == nil then
		root:Destroy()
		return nil
	end
	const descriptor = InstanceDelivery.prepare(root)
	root.Parent = inbox
	return descriptor
end

type EnabledSwitch = { Enabled: boolean }

const function hasEnabledSwitch(instance: Instance): boolean
	return instance:IsA("BaseScript") or instance:IsA("LayerCollector") or instance:IsA("Highlight")
end

const function quiet(descendant: Instance): ()
	local wasOn = false
	if hasEnabledSwitch(descendant) then
		const switch = (descendant :: unknown) :: EnabledSwitch
		wasOn = switch.Enabled
		switch.Enabled = false
	elseif descendant:IsA("GuiBase3d") then
		wasOn = descendant.Visible
		descendant.Visible = false
	elseif descendant:IsA("Sound") then
		wasOn = descendant.Playing
		descendant.Playing = false
	end
	if wasOn then
		descendant:SetAttribute(PAUSED_ATTRIBUTE, true)
	end
end

function InstanceDelivery.resume(copy: Instance): ()
	for _, descendant in copy:QueryDescendants(`[${PAUSED_ATTRIBUTE} = true]`) do
		descendant:SetAttribute(PAUSED_ATTRIBUTE, nil)
		if hasEnabledSwitch(descendant) then
			((descendant :: unknown) :: EnabledSwitch).Enabled = true
		elseif descendant:IsA("GuiBase3d") then
			descendant.Visible = true
		elseif descendant:IsA("Sound") then
			descendant.Playing = true
		end
	end
end

function InstanceDelivery.prepare(root: Instance): Descriptor
	-- Cameras do not replicate, and editor-only objects do not belong in the delivery.
	for _, descendant in root:QueryDescendants(`.{Tags.onlyInStudio}, Camera`) do
		descendant:Destroy()
	end
	for _, descendant in
		root:QueryDescendants("BaseScript, LayerCollector, Highlight, GuiBase3d, Sound")
	do
		quiet(descendant)
	end
	return { name = root.Name, descendants = #root:GetDescendants() }
end

--[=[
	The delivered root if everything described has arrived, or nil. `>=` rather
	than `==` because a caller may add to the tree after describing it, and a
	count that overshoots would never match again.
]=]
function InstanceDelivery.find(parent: Instance, descriptor: Descriptor): Instance?
	const root = parent:FindFirstChild(descriptor.name)
	if root ~= nil and #root:GetDescendants() >= descriptor.descendants then
		return root
	end
	return nil
end

function InstanceDelivery.waitAsync(
	parent: Instance,
	descriptor: Descriptor,
	timeout: number,
	isCurrent: () -> boolean
): Instance?
	const deadline = os.clock() + timeout

	local root = parent:FindFirstChild(descriptor.name)
	if root == nil then
		root = parent:WaitForChild(descriptor.name, math.max(deadline - os.clock(), 0))
	end
	if root == nil or not isCurrent() then
		return nil
	end

	local arrived = #root:GetDescendants()
	if arrived >= descriptor.descendants then
		return root
	end
	const connection = root.DescendantAdded:Connect(function()
		arrived += 1
	end)

	local found: Instance? = nil
	repeat
		if not isCurrent() then
			break
		end
		if arrived >= descriptor.descendants then
			found = root
			break
		end
		task.wait(0.1)
	until os.clock() >= deadline

	connection:Disconnect()
	return found
end

return InstanceDelivery
