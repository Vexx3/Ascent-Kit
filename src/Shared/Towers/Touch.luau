const LogService = game:GetService("LogService")

const PlayerCharacter = require("@Shared/Accounts/PlayerCharacter")
const ProjectConfig = require("@Config/Project")

const REACH = 8
-- A touch reported from further away is looked at once more after this long,
-- for a fast landing still catching up. Exploit tools report touches from
-- anywhere on the map, and those never catch up.
const CATCH_UP_SECONDS = 0.5

const Touch = {}

const function gap(hit: BasePart, part: BasePart): number
	const offset = part.CFrame:PointToObjectSpace(hit.Position)
	const half = part.Size / 2
	const nearest = Vector3.new(
		math.clamp(offset.X, -half.X, half.X),
		math.clamp(offset.Y, -half.Y, half.Y),
		math.clamp(offset.Z, -half.Z, half.Z)
	)
	return (offset - nearest).Magnitude - hit.Size.Magnitude / 2
end

-- A NaN position fails the comparison, so it is never in reach.
const function inReach(hit: BasePart, part: BasePart): boolean
	return gap(hit, part) <= REACH
end

const function stillTouching(player: Player, hit: BasePart, part: BasePart): boolean
	const character = player.Character
	return character ~= nil
		and hit:IsDescendantOf(character)
		and PlayerCharacter.isAlive(character)
		and inReach(hit, part)
end

function Touch.registerPlayerTouch(
	part: BasePart,
	onRequestTouch: (player: Player, part: BasePart) -> ()
): RBXScriptConnection
	const debounce: { [Player]: boolean? } = {}

	const function release(player: Player): ()
		task.delay(ProjectConfig.timings.touchDebounce, function()
			debounce[player] = nil
		end)
	end

	return part.Touched:Connect(function(hit)
		const player = PlayerCharacter.getPlayerFromPart(hit)
		if player == nil or not PlayerCharacter.isAlive(player.Character) then
			return
		end

		if debounce[player] == true then
			return
		end

		debounce[player] = true
		if not inReach(hit, part) then
			task.wait(CATCH_UP_SECONDS)
			if not stillTouching(player, hit, part) then
				release(player)
				return
			end
		end

		local reason = ""
		const success = xpcall(function()
			onRequestTouch(player, part)
		end, function(problem: unknown)
			reason = debug.traceback(tostring(problem), 2)
		end)

		release(player)
		if not success then
			LogService:Warn(
				"Touch handler failed for {player}: {reason}",
				{ player = player.Name, userId = player.UserId, reason = reason }
			)
		end
	end)
end

return Touch
