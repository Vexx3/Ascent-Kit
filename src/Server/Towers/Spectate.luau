const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const Workspace = game:GetService("Workspace")

const BlinkServer = require("@ServerNetwork/BlinkServer")
const Cooldown = require("@Server/Cooldown")
const PlayerAttributes = require("@Shared/PlayerAttributes")

const REPORT_COOLDOWN = 0.75
const MAX_REPORTED_FPS = 10000
const MAX_SONG_POSITION = 86400
const TARGET_INTERVAL = 0.25
const reports = Cooldown.every(REPORT_COOLDOWN)
local started = false

const watching: { [Player]: Player? } = {}
const spectatorCounts: { [Player]: number? } = {}
const pendingTargets: { [Player]: Player? } = {}
const lastAppliedAt: { [Player]: number? } = {}

const Spectate = {}

const function reportStatus(player: Player, fps: number, song: Sound?, position: number): ()
	if player.Parent ~= Players or spectatorCounts[player] == nil or not reports.allow(player) then
		return
	end

	-- Client-reported presentation only, never gameplay authority. Blink
	-- guarantees the types, so what is left is a believable range, and NaN,
	-- which fails every comparison and so passes any range check.
	if
		math.isnan(fps)
		or fps < 0
		or fps > MAX_REPORTED_FPS
		or math.isnan(position)
		or position < 0
		or position > MAX_SONG_POSITION
	then
		return
	end
	local reportedSong: Sound? = nil
	if song ~= nil then
		const music = ReplicatedStorage:FindFirstChild("Background Music")
		const zones = if music ~= nil then music:FindFirstChild("BackgroundMusicZones") else nil
		const globalMusic = if music ~= nil
			then music:FindFirstChild("GlobalBackgroundMusic")
			else nil
		-- Only the kit's own music, so a client cannot point spectators at an
		-- arbitrary Sound in the place.
		if
			not (
				(zones ~= nil and song:IsDescendantOf(zones))
				or (globalMusic ~= nil and song:IsDescendantOf(globalMusic))
			)
		then
			return
		end
		reportedSong = song
	end

	PlayerAttributes.publishSpectate(
		player,
		fps,
		reportedSong,
		if song ~= nil then position else 0,
		Workspace:GetServerTimeNow()
	)
end

const function addSpectators(target: Player, change: number): ()
	const count = math.max((spectatorCounts[target] or 0) + change, 0)
	if count > 0 then
		spectatorCounts[target] = count
	else
		spectatorCounts[target] = nil
		PlayerAttributes.clearSpectate(target)
	end
	PlayerAttributes.publishSpectatorCount(target, count)
end

const function applyTarget(player: Player, target: Player?): ()
	const previous: Player? = watching[player]
	if previous == target then
		return
	end
	if previous ~= nil then
		addSpectators(previous, -1)
	end
	if target ~= nil then
		watching[player] = target
		addSpectators(target, 1)
	else
		watching[player] = nil
	end
end

const function applyPending(player: Player): ()
	const pending: Player? = pendingTargets[player]
	pendingTargets[player] = nil
	if pending == nil or player.Parent ~= Players then
		return
	end
	lastAppliedAt[player] = os.clock()
	applyTarget(player, if pending ~= player and pending.Parent == Players then pending else nil)
end

const function setTarget(player: Player, target: Player?): ()
	if player.Parent ~= Players then
		return
	end
	const waiting: Player? = pendingTargets[player]
	pendingTargets[player] = target or player
	if waiting ~= nil then
		return
	end
	const wait = TARGET_INTERVAL - (os.clock() - (lastAppliedAt[player] or 0))
	if wait <= 0 then
		applyPending(player)
	else
		task.delay(wait, applyPending, player)
	end
end

const function forget(player: Player): ()
	applyTarget(player, nil)
	pendingTargets[player] = nil
	lastAppliedAt[player] = nil
	for spectator, target in watching do
		if target == player then
			watching[spectator] = nil
		end
	end
	spectatorCounts[player] = nil
end

function Spectate.start(): ()
	if started then
		return
	end
	started = true
	BlinkServer.ReportSpectateStatus.On(reportStatus)
	BlinkServer.SetSpectateTarget.On(setTarget)
	Players.PlayerRemoving:Connect(forget)
end

return Spectate
