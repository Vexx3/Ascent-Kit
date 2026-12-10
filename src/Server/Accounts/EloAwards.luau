const LogService = game:GetService("LogService")

const AccountData = require("@Shared/Accounts/AccountData")
const Elo = require("@Shared/Accounts/Elo")
const EloProfile = require("@Shared/Accounts/EloProfile")
const ModifierRules = require("@Shared/Modifiers/ModifierRules")
const TowerTypes = require("@Shared/Towers/TowerTypes")

const Data = AccountData.Server

const EloAwards = {}

function EloAwards.recordCompletion(run: TowerTypes.PlayerInfo, towerId: string): boolean
	const modifiers = run.modifiers
	if
		(run.mode ~= "Normal" and run.mode ~= "AllJumps")
		or run.boostItemUsed
		or run.debugItemUsed
		or not ModifierRules.counts(modifiers)
		or Data.GetState(run.player) ~= "Ready"
	then
		return false
	end
	const weight = ModifierRules.eloWeight(modifiers)

	-- Read before the transaction opens: a finished run must never be credited
	-- against a profile that replaced the one it was run on.
	const player = run.player
	const isAllJumps = run.mode == "AllJumps"
	const mode: EloProfile.Mode = if isAllJumps then "AllJumps" else "Normal"
	if not EloProfile.canCredit(mode, run.currentTowerRush ~= "") then
		return false
	end

	local added = false
	const success, message = Data.Transaction(player, function()
		const data = Data.Get(player)
		const credits = if isAllJumps then data.eloAjTowers else data.eloTowers
		if weight >= 1 then
			added = credits.Add(towerId)
		end
		if #modifiers > 0 then
			const entry = data.eloModifierRuns.Child(EloProfile.modifierKey(mode, towerId))
			const kept = entry.Get()
			const keptWeight = if kept ~= nil
				then ModifierRules.eloWeight(ModifierRules.decode(kept))
				else 0
			if weight > keptWeight then
				entry.Set(ModifierRules.encode(modifiers))
				added = true
			end
		end
		if not added then
			return
		end

		data.elo.Set(
			EloProfile.calculate(
				data.eloTowers.Get(),
				data.eloAjTowers.Get(),
				data.eloModifierRuns.Get()
			).score
		)
	end)
	if not success then
		LogService:Warn("Could not save Elo credit for {player} on {tower}: {reason}", {
			player = player.Name,
			userId = player.UserId,
			tower = towerId,
			reason = tostring(message),
		})
	end
	return success and added
end

function EloAwards.get(player: Player): Elo.Score?
	if Data.GetState(player) ~= "Ready" then
		return nil
	end

	const data = Data.Get(player)
	return EloProfile.calculate(
		data.eloTowers.Get(),
		data.eloAjTowers.Get(),
		data.eloModifierRuns.Get()
	)
end

return EloAwards
