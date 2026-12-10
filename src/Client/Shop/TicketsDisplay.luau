const Instances = require("@Shared/Instances")
const Screens = require("@Client/UI/Screens")

local ticketsLabel: TextLabel?
local displayedTickets = 0

const TicketsDisplay = {}

function TicketsDisplay.updateTickets(amount: number): ()
	displayedTickets = amount
	if ticketsLabel ~= nil then
		ticketsLabel.Text = tostring(amount)
	end
end

function TicketsDisplay.setupAsync(): ()
	if ticketsLabel ~= nil then
		return
	end
	const mainMenu = Screens.waitForAsync("MainMenu")
	const main = if mainMenu ~= nil then Instances.findFrame(mainMenu, "Main") else nil
	ticketsLabel = Instances.findLabel(main, "TicketsLabel", true)
	if ticketsLabel == nil then
		warn("MainMenu.Main needs a TextLabel named TicketsLabel for the tickets display.")
		return
	end
	TicketsDisplay.updateTickets(displayedTickets)
end

return TicketsDisplay
