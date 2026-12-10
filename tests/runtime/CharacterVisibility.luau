const Support = require("./Support")
const CFrame = Support.engine.CFrame
const Enum = Support.engine.Enum

type Signal = typeof(Support.signal())

type Node = {
	Parent: Node?,
	Transparency: number,
	LocalTransparencyModifier: number,
	PrimaryPart: Node?,
	DescendantAdded: Signal,
	DescendantRemoving: Signal,
	IsA: (self: Node, expected: string) -> boolean,
	GetPropertyChangedSignal: (self: Node, property: string) -> Signal,
	GetAttributeChangedSignal: (self: Node, property: string) -> Signal,
	GetAttribute: (self: Node, name: string) -> unknown,
	FindFirstAncestorOfClass: (self: Node, expected: string) -> Node?,
	IsDescendantOf: (self: Node, ancestor: Node) -> boolean,
	GetChildren: (self: Node) -> { Node },
	GetDescendants: (self: Node) -> { Node },
}

type FakePlayer = { Character: Node?, CharacterAdded: Signal, CharacterRemoving: Signal }

type FakeCamera = {
	CameraType: Enum.CameraType,
	CameraSubject: Node?,
	CFrame: CFrame,
	Focus: CFrame,
}

type Binding = { priority: number, callback: () -> () }

const function node(class: string, parent: Node?, transparency: number?): Node
	const signals: { [string]: Signal? } = {}
	const children: { Node } = {}
	const function changed(_self: Node, property: string): Signal
		const signal = signals[property] or Support.signal()
		signals[property] = signal
		return signal
	end
	const instance: Node = {
		Parent = parent,
		Transparency = transparency or 0,
		LocalTransparencyModifier = 0,
		DescendantAdded = Support.signal(),
		DescendantRemoving = Support.signal(),
		IsA = function(_self: Node, expected: string): boolean
			return class == expected or (class == "Part" and expected == "BasePart")
		end,
		GetPropertyChangedSignal = changed,
		GetAttributeChangedSignal = changed,
		GetAttribute = function(): unknown
			return nil
		end,
		FindFirstAncestorOfClass = function(self: Node, expected: string): Node?
			local ancestor = self.Parent
			while ancestor ~= nil do
				if ancestor:IsA(expected) then
					return ancestor
				end
				ancestor = ancestor.Parent
			end
			return nil
		end,
		IsDescendantOf = function(self: Node, ancestor: Node): boolean
			local current = self.Parent
			while current ~= nil do
				if current == ancestor then
					return true
				end
				current = current.Parent
			end
			return false
		end,
		GetChildren = function(): { Node }
			return children
		end,
		GetDescendants = function(): { Node }
			const result: { Node } = {}
			for _, child in children do
				table.insert(result, child)
				for _, descendant in child:GetDescendants() do
					table.insert(result, descendant)
				end
			end
			return result
		end,
	}
	if parent ~= nil then
		table.insert(parent:GetChildren(), instance)
	end
	return instance
end

const function avatar(): (Node, Node, Node, Node, Node, Node)
	const character = node("Model")
	const humanoid = node("Humanoid", character)
	const body = node("Part", character)
	character.PrimaryPart = body
	const face = node("Decal", body, 0.2)
	const accessory = node("Accessory", character)
	const handle = node("Part", accessory, 0.3)
	const tool = node("Tool", character)
	const toolHandle = node("Part", tool)
	return character, humanoid, body, face, handle, toolHandle
end

const character, humanoid, body, face, handle, toolHandle = avatar()
const otherCharacter, _, otherBody = avatar()
const player: FakePlayer = {
	Character = character,
	CharacterAdded = Support.signal(),
	CharacterRemoving = Support.signal(),
}
const other: FakePlayer = {
	Character = otherCharacter,
	CharacterAdded = Support.signal(),
	CharacterRemoving = Support.signal(),
}
const camera: FakeCamera = {
	CameraType = Enum.CameraType.Custom,
	CameraSubject = humanoid,
	CFrame = CFrame.new(0, 0, 8),
	Focus = CFrame.new(),
}
const workspace: { CurrentCamera: FakeCamera? } = { CurrentCamera = camera }
const render = Support.signal()
const bound: { [string]: Binding? } = {}
const runService = {
	BindToRenderStep = function(_self: unknown, name: string, priority: number, callback: () -> ())
		bound[name] = { priority = priority, callback = callback }
	end,
	UnbindFromRenderStep = function(_self: unknown, name: string)
		bound[name] = nil
	end,
}
const controller: {
	cachedParts: { [Node]: boolean },
	lastTransparency: number?,
	transparencyDirty: boolean,
} =
	{ cachedParts = {}, lastTransparency = nil, transparencyDirty = true }
const cameras = { activeTransparencyController = controller }
const playerModule = {
	GetCameras = function()
		return cameras
	end,
}
const repair = Support.load("src/Client/Settings/CameraTransparency.luau", {
	["@Client/PlayerModule"] = {
		waitAsync = function()
			return playerModule
		end,
	},
}, { RunService = runService })
const function cacheCharacter(model: Node?)
	controller.cachedParts = {}
	if model ~= nil then
		for _, part in model:GetDescendants() do
			if
				(part:IsA("BasePart") or part:IsA("Decal"))
				and not part:FindFirstAncestorOfClass("Tool")
			then
				controller.cachedParts[part] = true
			end
		end
	end
	controller.transparencyDirty = true
end
cacheCharacter(character)
const module = Support.load("src/Client/Cosmetics/CosmeticsVisibility.luau", {
	["@Shared/ConfigTypes"] = {},
	["@Packages/trove"] = { new = Support.trove },
}, {
	Players = {
		LocalPlayer = player,
		PlayerAdded = Support.signal(),
		PlayerRemoving = Support.signal(),
		GetPlayers = function()
			return { player, other }
		end,
	},
	Workspace = workspace,
	RunService = runService,
})
local resetDuringCamera = false
const function frame(distance: number, givenFade: number?)
	camera.CFrame = CFrame.new(0, 0, distance)
	const ordered: { Binding } = {}
	for _, binding in bound do
		table.insert(ordered, binding)
	end
	table.sort(ordered, function(a: Binding, b: Binding): boolean
		return a.priority < b.priority
	end)
	for _, binding in ordered do
		if binding.priority < Enum.RenderPriority.Camera.Value then
			binding.callback()
		end
	end
	if resetDuringCamera then
		body.LocalTransparencyModifier = 0
	end
	const fade = givenFade or (if distance < 0.75 then 1 elseif distance <= 1.25 then 0.67 else 0)
	if controller.transparencyDirty or controller.lastTransparency ~= fade then
		for part in controller.cachedParts do
			part.LocalTransparencyModifier = fade
		end
		controller.lastTransparency = fade
		controller.transparencyDirty = false
	end
	for _, binding in ordered do
		if binding.priority > Enum.RenderPriority.Camera.Value then
			binding.callback()
		end
	end
	render:Fire()
end
const function visibleTransparency(part: Node): number
	return 1 - (1 - part.Transparency) * (1 - part.LocalTransparencyModifier)
end

module.start()
module.start()
repair.startAsync()
repair.startAsync()
local bindingCount = 0
for _ in bound do
	bindingCount += 1
end
assert(bindingCount == 2, "starting twice must not duplicate render bindings")
frame(0.5, 1)
resetDuringCamera = true
frame(0.5, 1)
assert(
	visibleTransparency(body) == 1,
	"an occlusion reset inside the camera update must be repaired in the same frame"
)
resetDuringCamera = false
frame(8)
assert(
	body.Transparency == 0 and handle.Transparency == 0.3,
	"third person must preserve authored transparency"
)
for _, distance in { 1.00001, 0.99999, 1.00002, 0.99998 } do
	body.LocalTransparencyModifier = 0.67
	frame(distance)
	assert(
		body.Transparency == 0,
		"partial zoom must not switch the body to fully hidden around one stud"
	)
	assert(
		math.abs(visibleTransparency(body) - 0.67) < 0.0001,
		"partial zoom must preserve the camera's fade"
	)
end
for _, fade in { 0, 0.5, 0.53, 0.67, 0.8, 1, 0.67, 0.53, 0.5, 0 } do
	frame(1.1, fade)
	body.LocalTransparencyModifier = 0.23
	frame(1.1, fade)
	assert(
		body.Transparency == 0 and math.abs(visibleTransparency(body) - fade) < 0.0001,
		"cache repair must preserve every partial camera fade in both zoom directions"
	)
end
frame(1.1, 0.67)
body.LocalTransparencyModifier = 0.6700000166893005
assert(bound.AscentCameraTransparency, "the camera repair is bound").callback()
assert(
	body.LocalTransparencyModifier == 0.6700000166893005,
	"float storage rounding must not rewrite camera properties every frame"
)
frame(0.5)
for _ = 1, 180 do
	body.LocalTransparencyModifier = 0
	handle.LocalTransparencyModifier = 0
	frame(0.5)
	assert(
		visibleTransparency(body) == 1,
		"a delayed camera transparency reset must not reveal the first-person body"
	)
	assert(
		visibleTransparency(face) == 1 and visibleTransparency(handle) == 1,
		"faces and accessories must stay hidden"
	)
end
assert(
	otherBody.Transparency == 0 and toolHandle.Transparency == 0,
	"first person must not hide other players or equipped tools"
)
module.setTransparentAccessories(true)
module.setTransparentAccessories(false)
frame(0.5)
assert(
	visibleTransparency(handle) == 1,
	"disabling accessory fading in first person must not reveal the accessory"
)
frame(1.1)
module.setTransparentAccessories(true)
frame(1.1)
assert(
	handle.Transparency == 1 and body.Transparency == 0,
	"close third person must hide only accessories when enabled"
)
module.setTransparentAccessories(false)
assert(
	handle.Transparency == 0.3,
	"disabling close accessory fading must restore authored transparency"
)
frame(0.5)
body.Transparency = 0.4
body:GetPropertyChangedSignal("Transparency"):Fire()
assert(
	visibleTransparency(body) == 1,
	"a new transparency value must remain hidden while in first person"
)
frame(8)
assert(
	body.Transparency == 0.4 and face.Transparency == 0.2,
	"leaving first person must restore the latest transparency"
)
module.setPlayerHidden(player, true)
frame(0.5)
frame(8)
assert(body.Transparency == 1, "leaving first person must preserve Hide Players")
module.setPlayerHidden(player, false)
assert(body.Transparency == 0.4, "clearing both hide reasons must restore the character")
frame(0.5)
camera.CameraSubject = otherCharacter:GetChildren()[1]
cacheCharacter(otherCharacter)
frame(0.5)
assert(
	body.Transparency == 0.4 and otherBody.Transparency == 0,
	"preview and spectate subjects must release the local character"
)
camera.CameraSubject = humanoid
cacheCharacter(character)
camera.CameraType = Enum.CameraType.Scriptable
frame(0.5)
assert(body.Transparency == 0.4, "scriptable cameras must not trigger first-person hiding")
camera.CameraType = Enum.CameraType.Custom
frame(0.5)
const lateHandle = node("Part", node("Accessory", character), 0.6)
character.DescendantAdded:Fire(lateHandle)
controller.cachedParts[lateHandle] = true
controller.transparencyDirty = true
frame(0.5)
assert(visibleTransparency(lateHandle) == 1, "accessories arriving in first person must be hidden")
character.DescendantRemoving:Fire(lateHandle)
assert(lateHandle.Transparency == 0.6, "removed accessories must release their override")
player.CharacterRemoving:Fire(character)
player.Character = nil
cacheCharacter(nil)
frame(0.5)
assert(body.Transparency == 0.4, "respawn must restore and release the old character")
const replacement, replacementHumanoid, replacementBody = avatar()
player.Character = replacement
player.CharacterAdded:Fire(replacement)
camera.CameraSubject = replacementHumanoid
cacheCharacter(replacement)
frame(0.5)
assert(visibleTransparency(replacementBody) == 1, "first person must work after respawn")
workspace.CurrentCamera = nil
for _, binding in bound do
	binding.callback()
end
assert(replacementBody.Transparency == 0, "removing the camera must release the override")
workspace.CurrentCamera = camera
frame(0.5)
module.destroy()
repair.destroy()
assert(
	replacementBody.Transparency == 0 and next(bound) == nil,
	"destroy must restore visibility and unbind rendering"
)
print(
	"PASS first-person visibility, delayed transparency resets, accessory toggles, camera handoffs, and respawn"
)

return nil
