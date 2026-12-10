const Support = require("./Support")

type Saved = { [string]: number? }

type Field = {
	Set: (value: Saved) -> (),
	held: { value: Saved? },
}

type Entry = { x: unknown, y: unknown, scale: unknown? }

type Fixture = {
	state: string,
	transactions: number,
	saved: { x: Field, y: Field, scale: Field },
	send: (layout: { [string]: Entry }) -> (),
}

const function field(): Field
	const held: { value: Saved? } = {}
	return {
		Set = function(value: Saved)
			held.value = value
		end,
		held = held,
	}
end

const function fixture(): Fixture
	local state: Fixture
	local handler: (player: unknown, layout: unknown) -> () = function(
		_player: unknown,
		_layout: unknown
	)
	end
	const x, y, scale = field(), field(), field()

	Support.load("src/Server/EditUILayout/EditUILayoutService.luau", {
		["@Server/Cooldown"] = Support.cooldown,
		["@Shared/ClientInput"] = Support.clientInput,
		["@Shared/Accounts/AccountData"] = {
			Server = {
				GetState = function(): string
					return state.state
				end,
				Get = function()
					return { uiLayout = { x = x, y = y, scale = scale } }
				end,
				Transaction = function(_player: unknown, callback: () -> ())
					state.transactions += 1
					callback()
					return true, nil
				end,
			},
		},
		["@ServerNetwork/BlinkServer"] = {
			UpdateUILayout = {
				On = function(callback: (player: unknown, layout: unknown) -> ())
					handler = callback
				end,
			},
		},
	}, {}).start()

	const built: Fixture = {
		state = "Ready",
		transactions = 0,
		saved = { x = x, y = y, scale = scale },
		send = function(layout: { [string]: Entry })
			handler({ Name = "Tester" }, layout)
		end,
	}
	state = built
	return state
end

const function savedIn(saved: Field): Saved
	return assert(saved.held.value, "the layout was never saved")
end

const NAN = 0 / 0
const function entry(value: unknown): Entry
	return { x = value, y = value, scale = value }
end

const rejects = fixture()
rejects.send({
	nan = entry(NAN),
	infinite = entry(math.huge),
	negativeInfinite = entry(-math.huge),
	text = entry("0.5"),
	missing = { x = 0.5, y = 0.5 },
	good = entry(0.5),
})
const savedX = savedIn(rejects.saved.x)
assert(savedX.nan == nil, "NaN must not be saved: it passes a range check")
assert(savedX.infinite == nil, "infinity must not be saved")
assert(savedX.negativeInfinite == nil, "negative infinity must not be saved")
assert(savedX.text == nil, "a string must not be saved")
assert(savedX.missing == nil, "an entry missing a field must not be saved")
assert(savedX.good == 0.5, "a finite entry must be saved")

const clamps = fixture()
clamps.send({ high = entry(9), low = entry(-9) })
assert(savedIn(clamps.saved.x).high == 1, "x above 1 must clamp to 1")
assert(savedIn(clamps.saved.y).low == 0, "y below 0 must clamp to 0")
assert(savedIn(clamps.saved.scale).high == 2, "scale must clamp to the editor maximum")
assert(savedIn(clamps.saved.scale).low == 0.5, "scale must clamp to the editor minimum")

const names = fixture()
names.send({ [""] = entry(0.5), [string.rep("a", 65)] = entry(0.5), ok = entry(0.5) })
const named = savedIn(names.saved.x)
assert(named[""] == nil, "an empty name must not be saved")
assert(named[string.rep("a", 65)] == nil, "a name past the cap must not be saved")
assert(named.ok == 0.5, "a normal name must be saved")

const capped = fixture()
const many: { [string]: Entry } = {}
for index = 1, 40 do
	many[`control{index}`] = entry(0.5)
end
capped.send(many)
local count = 0
for _ in savedIn(capped.saved.x) do
	count += 1
end
assert(count == 32, `the entry cap must hold, saved {count}`)

const loading = fixture()
loading.state = "Loading"
loading.send({ good = entry(0.5) })
assert(loading.transactions == 0, "a layout must not be saved before the profile is ready")

print("PASS UI layout validation: NaN, infinities, wrong types, clamping, name and entry caps")

return nil
