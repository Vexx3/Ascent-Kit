const CollectionService = game:GetService("CollectionService")

const Tags = require("@Shared/Tags")

-- Roblox's own floor for UITextSizeConstraint: smaller is unreadable for most players.
const MIN_TEXT_SIZE = 9
const CONSTRAINT_NAME = "FitTextSize"

const TextFit = {}

local started = false

const function constraintFor(label: GuiObject): UITextSizeConstraint?
	const own = label:FindFirstChild(CONSTRAINT_NAME)
	if own ~= nil and own:IsA("UITextSizeConstraint") then
		return own
	end
	if label:FindFirstChildOfClass("UITextSizeConstraint") ~= nil then
		return nil
	end
	const constraint = Instance.new("UITextSizeConstraint")
	constraint.Name = CONSTRAINT_NAME
	constraint.MinTextSize = MIN_TEXT_SIZE
	constraint.Parent = label
	return constraint
end

const function fit(instance: Instance): ()
	if not (instance:IsA("TextLabel") or instance:IsA("TextButton") or instance:IsA("TextBox")) then
		return
	end
	const constraint = constraintFor(instance)
	instance.TextScaled = true
	if constraint == nil then
		return
	end
	-- Keep the stylesheet's text size as the ceiling for fitted text.
	const function follow(): ()
		const styled = instance:GetStyled("TextSize")
		const size = if type(styled) == "number" then styled else instance.TextSize
		constraint.MaxTextSize = math.max(MIN_TEXT_SIZE, math.floor(size))
	end
	follow()
	instance:GetStyledPropertyChangedSignal("TextSize"):Connect(follow)
end

function TextFit.start(): ()
	if started then
		return
	end
	started = true

	CollectionService:GetInstanceAddedSignal(Tags.fitText):Connect(fit)
	for _, instance in CollectionService:GetTagged(Tags.fitText) do
		fit(instance)
	end
end

return TextFit
