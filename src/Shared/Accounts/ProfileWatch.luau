const ProfileWatch = {}

-- `Data` is Scribe's client accessor, indexed here by root name: its type has
-- fixed fields, which a name held in a variable cannot index.
function ProfileWatch.group(Data: any, roots: { string }, apply: () -> ()): () -> ()
	local queued = false
	local active = true
	const function flush(): ()
		queued = false
		if active then
			apply()
		end
	end
	const function schedule(): ()
		if not queued then
			queued = true
			task.defer(flush)
		end
	end

	const disconnects: { () -> () } = {}
	for _, root in roots do
		const disconnect: () -> () = Data[root].Changed(schedule)
		table.insert(disconnects, disconnect)
	end
	schedule()

	return function()
		active = false
		for _, disconnect in disconnects do
			disconnect()
		end
	end
end

return ProfileWatch
