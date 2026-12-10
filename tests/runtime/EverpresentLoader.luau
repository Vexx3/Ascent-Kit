const Support = require("./Support")

type State = {
	calls: number,
	installed: number,
	warnings: number,
	waited: number,
	neverArrives: boolean?,
	showing: boolean?,
	loader: typeof(require("@Client/ClientObjects/EverpresentLoader")),
}

const function fixture(reply: (State) -> unknown): State
	const players: Support.Fakes = {}
	players.LocalPlayer = { Parent = players }
	local state: State
	const loader = Support.load("src/Client/ClientObjects/EverpresentLoader.luau", {
		["@SharedNetwork/BlinkClient"] = {
			RequestEverpresentCOs = {
				Invoke = function()
					state.calls += 1
					return reply(state)
				end,
			},
		},
		["@Client/ClientObjects"] = {
			installEverpresent = function()
				assert(state.showing, "the screen must cover client-object installation")
				state.installed += 1
				return true
			end,
		},
		["@Config/Messages"] = Support.messages,
		["@Client/Towers/Hud/LoadingScreen"] = {
			presentAsync = function()
				state.showing = true
			end,
			setStage = function(_activity: string, message: string?)
				state.showing = message ~= nil
			end,
		},
		["@Shared/InstanceDelivery"] = {
			waitForInboxAsync = function()
				return {}
			end,
			waitAsync = function(
				_inbox: unknown,
				_delivery: unknown,
				timeout: number
			): Support.Fakes?
				assert(state.showing, "the screen must cover client-object replication")
				state.waited = timeout
				if state.neverArrives == true then
					return nil
				end
				return {
					IsA = function()
						return true
					end,
				}
			end,
		},
	}, { Players = players }, {
		warn = function()
			state.warnings += 1
		end,
	})
	const built: State = { calls = 0, installed = 0, warnings = 0, waited = 0, loader = loader }
	state = built
	return state
end

const ok = fixture(function()
	return { name = "EverpresentCOs", descendants = 0 }
end)
ok.loader.startAsync()
assert(
	ok.calls == 1 and ok.installed == 1 and ok.warnings == 0,
	"a delivery must be asked for once and installed"
)
assert(ok.showing == false, "a completed installation releases the screen")
assert(ok.waited >= 15, "the client must give replication a generous window")
ok.loader.startAsync()
assert(ok.calls == 1 and ok.installed == 1, "starting twice must not ask again")

const declined = fixture(function()
	return nil
end)
declined.loader.startAsync()
assert(
	declined.calls == 1 and declined.installed == 0 and declined.warnings == 0,
	"a declined delivery must not install and must not warn twice"
)

const broken = fixture(function()
	error("transient failure")
end)
broken.loader.startAsync()
assert(
	broken.calls == 1 and broken.installed == 0 and broken.warnings == 1,
	"a failed request must warn once and give up"
)

const stalled = fixture(function(state)
	state.neverArrives = true
	return { name = "EverpresentCOs", descendants = 4 }
end)
stalled.loader.startAsync()
assert(
	stalled.installed == 0 and stalled.warnings == 1,
	"an incomplete delivery must warn rather than install a partial tree"
)

assert(stalled.showing == false, "a timeout releases the screen")
assert(declined.showing == nil, "no delivery needs no client-object screen")

print("PASS everpresent request, refusal, failure, stall, and duplicate-start protection")

return nil
