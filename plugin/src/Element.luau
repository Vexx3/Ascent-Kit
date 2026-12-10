const React = require("@DevPackages/react")

const Element = {}

-- React.createElement, typed so the new solver can check a call: react-lua
-- gives it a props generic the solver cannot instantiate.
function Element.create(
	component: unknown,
	props: unknown,
	children: ({ [string]: React.ReactNode } | React.ReactNode)?
): React.ReactNode
	const createElement = React.createElement :: any
	if children == nil then
		return createElement(component, props)
	end
	return createElement(component, props, children)
end

return Element
