--[=[
	Posting to a Discord webhook. The URL is a credential, so it is a Creator
	Dashboard secret: `NORMAL_WEBHOOK`, `ALL_JUMPS_WEBHOOK`, `ANTICHEAT_WEBHOOK`
	and any a difficulty band names.
]=]

const HttpService = game:GetService("HttpService")
const LogService = game:GetService("LogService")

const ATTEMPTS = 3
const FIRST_RETRY = 2
const MAX_PENDING = 64
const RESET_MARGIN = 0.05

type Job = { secretName: string, body: string, waiter: thread }
type Response = { StatusCode: number, Headers: { [string]: string }, Body: string? }

const warnedSecrets: { [string]: true? } = {}
const disabledSecrets: { [string]: true? } = {}
const pending: { Job } = {}
local draining = false
local warnedFull = false
-- Different secret names can point at the same webhook, and Discord can also
-- rate-limit all requests from the server. Use one queue and one deadline.
local readyAt = 0

const Webhook = {}

const function getSecret(secretName: string): Secret?
	const success, secretOrError = pcall(function()
		return HttpService:GetSecret(secretName)
	end)
	if not success then
		if not warnedSecrets[secretName] then
			warnedSecrets[secretName] = true
			LogService:Warn(
				'Webhook secret "{secret}" is missing or unavailable. '
					.. "Add it under Creator Dashboard > Secrets, or turn webhooks off "
					.. "in Config > Chat.",
				{ secret = secretName }
			)
		end
		return nil
	end
	return secretOrError
end

const function seconds(value: unknown): number?
	const number = if type(value) == "number"
		then value
		elseif type(value) == "string" then tonumber(value)
		else nil
	return if number ~= nil and math.isfinite(number) and number >= 0 then number else nil
end

const function rateLimitDelay(response: Response, fallback: number): number?
	const headers: { [string]: string? } = {}
	for key, value in response.Headers do
		headers[string.lower(key)] = value
	end
	const header = seconds(headers["retry-after"])
	const reset = seconds(headers["x-ratelimit-reset-after"])
	if response.StatusCode ~= 429 then
		return header or (if headers["x-ratelimit-remaining"] == "0" then reset else nil)
	end

	local bodyDelay: number? = nil
	const body = response.Body
	if body ~= nil then
		const decoded, data = pcall(function(): unknown
			return HttpService:JSONDecode(body)
		end)
		if decoded and type(data) == "table" then
			bodyDelay = seconds((data :: { [string]: unknown }).retry_after)
		end
	end
	if header ~= nil and bodyDelay ~= nil then
		return math.max(header, bodyDelay)
	end
	return header or bodyDelay or reset or fallback
end

const function sendAsync(job: Job): boolean
	const secretName = job.secretName
	if disabledSecrets[secretName] then
		return false
	end
	const link = getSecret(secretName)
	if link == nil then
		return false
	end

	local backoff = FIRST_RETRY
	local status: number? = nil
	for attempt = 1, ATTEMPTS do
		const waitTime = readyAt - os.clock()
		if waitTime > 0 then
			task.wait(waitTime)
		end

		const requested, response = pcall(function()
			return HttpService:RequestAsync({
				Url = link,
				Method = "POST",
				Headers = { ["Content-Type"] = "application/json" },
				Body = job.body,
			})
		end)
		status = if requested
			then response.StatusCode
			else tonumber(string.match(tostring(response), "HTTP%s+(%d%d%d)"))
		const delay = if requested
			then rateLimitDelay(response, backoff)
			elseif status == 429 then backoff
			else nil
		if delay ~= nil then
			readyAt = math.max(readyAt, os.clock() + delay + RESET_MARGIN)
		end
		if requested and response.Success then
			return true
		end
		if status == 401 or status == 403 or status == 404 then
			disabledSecrets[secretName] = true
		end
		if status ~= nil and status ~= 429 and (status < 500 or status >= 600) then
			break
		end
		if status ~= 429 and attempt < ATTEMPTS then
			readyAt = math.max(readyAt, os.clock() + backoff)
		end
		backoff *= 2
	end

	const reason = if status ~= nil then `HTTP {status}` else "Roblox HTTP request failed"
	const disabled = if disabledSecrets[secretName] then " (disabled for this server)" else ""
	LogService:Warn("Failed to send a webhook message to {secret}: {reason}{disabled}", {
		secret = secretName,
		reason = reason,
		disabled = disabled,
	})
	return false
end

const function drainAsync(): ()
	while true do
		const job = table.remove(pending, 1)
		if job == nil then
			break
		end
		if coroutine.status(job.waiter) ~= "suspended" then
			continue
		end
		const success, sent = pcall(sendAsync, job)
		if not success then
			LogService:Warn(
				"Could not process a webhook message for {secret}.",
				{ secret = job.secretName }
			)
		end
		if coroutine.status(job.waiter) == "suspended" then
			task.defer(job.waiter, success and sent == true)
		end
	end
	draining = false
	warnedFull = false
end

function Webhook.postAsync(secretName: string, payload: { [string]: unknown }): boolean
	if disabledSecrets[secretName] then
		return false
	end
	if #pending >= MAX_PENDING then
		if not warnedFull then
			warnedFull = true
			LogService:Warn("The Discord webhook queue is full. New messages are being dropped.")
		end
		return false
	end

	const body = table.clone(payload)
	body.allowed_mentions = { parse = {} }
	const encoded, result = pcall(function()
		return HttpService:JSONEncode(body)
	end)
	if not encoded then
		LogService:Warn(
			"Could not encode the webhook payload for {secret}.",
			{ secret = secretName }
		)
		return false
	end
	table.insert(pending, { secretName = secretName, body = result, waiter = coroutine.running() })
	if not draining then
		draining = true
		task.defer(drainAsync)
	end
	return coroutine.yield()
end

return Webhook
