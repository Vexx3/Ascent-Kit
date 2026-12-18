const BadgeService = game:GetService("BadgeService")

const AccountData = require("@Shared/Accounts/AccountData")
const DataCommands = require("@Server/Commands/DataCommands")
const Difficulty = require("@Shared/Towers/Difficulty")

const Data = AccountData.Server

const BATCH = 10

type Catalogue = {
	towerByBadge: { [number]: string },
	allJumpsByBadge: { [number]: string },
	rushByBadge: { [number]: string },
	badgeIds: { number },
}

const function readCatalogue(): Catalogue
	const towerByBadge: { [number]: string } = {}
	const allJumpsByBadge: { [number]: string } = {}
	const rushByBadge: { [number]: string } = {}
	const seen: { [number]: boolean } = {}
	const badgeIds: { number } = {}

	const function add(badgeId: number?, into: { [number]: string }, acronym: string): ()
		if badgeId == nil or badgeId <= 0 then
			return
		end
		into[badgeId] = acronym
		if not seen[badgeId] then
			seen[badgeId] = true
			table.insert(badgeIds, badgeId)
		end
	end

	for acronym, tower in Difficulty.allTowers() do
		if Difficulty.isRush(acronym) then
			add(tower.badgeId, rushByBadge, acronym)
			continue
		end
		add(tower.badgeId, towerByBadge, acronym)
		add(tower.ajBadgeId, allJumpsByBadge, acronym)
	end

	return {
		towerByBadge = towerByBadge,
		allJumpsByBadge = allJumpsByBadge,
		rushByBadge = rushByBadge,
		badgeIds = badgeIds,
	}
end

const function ownedBadgesAsync(
	userId: number,
	badgeIds: { number }
): ({ [number]: boolean }?, string?)
	const owned: { [number]: boolean } = {}

	for start = 1, #badgeIds, BATCH do
		const batch: { number } = {}
		for index = start, math.min(start + BATCH - 1, #badgeIds) do
			table.insert(batch, badgeIds[index])
		end

		const ok, result = pcall(function()
			return BadgeService:GetUserBadgesAsync(userId, batch)
		end)
		if not ok then
			return nil, tostring(result)
		end
		for _, badge in result :: { { BadgeId: number } } do
			owned[badge.BadgeId] = true
		end
	end

	return owned, nil
end

const function run(_: unknown, player: Player): string
	const state = Data.GetState(player)
	if state ~= "Ready" then
		return `{player.Name}'s Scribe data is {state}.`
	end

	const catalogue = readCatalogue()
	if #catalogue.badgeIds == 0 then
		return "No tower in Config > Towers has a badge, so there is nothing to count. Badge IDs have to be "
			.. "in the config for this to work: a tower's own BadgeID attribute cannot be read from another "
			.. "place, and the point of recounting is to restore towers this server cannot see."
	end

	const owned, failure = ownedBadgesAsync(player.UserId, catalogue.badgeIds)
	if owned == nil then
		return `Could not read {player.Name}'s badges, so nothing was changed: {failure}`
	end

	const towers: { string } = {}
	const allJumps: { string } = {}
	const rushes: { string } = {}
	for badgeId in owned do
		const tower = catalogue.towerByBadge[badgeId]
		if tower ~= nil then
			table.insert(towers, tower)
		end
		const allJumpsTower = catalogue.allJumpsByBadge[badgeId]
		if allJumpsTower ~= nil then
			table.insert(allJumps, allJumpsTower)
		end
		const rush = catalogue.rushByBadge[badgeId]
		if rush ~= nil then
			table.insert(rushes, rush)
		end
	end

	const success, message = Data.Transaction(player, function()
		const accessor = Data.Get(player)
		accessor.completedTowers.Clear()
		accessor.completedAjTowers.Clear()
		accessor.completedTowerRushes.Clear()
		for _, acronym in towers do
			accessor.completedTowers.Add(acronym)
		end
		for _, acronym in allJumps do
			accessor.completedAjTowers.Add(acronym)
		end
		for _, acronym in rushes do
			accessor.completedTowerRushes.Add(acronym)
		end
	end)
	if not success then
		return `Could not rewrite {player.Name}'s completions, so nothing was changed: {tostring(
			message
		)}`
	end

	const saveNote = DataCommands.saveNoteAsync(player)

	return `Recounted {player.Name}: {#towers} tower{if #towers == 1 then "" else "s"}, {#allJumps} All Jumps `
		.. `and {#rushes} rush{if #rushes == 1 then "" else "es"}, from {#catalogue.badgeIds} badges checked. `
		.. `Best times and attempt counts are untouched.{saveNote}`
end

return run
