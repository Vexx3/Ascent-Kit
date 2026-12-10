local enabled = true

const Confirmations = {}

function Confirmations.setEnabled(on: boolean): ()
	enabled = on
end

function Confirmations.enabled(): boolean
	return enabled
end

return Confirmations
