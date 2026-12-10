const ProfileWatch = {}

-- `Data` is Scribe's client accessor, indexed here by root name: its type has
-- fixed fields, which a name held in a variable cannot index.
function ProfileWatch.group(Data: any, roots: { string }, apply: () -> ()): ()
	local queued = false
	const function flush(): ()
		queued = false
		apply()
	end

	for _, root in roots do
		Data[root].Changed(function()
			if queued then
				return
			end
			queued = true
			task.defer(flush)
		end)
	end
	queued = true
	task.defer(flush)
end

return ProfileWatch
