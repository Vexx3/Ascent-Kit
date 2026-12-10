const ChangeHistoryService = game:GetService("ChangeHistoryService")

const History = {}

function History.record(name: string, change: () -> ()): ()
	const recording = ChangeHistoryService:TryBeginRecording(name)
	local problem = ""
	const ok = xpcall(change, function(message: unknown)
		problem = debug.traceback(tostring(message), 2)
	end)
	-- Closed either way: Studio starts no recording while one is open, so one
	-- left behind by an error would cost every later change its undo step.
	if recording ~= nil then
		ChangeHistoryService:FinishRecording(
			recording,
			if ok
				then Enum.FinishRecordingOperation.Commit
				else Enum.FinishRecordingOperation.Cancel
		)
	end
	if not ok then
		error(problem, 0)
	end
end

return History
