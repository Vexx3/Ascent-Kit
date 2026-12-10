const Players = game:GetService("Players")

const Areas = require("@Shared/Teleport/Areas")
const ConfigTypes = require("@Shared/ConfigTypes")
const Difficulty = require("@Shared/Towers/Difficulty")
const Formatting = require("@Shared/Formatting")
const MessagesConfig = require("@Config/Messages")
const PlayerAttributes = require("@Shared/PlayerAttributes")
const ProjectConfig = require("@Config/Project")
const TowersConfig = require("@Config/Towers")

const MAX_TEXT_BYTES = 128
const UPDATE_INTERVAL = 1.05
const WATCHED_ATTRIBUTES: { PlayerAttributes.Name } =
	{ "CurrentTower", "CurrentTowerRush", "CurrentTowerRushIndex", "RunMode" }

local started = false

const DiscordPresence = {}

const function fit(text: string, limit: number): string
	if #text <= limit then
		return text
	end
	const cut = utf8.offset(text, 0, limit + 1)
	return string.sub(text, 1, (cut or limit + 1) - 1)
end

const function areaName(fallback: string): string
	for _, area in Areas.list() do
		if area.placeId == game.PlaceId then
			return area.name
		end
	end
	return fallback
end

const function towerActivity(
	player: Player,
	location: string,
	messages: ConfigTypes.DiscordPresenceMessages
): (string, number?, string)
	const acronym = PlayerAttributes.currentTower(player)
	if acronym == nil then
		return location, nil, ""
	end
	const tower = Difficulty.getTower(acronym)
	const name = if tower ~= nil then tower.name else acronym
	const mode = PlayerAttributes.runMode(player)
	local suffix = if mode == "Practice"
		then messages.practice
		elseif mode == "AllJumps" then messages.allJumps
		else ""
	const rushId = PlayerAttributes.currentTowerRush(player)
	const rush = if rushId ~= nil then TowersConfig.rushes[rushId] else nil
	if rush ~= nil and #rush.towers > 0 then
		const index = math.clamp(PlayerAttributes.currentTowerRushIndex(player), 1, #rush.towers)
		suffix ..= Formatting.fill(messages.rush, {
			Index = tostring(index),
			Total = tostring(#rush.towers),
		})
	end

	local icon: number? = nil
	local difficulty = ""
	if tower ~= nil then
		const info = Difficulty.getInfo(Difficulty.getName(tower.difficulty))
		const image = info.image or ""
		const assetId = tonumber(
			string.match(image, "^rbxassetid://(%d+)$") or string.match(image, "^%d+$") or ""
		)
		if assetId ~= nil and math.isfinite(assetId) and assetId > 0 then
			icon = assetId
		end
		difficulty = Difficulty.getPlainText(tower.difficulty)
		if icon == nil then
			suffix ..= Formatting.fill(messages.difficulty, { Difficulty = fit(difficulty, 40) })
		end
	end
	suffix = fit(suffix, MAX_TEXT_BYTES)
	const playing = Formatting.fill(messages.playing, { Tower = name })
	return fit(playing, MAX_TEXT_BYTES - #suffix) .. suffix, icon, difficulty
end

function DiscordPresence.startAsync(place: "RingSelect" | "Area"): ()
	const config = ProjectConfig.discordPresence
	const messages = MessagesConfig.discordPresence
	if started or messages == nil or (config ~= nil and config.enabled == false) then
		return
	end
	started = true

	const loaded, rpc = pcall(function()
		return require("@Packages/bloxstraprpc")
	end)
	if not loaded then
		warn("Discord presence could not load BloxstrapRPC. Update the shared Packages.")
		return
	end

	const player = Players.LocalPlayer
	const location = fit(
		if place == "RingSelect" then messages.ringSelect else areaName(messages.lobby),
		MAX_TEXT_BYTES
	)
	const details =
		fit(if config ~= nil then config.name or "<reset>" else "<reset>", MAX_TEXT_BYTES)
	const joinedAt = os.time()
	local lastState: string? = nil
	local lastIcon: number? = nil
	local lastDifficulty = ""
	local nextUpdate = 0
	local pending = false

	const function publish(): ()
		local state = location
		local icon: number? = nil
		local difficulty = ""
		if place == "Area" then
			state, icon, difficulty = towerActivity(player, location, messages)
		end
		if state == lastState and icon == lastIcon and difficulty == lastDifficulty then
			return
		end
		lastState, lastIcon, lastDifficulty = state, icon, difficulty
		nextUpdate = os.clock() + UPDATE_INTERVAL
		rpc.SetRichPresence({
			details = details,
			state = state,
			timeStart = joinedAt,
			timeEnd = 0,
			largeImage = { hoverText = location },
			smallImage = if icon ~= nil
				then { assetId = icon, hoverText = fit(difficulty, MAX_TEXT_BYTES), clear = false }
				else { clear = true },
		})
	end

	publish()
	if place == "Area" then
		const function schedule(): ()
			if pending then
				return
			end
			pending = true
			task.delay(math.max(0, nextUpdate - os.clock()), function()
				pending = false
				publish()
			end)
		end
		for _, attribute in WATCHED_ATTRIBUTES do
			PlayerAttributes.changed(player, attribute):Connect(schedule)
		end
	end
end

return DiscordPresence
