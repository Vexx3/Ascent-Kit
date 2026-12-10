const RunService = game:GetService("RunService")

const VisualsConfig = require("@Config/Visuals")

const SPEED = VisualsConfig.completions.rainbowSpeed

const Rainbow = {}

function Rainbow.color(): Color3
	return Rainbow.at(0)
end

function Rainbow.at(offset: number): Color3
	return Color3.fromHSV((os.clock() * SPEED + offset) % 1, 1, 1)
end

function Rainbow.run(paint: (Color3) -> ()): RBXScriptConnection
	return RunService.Heartbeat:Connect(function()
		paint(Rainbow.color())
	end)
end

return Rainbow
