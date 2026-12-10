--[=[
	What the kit announces, each once it has finished with what it describes.
	The Hooking Into the Kit guide lists every field.

		local ServerScriptService = game:GetService("ServerScriptService")
		local Events = require(ServerScriptService.Server.Events)

		Events.towerWon:Connect(function(player, win)
			print(`{player.Name} beat {win.tower} in {win.time} seconds`)
		end)
]=]

const ConfigTypes = require("@Shared/ConfigTypes")
const Signal = require("@Packages/signal")
const TowerTypes = require("@Shared/Towers/TowerTypes")

export type RunMode = "Normal" | "AllJumps"

--- One tower beaten. `ending` is the winpad's EndingID.
export type TowerWin = {
	tower: string,
	ending: string,
	time: number,
	mode: RunMode,
	boosted: boolean,
	firstWin: boolean,
	personalBest: boolean,
	rush: string?,
	modifiers: { string },
}

--- A whole rush beaten.
export type RushWin = {
	rush: string,
	time: number,
	mode: RunMode,
	boosted: boolean,
	personalBest: boolean,
	modifiers: { string },
}

--- A run that ended without a win, and why.
export type RunEnd = {
	tower: string,
	reason: ConfigTypes.RunEndReason,
	time: number,
	mode: TowerTypes.PlayerMode,
	checkpoints: number,
	checkpointCount: number,
	boosted: boolean,
	rush: string?,
	modifiers: { string },
}

local started = false
const startedSignal = Signal.new() :: Signal.Signal<>

const Events = {
	-- (player, win) after a win is saved.
	towerWon = Signal.new() :: Signal.Signal<Player, TowerWin>,
	-- (player, win) after the last tower of a rush.
	rushWon = Signal.new() :: Signal.Signal<Player, RushWin>,
	-- (player, acronym, mode) once an attempt at a tower has loaded.
	towerLoaded = Signal.new() :: Signal.Signal<Player, string, string>,
	-- (player, acronym) when a player leaves a tower without winning.
	towerLeft = Signal.new() :: Signal.Signal<Player, string>,
	-- (player, run) when a run ends without a win, restarts included.
	runEnded = Signal.new() :: Signal.Signal<Player, RunEnd>,
	-- (player, itemId, price) after a ticket shop purchase is saved.
	shopPurchased = Signal.new() :: Signal.Signal<Player, string, number>,
	-- (player, passName) when a game pass applies: joined, bought or gifted.
	gamePassApplied = Signal.new() :: Signal.Signal<Player, string>,
	-- (player, amount, source) after tickets are added: "Tower" or "GamePass".
	ticketsAwarded = Signal.new() :: Signal.Signal<Player, number, string>,
	-- (player) once a player's saved data has loaded.
	playerDataReady = Signal.new() :: Signal.Signal<Player>,
}

--- Waits until the kit has started. Connecting to a signal needs no wait.
function Events.waitForStartAsync(): ()
	if not started then
		startedSignal:Wait()
	end
end

--- Called once, by the server entry point.
function Events.markStarted(): ()
	if started then
		return
	end
	started = true
	startedSignal:Fire()
end

return Events
