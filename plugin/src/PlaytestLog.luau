const LogService = game:GetService("LogService")
const RunService = game:GetService("RunService")

const PluginSettings = require("@Plugin/PluginSettings")

export type Entry = {
	text: string,
	level: string,
	count: number,
	stack: { string }?,
}

type Log = {
	role: string,
	at: number,
	entries: { Entry },
}

type LogEntry = {
	message: string,
	messageType: Enum.MessageType,
}

-- The first errors are usually the cause and the rest follow from them, so the
-- first of each kind is kept rather than the last.
const LEVEL_LIMIT = 40
const MESSAGE_LIMIT = 300
const STACK_LIMIT = 4
const SAVE_DELAY = 1

const PlaytestLog = {}

function PlaytestLog.start(): () -> ()
	const role = if RunService:IsServer() then "server" else "client"
	const startedAt = os.time()
	const log: Log = { role = role, at = startedAt, entries = {} }
	const byKind: { [string]: Entry? } = {}
	const perLevel: { [string]: number } = { error = 0, warning = 0 }
	local stackOf: Entry? = nil
	local scheduled = false

	const function save(): ()
		PluginSettings.setPlaytestLog(role, log)
	end

	const function schedule(): ()
		if scheduled then
			return
		end
		scheduled = true
		task.delay(SAVE_DELAY, function()
			scheduled = false
			save()
		end)
	end

	const function add(message: string, messageType: Enum.MessageType): ()
		-- Roblox prints an error's stack as info lines straight after it.
		if messageType == Enum.MessageType.MessageInfo then
			const entry = stackOf
			if entry ~= nil and string.sub(message, 1, 7) == "Script " then
				const stack = entry.stack or {}
				if #stack < STACK_LIMIT then
					table.insert(stack, message)
					entry.stack = stack
					schedule()
				end
			elseif message == "Stack End" then
				stackOf = nil
			end
			return
		end
		stackOf = nil

		const level = if messageType == Enum.MessageType.MessageError
			then "error"
			elseif messageType == Enum.MessageType.MessageWarning then "warning"
			else nil
		if level == nil then
			return
		end
		-- Messages that differ only by a number, such as asset IDs, are one problem.
		const kind = string.gsub(message, "%d+", "#")
		const existing = byKind[kind]
		if existing ~= nil then
			existing.count += 1
		elseif perLevel[level] < LEVEL_LIMIT then
			local text = string.gsub(message, "%s+", " ")
			if #text > MESSAGE_LIMIT then
				text = string.sub(text, 1, MESSAGE_LIMIT) .. "..."
			end
			const entry: Entry = { text = text, level = level, count = 1 }
			byKind[kind] = entry
			perLevel[level] += 1
			table.insert(log.entries, entry)
			if level == "error" then
				stackOf = entry
			end
		end
		schedule()
	end

	-- A playtest's history starts with the playtest, and holds what its scripts
	-- printed before the plugin loaded.
	for _, entry in LogService:GetLogHistory() :: { LogEntry } do
		add(entry.message, entry.messageType)
	end
	const connection = LogService.MessageOut:Connect(add)
	save()

	return function()
		connection:Disconnect()
		save()
	end
end

function PlaytestLog.last(role: string): Log?
	const saved = PluginSettings.playtestLog(role)
	if type(saved) ~= "table" then
		return nil
	end
	const log = saved :: { at: unknown, entries: unknown }
	if type(log.at) ~= "number" or type(log.entries) ~= "table" then
		return nil
	end
	return saved :: Log
end

return PlaytestLog
