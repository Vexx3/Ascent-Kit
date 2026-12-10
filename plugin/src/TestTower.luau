const RunService = game:GetService("RunService")
const Selection = game:GetService("Selection")
const StudioTestService = game:GetService("StudioTestService")

const TowerModel = require("@Plugin/TowerModel")

const TOWER_KEY = "ascentTower"
const FROM_KEY = "ascentFrom"

const TestTower = {}

function TestTower.start(): string?
	if not RunService:IsEdit() then
		return "Stop the playtest that is running first."
	end
	const selected = Selection:Get()[1]
	const tower = if selected ~= nil then TowerModel.owning(selected) else nil
	if selected == nil or tower == nil then
		return "Select a tower first. Select a part in it instead to start from there."
	end

	const args: { [string]: unknown } = { [TOWER_KEY] = tower.Name }
	if selected ~= tower and selected:IsA("BasePart") and TowerModel.portalOf(selected) == nil then
		const info = TowerModel.read(tower)
		if selected ~= info.spawn then
			const top = selected.Position + Vector3.new(0, selected.Size.Y / 2, 0)
			args[FROM_KEY] = { top.X, top.Y, top.Z }
		end
	end

	task.spawn(function()
		const ok, err = pcall(function()
			StudioTestService:ExecutePlayModeAsync(args)
		end)
		if not ok then
			warn(`[Ascent Setup] Test Tower could not start a playtest: {err}`)
		end
	end)
	return nil
end

return TestTower
