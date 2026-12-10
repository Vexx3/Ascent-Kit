const CompletionsController = require("@Client/Towers/Completions/CompletionsController")
const CosmeticsVisibility = require("@Client/Cosmetics/CosmeticsVisibility")
const Formatting = require("@Shared/Formatting")
const Instances = require("@Shared/Instances")
const MenuTypes = require("@Client/Settings/Menu/MenuTypes")
const MessagesConfig = require("@Config/Messages")
const SavedRunSlots = require("@Shared/SavedRuns/SavedRunSlots")
const Schema = require("@Shared/Settings/Schema")
const SettingsController = require("@Client/Settings/Menu/SettingsController")

const AUTO_SAVE_OFF = "Off"

const function setupAutoSave(context: MenuTypes.BindContext): ()
	const row = Instances.findFrame(context.menus, "AutoSave", true)
	if row == nil then
		return
	end
	const messages = MessagesConfig.savedRuns
	const container = row:FindFirstChild("OptionsFrame")
	if
		SavedRunSlots.config() == nil
		or messages == nil
		or container == nil
		or not container:IsA("GuiObject")
	then
		row:Destroy()
		return
	end

	const off = messages.autoSaveOff or AUTO_SAVE_OFF
	const options: { string } = { off }
	for slot = 1, SavedRunSlots.count() do
		table.insert(options, Formatting.fill(messages.slotName, { Slot = tostring(slot) }))
	end

	local enabled = false
	local slot = 1
	const setter = context.bindDropdown(container, options, function(selected)
		const index = table.find(options, selected)
		if index == nil then
			return
		end
		enabled = index > 1
		SettingsController.set("autoSaveRuns", enabled)
		if enabled then
			slot = index - 1
			SettingsController.set("autoSaveSlot", slot)
		end
	end)
	if setter == nil then
		return
	end
	const function draw(): ()
		setter(if enabled then options[slot + 1] or off else off)
	end
	context.register("autoSaveRuns", function(value: unknown)
		if type(value) == "boolean" then
			enabled = value
			draw()
		end
	end)
	context.register("autoSaveSlot", function(value: unknown)
		if type(value) == "number" and options[value + 1] ~= nil then
			slot = value
			draw()
		end
	end)
end

const Pages: { MenuTypes.SettingDef } = {
	{
		type = "toggle",
		frame = "ExtendedCompletions",
		key = "extendedCompletions",
		onChanged = CompletionsController.setExtended,
	},
	{
		type = "choice",
		frame = "HideCosmetics",
		key = "hideCosmetics",
		options = Schema.hideCosmeticsModes,
		onSelected = CosmeticsVisibility.applyMode,
	},
	{ type = "custom", setup = setupAutoSave },
}

return Pages
