const Formatting = require("@Shared/Formatting")
const VisualsConfig = require("@Config/Visuals")

const MAX_DOTS = 3
const DEFAULT_INTERVAL = 0.4

const LoadingDots = {}

function LoadingDots.dotted(base: string, shown: number): string
	local text = Formatting.escapeRichText(base) .. string.rep(".", shown)
	const hidden = MAX_DOTS - shown
	if hidden > 0 then
		text ..= `<font transparency="1">{string.rep(".", hidden)}</font>`
	end
	return text
end

function LoadingDots.full(base: string): string
	return LoadingDots.dotted(base, MAX_DOTS)
end

function LoadingDots.animate(label: TextLabel, base: string): () -> ()
	const interval = VisualsConfig.timing.loadingDots or DEFAULT_INTERVAL
	label.RichText = true
	if interval <= 0 then
		label.Text = LoadingDots.full(base)
		return function() end
	end

	local running = true
	task.spawn(function()
		local shown = 0
		while running do
			label.Text = LoadingDots.dotted(base, shown)
			shown = (shown + 1) % (MAX_DOTS + 1)
			task.wait(interval)
		end
	end)
	return function()
		running = false
	end
end

return LoadingDots
