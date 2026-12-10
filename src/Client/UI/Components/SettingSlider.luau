const RunService = game:GetService("RunService")
const TweenService = game:GetService("TweenService")
const UserInputService = game:GetService("UserInputService")

const Theme = require("@Client/UI/Theme")
const Trove = require("@Packages/trove")

const GLIDE_SECONDS = 0.12

export type SliderConfig = {
	min: number,
	max: number,
	increment: number?,
	defaultValue: number?,
}

-- Steps are rounded to this, so a step of 0.05 lands on 1.15 rather than on
-- 1.1500000000000001, which is what would be shown and saved.
const STEP_PRECISION = 1e6

const function snap(value: number, minimum: number, maximum: number, increment: number): number
	const stepped = minimum + math.round((value - minimum) / increment) * increment
	return math.clamp(math.round(stepped * STEP_PRECISION) / STEP_PRECISION, minimum, maximum)
end

const function placeThumb(
	percent: number,
	trackWidth: number,
	thumbHeight: number
): (number, number)
	const diameter = math.clamp(thumbHeight / trackWidth, 0, 1)
	return diameter, diameter / 2 + percent * (1 - diameter)
end

const function percentAt(screenX: number, track: GuiObject, thumbWidth: number): number?
	const usableWidth = track.AbsoluteSize.X - thumbWidth
	if usableWidth <= 0 then
		return nil
	end
	const startX = track.AbsolutePosition.X + thumbWidth / 2
	return math.clamp((screenX - startX) / usableWidth, 0, 1)
end

const function isPress(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
end

const function SettingSlider(
	frame: Frame,
	config: SliderConfig,
	label: TextLabel?,
	formatValue: (number) -> string,
	onChanged: (number) -> ()
): (((number) -> ())?, (() -> ())?)
	const holder = frame:FindFirstChild("SliderFrame")
	if holder == nil or not holder:IsA("GuiObject") then
		return nil, nil
	end

	const thumb = holder:FindFirstChild("Thumb")
	const fill = holder:FindFirstChild("Fill")
	if thumb == nil or not thumb:IsA("GuiButton") or fill == nil or not fill:IsA("GuiObject") then
		warn(`{holder:GetFullName()} needs existing Thumb and Fill GuiObjects.`)
		return nil, nil
	end

	const minimum = config.min
	const maximum = config.max
	const increment = config.increment or 1
	if maximum <= minimum or increment <= 0 then
		warn(`{holder:GetFullName()} has an invalid slider range.`)
		return nil, nil
	end

	const originalHolderActive = holder.Active
	const originalThumbActive = thumb.Active
	const originalThumbZIndex = thumb.ZIndex
	const fillY = fill.Size.Y
	const trove = Trove.new()
	const glideTrove = trove:Extend()
	local value = minimum
	local shown = 0
	local dragging = false
	local dragTouch: InputObject? = nil

	const function percentOf(nextValue: number): number
		return (nextValue - minimum) / (maximum - minimum)
	end

	const function render(): ()
		const width = holder.AbsoluteSize.X
		if width > 0 then
			const diameter, center = placeThumb(shown, width, thumb.AbsoluteSize.Y)
			thumb.Size = UDim2.new(diameter, 0, thumb.Size.Y.Scale, thumb.Size.Y.Offset)
			thumb.Position = UDim2.fromScale(center, 0.5)
			fill.Size = UDim2.new(center, 0, fillY.Scale, fillY.Offset)
		end
		if label ~= nil then
			label.Text = formatValue(value)
		end
	end

	const function glideToValue(): ()
		glideTrove:Clean()
		const from = shown
		const target = percentOf(value)
		if Theme.reducedMotion() or from == target then
			shown = target
			render()
			return
		end
		const startedAt = os.clock()
		glideTrove:Add(RunService.PreRender:Connect(function()
			const alpha = math.min((os.clock() - startedAt) / GLIDE_SECONDS, 1)
			const eased =
				TweenService:GetValue(alpha, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			shown = math.lerp(from, target, eased)
			render()
			if alpha >= 1 then
				glideTrove:Clean()
			end
		end))
	end

	const function setValue(nextValue: number): ()
		glideTrove:Clean()
		value = snap(nextValue, minimum, maximum, increment)
		shown = percentOf(value)
		render()
	end

	const function setFromScreenX(screenX: number): ()
		const percent = percentAt(screenX, holder, thumb.AbsoluteSize.X)
		if percent == nil then
			return
		end
		glideTrove:Clean()
		shown = percent
		value = snap(math.lerp(minimum, maximum, percent), minimum, maximum, increment)
		render()
	end

	const function beginDrag(input: InputObject): ()
		if dragging or not isPress(input) then
			return
		end
		dragging = true
		dragTouch = if input.UserInputType == Enum.UserInputType.Touch then input else nil
		setFromScreenX(input.Position.X)
	end

	holder.Active = true
	thumb.Active = true
	thumb.AnchorPoint = Vector2.new(0.5, 0.5)
	fill.AnchorPoint = Vector2.new(0, 0.5)
	fill.Position = UDim2.fromScale(0, 0.5)
	thumb.ZIndex = math.max(thumb.ZIndex, fill.ZIndex + 1)
	setValue(config.defaultValue or minimum)
	trove:Add(holder:GetPropertyChangedSignal("AbsoluteSize"):Connect(render))
	trove:Add(thumb:GetPropertyChangedSignal("AbsoluteSize"):Connect(render))

	trove:Add(holder.InputBegan:Connect(beginDrag))
	trove:Add(thumb.InputBegan:Connect(beginDrag))
	trove:Add(UserInputService.InputChanged:Connect(function(input: InputObject)
		if not dragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input == dragTouch then
			setFromScreenX(input.Position.X)
		end
	end))
	trove:Add(UserInputService.InputEnded:Connect(function(input: InputObject)
		if not dragging then
			return
		end

		const endedDrag = if dragTouch ~= nil
			then input == dragTouch
			else input.UserInputType == Enum.UserInputType.MouseButton1
		if not endedDrag then
			return
		end

		dragging = false
		dragTouch = nil
		glideToValue()
		onChanged(value)
	end))

	const function destroy(): ()
		trove:Destroy()
		holder.Active = originalHolderActive
		thumb.Active = originalThumbActive
		thumb.ZIndex = originalThumbZIndex
	end

	return setValue, destroy
end

return SettingSlider
