const serde = require("@lune/serde")
const task = require("@lune/task")

const Support = require("./Support")

const function fakeTask()
	const waited: { number } = {}
	return waited,
		{
			wait = function(seconds: number)
				table.insert(waited, seconds)
			end,
			spawn = function(callback, ...)
				callback(...)
			end,
		}
end

const function retryWith(taskStub: Support.Loaded)
	return Support.load("src/Server/Retry.luau", {}, {}, { task = taskStub })
end

type WebhookResponse = {
	Success: boolean,
	StatusCode: number,
	Headers: { [string]: string },
	Body: string?,
}

type WebhookRequest = {
	Url: string,
	Method: string,
	Headers: { [string]: string },
	Body: string,
}

type WebhookPayload = {
	content: string?,
	allowed_mentions: { parse: { string } }?,
}

const function response(
	status: number,
	headers: { [string]: string }?,
	body: string?
): WebhookResponse
	return {
		Success = status >= 200 and status < 300,
		StatusCode = status,
		Headers = headers or {},
		Body = body,
	}
end

const function webhookWith(replies: { WebhookResponse | string }, yieldFirst: boolean?)
	local now = 0
	local encoded: WebhookPayload? = nil
	const waited: { number } = {}
	const requests: { WebhookRequest } = {}
	const webhook = Support.load("src/Server/Announcements/Webhook.luau", {}, {
		HttpService = {
			GetSecret = function(_, name: string): string
				assert(name ~= "MISSING", "secret not found")
				return name
			end,
			JSONEncode = function(_, payload: WebhookPayload): string
				encoded = payload
				return payload.content or "{}"
			end,
			JSONDecode = function(_, json: string): unknown
				return serde.decode("json", json)
			end,
			RequestAsync = function(_, request: WebhookRequest): WebhookResponse
				table.insert(requests, request)
				const index = #requests
				if yieldFirst == true and index == 1 then
					task.wait()
					assert(#requests == 1, "a second request must wait for the first response")
				end
				const reply = replies[index]
				if type(reply) == "string" then
					error(reply)
				end
				return reply or response(204)
			end,
		},
	}, {
		os = {
			clock = function(): number
				return now
			end,
		},
		task = {
			defer = task.defer,
			wait = function(delay: number): ()
				table.insert(waited, math.round(delay * 100))
				now += delay
			end,
		},
	})
	return webhook, requests, waited, function(): WebhookPayload?
		return encoded
	end
end

const firstTry, firstRequests, firstWaits, lastPayload = webhookWith({})
assert(firstTry.postAsync("HOOK", { content = "@everyone" }) == true, "the first post succeeds")
assert(#firstRequests == 1 and #firstWaits == 0, "a successful post neither waits nor retries")
const request = firstRequests[1]
assert(request.Url == "HOOK" and request.Method == "POST", "the request uses the original secret")
assert(request.Headers["Content-Type"] == "application/json", "the webhook posts JSON")
const encoded = lastPayload()
assert(
	encoded ~= nil and encoded.allowed_mentions ~= nil and #encoded.allowed_mentions.parse == 0,
	"a post pings nobody, whatever a player's name spells"
)

const recovered, recoveredRequests, recoveredWaits = webhookWith({
	response(429, nil, '{"retry_after":0.25,"global":false}'),
	response(429, { ["rEtRy-AfTeR"] = "1.5" }, '{"retry_after":1.75,"global":true}'),
})
assert(
	recovered.postAsync("HOOK", {}) == true and #recoveredRequests == 3,
	"a rate-limited post retries in place"
)
assert(
	table.concat(recoveredWaits, ",") == "30,180",
	"honor fractional seconds and the longer of the two Discord delays"
)

const shared, sharedRequests, sharedWaits = webhookWith({
	response(204, { ["X-RateLimit-Remaining"] = "0", ["X-RateLimit-Reset-After"] = "1.1" }),
})
assert(shared.postAsync("HOOK", {}) and shared.postAsync("OTHER", {}), "both secret names can post")
assert(
	#sharedRequests == 2 and #sharedWaits == 1 and sharedWaits[1] == 115,
	"wait for an exhausted bucket before the next post"
)

const limited = response(429, nil, "invalid JSON")
const givenUp, givenUpRequests, fallbackWaits = webhookWith({ limited, limited, limited })
assert(
	givenUp.postAsync("HOOK", {}) == false and #givenUpRequests == 3,
	"malformed 429s retry a bounded number of times"
)
assert(givenUp.postAsync("OTHER", {}), "another post can proceed when Discord's cooldown ends")
assert(table.concat(fallbackWaits, ",") == "205,405,805", "even the final 429 pauses the next post")

const transient, transientRequests, transientWaits = webhookWith({ "timeout", response(502) })
assert(
	transient.postAsync("HOOK", {}) == true and #transientRequests == 3,
	"transport and server errors can recover"
)
assert(table.concat(transientWaits, ",") == "200,400", "transient errors keep exponential backoff")

for _, status in { 401, 403, 404 } do
	const refused, refusedRequests = webhookWith({ response(status) })
	assert(refused.postAsync("HOOK", {}) == false, "an invalid destination refuses the post")
	assert(
		refused.postAsync("HOOK", {}) == false and #refusedRequests == 1,
		"stop sending to a rejected secret"
	)
	assert(refused.postAsync("OTHER", {}), "a rejected secret does not disable other webhooks")
end

const noSecret, missingRequests = webhookWith({})
assert(
	noSecret.postAsync("MISSING", {}) == false and #missingRequests == 0,
	"a missing secret skips HTTP"
)

const queued, queuedRequests = webhookWith({}, true)
const deliveryResults: { [number]: boolean? } = {}
for index = 1, 66 do
	task.spawn(function()
		const name = if index % 2 == 0 then "OTHER" else "HOOK"
		deliveryResults[index] = queued.postAsync(name, { content = tostring(index) })
	end)
end
for _ = 1, 10 do
	if deliveryResults[64] ~= nil and deliveryResults[66] ~= nil then
		break
	end
	task.wait()
end
assert(
	deliveryResults[65] == false and deliveryResults[66] == false,
	"the queue refuses posts past capacity"
)
assert(#queuedRequests == 64, "only accepted posts reach Discord")
for index = 1, 64 do
	assert(
		deliveryResults[index] == true and queuedRequests[index].Body == tostring(index),
		"the shared queue preserves submission order"
	)
end

const function badgesThatAnswer(results: { Support.Loaded })
	local attempts = 0
	const granted: { number } = {}
	const waited, taskStub = fakeTask()
	const Badges = Support.load("src/Server/Towers/Badges.luau", {
		["@Server/Teleport/AreaBadges"] = {
			awarded = function(_player: unknown, badgeId: number)
				table.insert(granted, badgeId)
			end,
		},
		["@Server/Retry"] = retryWith(taskStub),
	}, {
		BadgeService = {
			AwardBadgeAsync = function()
				attempts += 1
				const answer = results[attempts]
				if answer == "error" then
					error("HTTP 500")
				end
				return answer
			end,
		},
	}, { task = taskStub })
	return Badges, function()
		return attempts
	end, granted, waited
end

const player = { UserId = 1, Name = "Tester" } :: Support.Loaded

const awarded, awardedAttempts, awardedGrants = badgesThatAnswer({ true })
assert(awarded.awardAsync(player, 42) == true, "an award that works is reported as one")
assert(awardedAttempts() == 1, "and attempted once")
assert(
	table.concat(awardedGrants, ",") == "42",
	"and an Area gated behind it is told, so it opens without a rejoin"
)

const refused, refusedAttempts, refusedGrants = badgesThatAnswer({ false })
assert(refused.awardAsync(player, 42) == false, "a badge that was not awardable answers false")
assert(refusedAttempts() == 1, "and is not asked again, because the answer will not change")
assert(#refusedGrants == 0, "and nothing is told it was granted")

const flaky, flakyAttempts, flakyGrants, flakyWaits = badgesThatAnswer({ "error", "error", true })
assert(flaky.awardAsync(player, 42) == true, "an award that errors twice still lands")
assert(flakyAttempts() == 3, "on the third attempt")
assert(table.concat(flakyWaits, ",") == "2,4", "with the wait doubling")
assert(#flakyGrants == 1, "and is granted once, not once per attempt")

const lost, lostAttempts = badgesThatAnswer({ "error", "error", "error", true })
assert(lost.awardAsync(player, 42) == false, "an award that keeps erroring gives up")
assert(lostAttempts() == 3, "bounded rather than forever")

const none, noneAttempts = badgesThatAnswer({ true })
assert(none.awardAsync(player, 0) == false, "a badge id of 0 is not a badge")
assert(noneAttempts() == 0, "and asks Roblox nothing")

local announced = 0
local kicked = 0
const Announcements = Support.load("src/Server/Announcements/AnnouncementsService.luau", {
	["@Shared/Modifiers/ModifierRules"] = Support.modifierRules(),
	["@ServerNetwork/BlinkServer"] = {
		GameAnnouncement = {
			FireAll = function()
				announced += 1
			end,
		},
	},
	["@Config/Chat"] = {
		antiCheatKickMessages = { "{Player} was removed." },
		messages = {},
		webhooks = {},
	},
	["@Shared/Towers/Difficulty"] = {},
	["@Shared/Formatting"] = Support.formatting,
	["@Config/Project"] = { useDisplayName = false },
	["@Shared/Towers/Time"] = {},
	["@Shared/Towers/TowerTypes"] = {},
	["@Server/Announcements/Webhook"] = {
		postAsync = function()
			return true
		end,
	},
}, {
	HttpService = {},
	MessagingService = {},
	Players = { PlayerRemoving = { Connect = function() end } },
})

const offender = {
	Name = "Cheater",
	DisplayName = "Cheater",
	Kick = function()
		kicked += 1
	end,
} :: Support.Loaded

assert(Announcements.antiCheatKick(offender, "reason") == true, "the first touch kicks")
assert(Announcements.antiCheatKick(offender, "reason") == false, "a second limb does not")
assert(Announcements.antiCheatKick(offender, "reason") == false, "nor a third")
assert(kicked == 1, "one kick for one offence")
assert(announced == 1, "and one announcement")

local shown = 0
const subscribers: { [string]: (Support.Loaded) -> () } = {}
local nextId = 0
const Global = Support.load("src/Server/Announcements/AnnouncementsService.luau", {
	["@Shared/Modifiers/ModifierRules"] = Support.modifierRules(),
	["@ServerNetwork/BlinkServer"] = {
		GameWinAnnouncement = {
			FireAll = function()
				shown += 1
			end,
		},
	},
	["@Config/Chat"] = { antiCheatKickMessages = {}, messages = {}, webhooks = { enabled = false } },
	["@Shared/Towers/Difficulty"] = {
		getInfo = function()
			return {
				announceGlobally = true,
				color = Support.engine.Color3.new(1, 1, 1),
				fancyFont = false,
			}
		end,
	},
	["@Shared/Formatting"] = Support.formatting,
	["@Config/Project"] = { useDisplayName = false },
	["@Shared/Towers/Time"] = {},
	["@Shared/Towers/TowerTypes"] = {},
	["@Server/Announcements/Webhook"] = {},
}, {
	HttpService = {
		GenerateGUID = function()
			nextId += 1
			return `win-{nextId}`
		end,
	},
	MessagingService = {
		SubscribeAsync = function(_, topic, callback)
			subscribers[topic] = callback
		end,
		PublishAsync = function() end,
	},
	Players = { PlayerRemoving = { Connect = function() end } },
}, {
	task = {
		spawn = function(callback, ...)
			callback(...)
		end,
	},
})
Global.start()
const winner = {
	player = { Name = "Climber", DisplayName = "Climber" },
	mode = "Normal",
	towerTimer = 60,
	boostItemNames = {},
	modifiers = {},
}
Global.winAnnouncement(winner, "Tower of Hell", "Insane")
Global.winAnnouncement(winner, "Tower of Hell", "Insane")
assert(shown == 2, "each win shows here at once")
subscribers.GlobalWin({ Data = { messageId = "win-1" } })
subscribers.GlobalWin({ Data = { messageId = "win-2" } })
assert(shown == 2, "and neither shows again when it comes back from MessagingService")
subscribers.GlobalWin({
	Data = {
		messageId = "elsewhere",
		playerName = "Other",
		endingName = "ToE",
		difficultyName = "Insane",
		time = 5,
		boostsUsed = {},
		allJumps = false,
		global = true,
	},
})
assert(shown == 3, "a win from another server still shows")

local removed = 0
assert(
	Global.antiCheatKick(
		{
			Name = "Other",
			Kick = function()
				removed += 1
			end,
		} :: Support.Loaded,
		"reason"
	),
	"an empty kick list still kicks"
)
assert(removed == 1, "once")

print("PASS web calls: retried where it matters, refused where it cannot help, reported once")

return nil
