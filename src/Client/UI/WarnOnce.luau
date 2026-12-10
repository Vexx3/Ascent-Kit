const WarnOnce = {}

function WarnOnce.forPrefix(prefix: string): (key: string, message: string) -> ()
	const warned: { [string]: boolean } = {}

	return function(key: string, message: string): ()
		if warned[key] then
			return
		end

		warned[key] = true
		warn(`{prefix} {message}`)
	end
end

return WarnOnce
