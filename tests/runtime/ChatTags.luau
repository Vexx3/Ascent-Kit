const Support = require("./Support")
const Color3 = Support.engine.Color3

const Formatting = Support.load("src/Shared/Formatting.luau", {
	["@Config/Messages"] = Support.messages,
	["@Config/Chat"] = { messages = {}, webhooks = {} },
	["@Shared/ConfigTypes"] = {},
	["@Config/Project"] = { currencyWord = "Ticket", currencyWordPlural = "Tickets" },
}, {})

const RED = Color3.fromRGB(255, 0, 0)
const BLUE = Color3.fromRGB(0, 0, 255)
const GREEN = Color3.fromRGB(0, 255, 0)

const function spans(drawn: string): { { color: string, text: string } }
	const found = {}
	for color, text in string.gmatch(drawn, '<font color="#(%x+)">(.-)</font>') do
		table.insert(found, { color = string.lower(color), text = text :: string })
	end
	return found
end

const function hex(color: typeof(RED)): string
	return string.lower(color:ToHex())
end

const fade = spans(Formatting.chatTag({ text = "[VIP]", colors = { RED, GREEN, BLUE } }))
assert(#fade == 5, "one span per character")
assert(fade[1].text == "[" and fade[5].text == "]", "in the order the text is written")
assert(fade[1].color == hex(RED), "the first character is the first stop")
assert(fade[3].color == hex(GREEN), "a middle stop lands on the middle character")
assert(fade[5].color == hex(BLUE), "and the last character is the last stop")
assert(
	fade[2].color ~= hex(RED) and fade[2].color ~= hex(GREEN),
	"a character between two stops is between them, not either"
)

const pair = spans(Formatting.chatTag({ text = "[VIP]", colors = { RED, BLUE } }))
assert(pair[1].color == hex(RED) and pair[5].color == hex(BLUE), "two stops span the whole tag")

const drawn = Formatting.chatTag({ text = "[VIP]", colors = { RED, BLUE } })
assert(string.gsub(drawn, '<font color="#%x+">.-</font>', "") == "", "the tag colours itself alone")

assert(
	spans(Formatting.chatTag({ text = "[VIP]", color = GREEN, colors = { RED, BLUE } }))[1].color
		== hex(RED),
	"a style with both fades"
)

const escaped = spans(Formatting.chatTag({ text = "<&>", colors = { RED, BLUE } }))
assert(
	escaped[1].text == "&lt;" and escaped[2].text == "&amp;" and escaped[3].text == "&gt;",
	"each character is escaped where it stands"
)

const wide = spans(Formatting.chatTag({ text = "★VIP★", colors = { RED, BLUE } }))
assert(
	#wide == 5 and wide[1].text == "★" and wide[5].text == "★",
	"a multi-byte character is one character"
)

const lone = spans(Formatting.chatTag({ text = "V", colors = { RED, BLUE } }))
assert(#lone == 1 and lone[1].color == hex(RED), "one character takes the first stop")

assert(
	Formatting.chatTag({ text = "[VIP]", color = RED })
		== `<font color="#{RED:ToHex()}">[VIP]</font>`,
	"a lone color draws one span"
)
assert(
	Formatting.chatTag({ text = "[VIP]", colors = { GREEN } })
		== `<font color="#{GREEN:ToHex()}">[VIP]</font>`,
	"and a one-stop colors list is that same flat span, since it cannot fade"
)
assert(
	Formatting.chatTag({ text = "[VIP]" }) == "[VIP]",
	"a style with neither still shows its text rather than erroring"
)

print("PASS chat tags: only the tag is coloured, a gradient one character at a time")

for _, enabled in { true, false } do
	const players = {
		[1] = { UserId = 1, AttributeChanged = Support.signal() },
		[3] = { UserId = 3, AttributeChanged = Support.signal() },
		[4] = { UserId = 4, AttributeChanged = Support.signal() },
	}
	const boardChanged = Support.signal()
	const chatService: Support.Fakes = {}
	const chat = Support.load("src/Client/Chat.luau", {
		["@Config/Chat"] = {
			tags = { byUser = { [3] = "VIP" }, byGroup = {}, styles = { VIP = { text = "[VIP]" } } },
		},
		["@Config/GamePasses"] = {},
		["@Shared/Accounts/AccountData"] = {
			Client = {
				OnLeaderboard = boardChanged,
				GetLeaderboard = function(name: string)
					assert(enabled and name == "Elo", "only read the Elo board when enabled")
					return { { UserId = 1, Rank = 1 }, { UserId = 3, Rank = 3 } }
				end,
			},
		},
		["@Shared/Accounts/EloProfile"] = {
			isEnabled = function()
				return enabled
			end,
		},
		["@Shared/Accounts/GroupRanks"] = {},
		["@Shared/Shop/EconomyFeatures"] = {},
		["@Shared/PlayerAttributes"] = {},
		["@Shared/Formatting"] = Formatting,
	}, {
		Players = {
			PlayerAdded = Support.signal(),
			PlayerRemoving = Support.signal(),
			GetPlayers = function()
				return players
			end,
			GetPlayerByUserId = function(_self: unknown, id: number)
				return players[id]
			end,
		},
		TextChatService = chatService,
	}, {
		Instance = {
			new = function()
				return {}
			end,
		},
		task = {
			spawn = function(callback: (unknown) -> (), player: unknown)
				callback(player)
			end,
		},
	})
	chat.start()
	const incoming = chatService.OnIncomingMessage :: (Support.Fakes) -> Support.Fakes
	const function prefix(userId: number?): unknown
		return incoming({
			TextSource = if userId ~= nil then { UserId = userId } else nil,
			PrefixText = "PlayerName:",
		}).PrefixText
	end

	assert(
		prefix(3) == (if enabled then "#3 [VIP] PlayerName:" else "[VIP] PlayerName:"),
		"the Elo rank goes before the player tag and name"
	)
	assert(prefix(1) == (if enabled then "#1 PlayerName:" else nil), "rank works without a tag")
	assert(
		prefix(4) == nil and prefix(nil) == nil,
		"unranked players and system messages keep their prefix"
	)
	boardChanged:Fire("Towers", { { UserId = 4, Rank = 1 } })
	assert(prefix(4) == nil, "other boards never change the chat rank")
	boardChanged:Fire("Elo", { { UserId = 3, Rank = 1 } })
	assert(prefix(1) == nil, "a player who leaves the Elo board loses the rank")
	assert(
		prefix(3) == (if enabled then "#1 [VIP] PlayerName:" else "[VIP] PlayerName:"),
		"new ranks apply to later messages only when Elo is enabled"
	)
end

print("PASS Elo chat ranks and leaderboard updates")

return nil
