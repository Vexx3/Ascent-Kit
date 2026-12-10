--[=[
	What the kit announces on the client, about what the player sees.
	Anything that should count belongs on the server's Events.

		local Client = script.Parent:WaitForChild("Client")
		local Events = require(Client:WaitForChild("Events"))

		Events.towerLoaded:Connect(function(acronym)
			print(`Loaded {acronym}`)
		end)
]=]

const BlinkClient = require("@SharedNetwork/BlinkClient")
const ConfigTypes = require("@Shared/ConfigTypes")
const Signal = require("@Packages/signal")

local started = false

const Events = {
	-- (acronym) each time a tower loads for this player, restarts included.
	towerLoaded = Signal.new() :: Signal.Signal<string>,
	-- () when the tower this player was in is put away, a win included.
	towerLeft = Signal.new() :: Signal.Signal<>,
	-- () when this player wins, as the victory sound plays.
	towerWon = Signal.new() :: Signal.Signal<>,
	-- () once this player's saved data has arrived.
	dataReady = Signal.new() :: Signal.Signal<>,
	-- (key, modifier) as each of the run's modifiers starts, every attempt.
	modifierStarted = Signal.new() :: Signal.Signal<string, ConfigTypes.Modifier>,
	-- (key) as it stops; put back everything `modifierStarted` changed.
	modifierEnded = Signal.new() :: Signal.Signal<string>,
}

function Events.start(): ()
	if started then
		return
	end
	started = true

	BlinkClient.LoadTower.On(function(load)
		Events.towerLoaded:Fire(load.acronym)
	end)
	BlinkClient.UnloadTower.On(function()
		Events.towerLeft:Fire()
	end)
	BlinkClient.TowerWon.On(function()
		Events.towerWon:Fire()
	end)
end

return Events
