const TweenService = game:GetService("TweenService")

const RingSelectConfig = require("@Config/RingSelect")

local cover: Frame? = nil

const RingTransition = {}

const function fadeAsync(to: number): ()
	const frame = cover
	if frame == nil then
		return
	end

	const seconds = RingSelectConfig.worldFade
	if seconds <= 0 then
		frame.BackgroundTransparency = to
		frame.Visible = to < 1
		return
	end

	if to < 1 then
		frame.Visible = true
	end

	const tween = TweenService:Create(
		frame,
		TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ BackgroundTransparency = to }
	)
	tween:Play()
	tween.Completed:Wait()

	if to >= 1 then
		frame.Visible = false
	end
end

function RingTransition.coverAsync(): ()
	fadeAsync(0)
end

function RingTransition.revealAsync(): ()
	fadeAsync(1)
end

function RingTransition.holdAsync(): ()
	if RingSelectConfig.worldHold > 0 then
		task.wait(RingSelectConfig.worldHold)
	end
end

function RingTransition.start(screen: ScreenGui): ()
	if cover ~= nil then
		return
	end

	const frame = screen:FindFirstChild("WorldFade")
	if frame == nil or not frame:IsA("Frame") then
		return
	end
	frame.BackgroundTransparency = 1
	frame.Visible = false
	cover = frame
end

function RingTransition.destroy(): ()
	if cover ~= nil then
		cover.Visible = false
		cover = nil
	end
end

return RingTransition
