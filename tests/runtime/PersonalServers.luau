const Support = require("./Support")

const ANCESTRY: { [string]: { string } } = {
	Frame = { "Frame", "GuiObject" },
	ScrollingFrame = { "ScrollingFrame", "GuiObject" },
	TextButton = { "TextButton", "GuiButton", "GuiObject" },
	TextBox = { "TextBox", "GuiObject" },
	Folder = { "Folder" },
}

const function new(className: string): Support.Loaded
	const children = {}
	const instance = {
		Name = className,
		ClassName = className,
		Visible = true,
		Text = "",
		Activated = Support.signal(),
		MouseEnter = Support.signal(),
	}
	function instance:IsA(name: string): boolean
		return table.find(ANCESTRY[className], name) ~= nil
	end
	function instance:FindFirstChild(name: string, recursive: boolean?): Support.Loaded
		if children[name] ~= nil or recursive ~= true then
			return children[name]
		end
		for _, child in children do
			const found = child:FindFirstChild(name, true)
			if found ~= nil then
				return found
			end
		end
		return nil
	end
	function instance:GetFullName(): string
		return self.Name
	end
	function instance:adopt(child: Support.Loaded): ()
		children[child.Name] = child
	end
	return instance
end

const OWNER_STATE = {
	inPersonalServer = true,
	isOwner = true,
	sharingEnabled = true,
	code = "ABC123",
}
const GUEST_STATE = {
	inPersonalServer = true,
	isOwner = false,
	sharingEnabled = true,
	code = nil,
}

const function child(parent: Support.Loaded, className: string, name: string): Support.Loaded
	const instance = new(className)
	instance.Name = name
	parent:adopt(instance)
	return instance
end

const function page(sectionClass: string, withRegen: boolean)
	const root = new("Frame")
	root.Name = "TeleportMenu"
	const panel = child(root, "ScrollingFrame", "ServersMenu")
	const section = child(panel, sectionClass, "YourServer")
	section.Visible = false
	const toggleRow = child(section, "Frame", "ToggleServerCode")
	child(toggleRow, "TextButton", "ToggleButton")
	const codeFrame = child(section, "Frame", "ServerCodeFrame")
	child(codeFrame, "TextBox", "CodeBox")
	if withRegen then
		child(codeFrame, "TextButton", "RegenButton")
	end
	return root, section, codeFrame
end

const function load(warnings: { string }, state: Support.Loaded)
	return Support.load("src/Client/Teleport/PersonalServerSettings.luau", {
		["@SharedNetwork/BlinkClient"] = {
			PersonalServerSettingsStateUpdate = {
				On = function()
					return function() end
				end,
			},
			GetPersonalServerSettingsState = {
				Invoke = function()
					return state
				end,
			},
		},
		["@Client/UI/Components/MenuUI"] = {
			playClick = function() end,
			playHover = function() end,
		},
		["@Config/Messages"] = Support.messages,
		["@Client/UI/Components/Notification"] = {
			show = function() end,
			showError = function() end,
		},
		["@Client/UI/Components/Toggle"] = function()
			return function() end, function() end
		end,
		["@Packages/trove"] = { new = Support.trove },
	}, {}, {
		task = {
			spawn = function(callback, ...)
				callback(...)
			end,
		},
		warn = function(message)
			table.insert(warnings, message)
		end,
	})
end

do
	const warnings = {}
	const root, section, codeFrame = page("Frame", true)
	load(warnings, OWNER_STATE).setup(root)
	assert(#warnings == 0, `the shipped section is not misshapen: {warnings[1]}`)
	assert(section.Visible, "the owner of a personal server sees their section, found by name")
	assert(codeFrame.Visible, "and the code while sharing is on")
end

do
	const warnings = {}
	const root, section = page("Frame", true)
	load(warnings, GUEST_STATE).setup(root)
	assert(not section.Visible, "a guest in the same server is shown none of it")
end

do
	const warnings = {}
	const root, section = page("Folder", true)
	load(warnings, OWNER_STATE).setup(root)
	assert(#warnings == 1, "a section that is not a GuiObject is named in the Output")
	assert(not section.Visible, "and cannot be shown")
end

do
	const warnings = {}
	const root, section = page("Frame", false)
	load(warnings, OWNER_STATE).setup(root)
	assert(not section.Visible, "a section missing a part cannot be shown")
	assert(#warnings == 1, "and the Output says so rather than hiding it from every owner")
end

do
	const warnings = {}
	load(warnings, OWNER_STATE).setup(new("Frame"))
	assert(#warnings == 0, "a place without the section at all is told nothing")
end

print("PASS personal servers: the owner's controls on the Servers tab, found by name")

return nil
