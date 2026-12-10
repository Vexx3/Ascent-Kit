const LogService = game:GetService("LogService")
const UserService = game:GetService("UserService")

const ConfigTypes = require("@Shared/ConfigTypes")
const CreditsConfig = require("@Config/Credits")
const Formatting = require("@Shared/Formatting")
const Instances = require("@Shared/Instances")
const MessagesConfig = require("@Config/Messages")

type CreditsGroup = ConfigTypes.CreditsGroup

const ASCENT_CREATOR = 949649253

const CreditsController = {}

const function groupsToShow(): { CreditsGroup }
	const groups = table.clone(CreditsConfig.groups)
	if CreditsConfig.showAscent == true then
		const ascent: CreditsGroup = {
			title = MessagesConfig.settingsMenu.madeWithAscent or "Made with Ascent",
			people = { ASCENT_CREATOR },
		}
		table.insert(groups, ascent)
	end
	return groups
end

const function nameOf(info: { DisplayName: string, Username: string }): string
	if info.DisplayName == "" or info.DisplayName == info.Username then
		return `@{info.Username}`
	end
	return `{info.DisplayName} (@{info.Username})`
end

const function fillNamesAsync(labels: { [number]: { TextLabel } }): ()
	const ids: { number } = {}
	for id in labels do
		table.insert(ids, id)
	end
	if #ids == 0 then
		return
	end
	const success, result = pcall(function()
		return UserService:GetUserInfosByUserIdsAsync(ids)
	end)
	if not success then
		LogService:Warn(
			"Could not load the names in Credits: {reason}",
			{ reason = tostring(result) }
		)
		return
	end
	for _, info in result do
		for _, label in labels[info.Id] or {} do
			label.Text = nameOf(info)
		end
	end
end

function CreditsController.setup(page: GuiObject, buttons: Instance): ()
	const button = Instances.findButton(buttons, "CreditsButton", true)
	const groupTemplate = Instances.findFrame(page, "GroupTemplate", true)
	if groupTemplate == nil then
		warn(`{page:GetFullName()} has no GroupTemplate, so Credits stays empty.`)
		return
	end
	groupTemplate.Visible = false
	const groups = groupsToShow()
	if #groups == 0 then
		if button ~= nil then
			button.Visible = false
		end
		return
	end

	const byId: { [number]: { TextLabel } } = {}
	for index, group in groups do
		const copy = groupTemplate:Clone()
		copy.Name = `Group{index}`
		copy.LayoutOrder = index
		Instances.expectLabel(copy, "Title", true).Text = group.title
		const personTemplate = Instances.expectFrame(copy, "PersonTemplate", true)
		personTemplate.Visible = false

		for order, person in group.people do
			const row = personTemplate:Clone()
			row.Name = `Person{order}`
			row.LayoutOrder = order
			const name = Instances.expectLabel(row, "PersonName", true)
			const avatar = Instances.findImage(row, "Avatar", true)
			if type(person) == "number" then
				name.Text = tostring(person)
				const labels = byId[person] or {}
				table.insert(labels, name)
				byId[person] = labels
				if avatar ~= nil then
					avatar.Image = Formatting.headshot(person, 150)
					avatar.Visible = true
				end
			else
				name.Text = person
				if avatar ~= nil then
					avatar.Visible = false
				end
			end
			row.Visible = true
			row.Parent = personTemplate.Parent
		end

		copy.Visible = true
		copy.Parent = groupTemplate.Parent
	end
	task.spawn(fillNamesAsync, byId)
end

return CreditsController
