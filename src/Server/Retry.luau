const Retry = {}

function Retry.withBackoffAsync(
	attempts: number,
	firstWait: number,
	request: () -> unknown
): (boolean, unknown)
	local delay = firstWait
	local success, result = pcall(request)
	for _ = 2, attempts do
		if success then
			break
		end
		task.wait(delay)
		delay *= 2
		success, result = pcall(request)
	end
	return success, result
end

return Retry
