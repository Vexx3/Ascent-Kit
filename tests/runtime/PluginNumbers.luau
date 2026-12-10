const Support = require("./Support")

const NumberInput = Support.load("plugin/src/NumberInput.luau", {}, {})

const function accepts(text: string, rules, expected: number?)
	const ok, value, why = NumberInput.parse(text, rules)
	assert(ok, `"{text}" must be accepted, and was refused: {why}`)
	assert(value == expected, `"{text}" must read as {expected}, and read as {value}`)
end

const function refuses(text: string, rules)
	const ok, value = NumberInput.parse(text, rules)
	assert(not ok, `"{text}" must be refused, and was read as {value}`)
end

refuses("5.3x", { optional = true })
refuses("abc", { optional = true })
refuses("nan", { optional = true })
refuses("inf", { optional = true })
refuses("-inf", { optional = true })

accepts("", { optional = true }, nil)
accepts("   ", { optional = true }, nil)
refuses("", {})

accepts(" 5.33 ", {}, 5.33)
accepts("0", { min = 0 }, 0)

refuses("12.5", { whole = true })
accepts("2124567890123456", { whole = true, min = 1 }, 2124567890123456)
refuses("0", { whole = true, min = 1 })

refuses("-1", { min = 0 })
refuses("91", { max = 90 })
accepts("90", { max = 90 }, 90)

assert(NumberInput.format(2124567890123456) == "2124567890123456", "a badge ID shows whole")
assert(NumberInput.format(nil) == "", "nothing shows as an empty box")
assert(NumberInput.format(0.25) == "0.25", "a decimal shows as a decimal")

print("PASS plugin numbers: a typo is refused rather than written as nothing")

return nil
