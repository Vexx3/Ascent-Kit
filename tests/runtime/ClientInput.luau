const Support = require("./Support")

const ClientInput = Support.load("src/Shared/ClientInput.luau", {}, {})

const NAN = 0 / 0
const INF = math.huge

assert(ClientInput.isFinite(0), "zero is finite")
assert(ClientInput.isFinite(-1.5), "a negative fraction is finite")
assert(not ClientInput.isFinite(NAN), "NaN is not finite")
assert(not ClientInput.isFinite(INF), "infinity is not finite")
assert(not ClientInput.isFinite(-INF), "negative infinity is not finite")
assert(not ClientInput.isFinite("1"), "a numeric string is not a number")
assert(not ClientInput.isFinite(nil), "nil is not a number")
assert(not ClientInput.isFinite({}), "a table is not a number")
assert(not ClientInput.isFinite(true), "a boolean is not a number")

assert(ClientInput.name("Speed Coil", 64) == "Speed Coil", "an ordinary name survives")
assert(ClientInput.name("", 64) == nil, "an empty name is refused")
assert(
	ClientInput.name(string.rep("a", 64), 64) == string.rep("a", 64),
	"a name exactly at the cap survives"
)
assert(ClientInput.name(string.rep("a", 65), 64) == nil, "a name over the cap is refused")
assert(ClientInput.name(7, 64) == nil, "a number is not a name")
assert(ClientInput.name(nil, 64) == nil, "nil is not a name")

assert(ClientInput.clamped(0.5, 0, 1) == 0.5, "a value in range is unchanged")
assert(ClientInput.clamped(-3, 0, 1) == 0, "a value under the floor is pulled up")
assert(ClientInput.clamped(9, 0, 1) == 1, "a value over the ceiling is pulled down")
assert(ClientInput.clamped(NAN, 0, 1) == nil, "NaN is refused rather than clamped")
assert(ClientInput.clamped(INF, 0, 1) == nil, "infinity is refused rather than clamped")
assert(ClientInput.clamped(-INF, 0, 1) == nil, "negative infinity is refused rather than clamped")
assert(ClientInput.clamped("0.5", 0, 1) == nil, "a numeric string is refused")

assert(ClientInput.wholeInRange(1, 1, 200) == 1, "the first slot survives")
assert(ClientInput.wholeInRange(200, 1, 200) == 200, "the last slot survives")
assert(ClientInput.wholeInRange(0, 1, 200) == nil, "a slot under the range is refused")
assert(ClientInput.wholeInRange(201, 1, 200) == nil, "a slot over the range is refused")
assert(ClientInput.wholeInRange(1.5, 1, 200) == nil, "a fractional slot is refused")
assert(ClientInput.wholeInRange(NAN, 1, 200) == nil, "NaN is refused")
assert(ClientInput.wholeInRange(INF, 1, 200) == nil, "infinity is refused")

const mixed = { "Coil", "", 5, string.rep("b", 101), "Wings" }
const clean = ClientInput.names(mixed, 10, 100)
assert(#clean == 2, "only the two usable names survive")
assert(clean[1] == "Coil" and clean[2] == "Wings", "order is kept")

const many = {}
for index = 1, 50 do
	many[index] = `Tool{index}`
end
assert(#ClientInput.names(many, 8, 100) == 8, "the entry cap holds")
assert(#ClientInput.names({}, 8, 100) == 0, "an empty list stays empty")

print("PASS client input: NaN, both infinities, wrong types, clamping and caps")

return nil
