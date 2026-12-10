--[=[
	The saved profile as the kit reads it. Written out rather than derived from
	Template, since Scribe reads a SetOf back marked and an Enum as `string`:
	that is every `:: unknown ::` cast. A field added to Template goes here too.
]=]

const ConfigTypes = require("@Shared/ConfigTypes")
const CosmeticTypes = require("@Shared/Cosmetics/CosmeticTypes")

export type TowerStat = {
	attempts: number,
	wins: number,
	allJumpsWins: number,
	totalTimeSpent: number,
	bestWinTime: number,
	bestAjWinTime: number,
}

export type SavedRun = {
	name: string,
	tower: string,
	rushIndex: number,
	rushCount: number,
	time: number,
	checkpoints: number,
	boosted: boolean,
	locked: boolean,
	savedAt: number,
	runId: string,
	modifiers: string,
}

export type SavedCheckpoint = {
	character: CFrame,
	camera: CFrame,
	velocity: Vector3,
	spin: Vector3,
	state: string,
}

export type SavedRunState = {
	towerName: string,
	anchor: CFrame,
	base: Vector3,
	size: Vector3,
	layout: { Vector3 },
	towerCheckpoint: number,
	rushSplit: number,
	boostItemNames: { [string]: string },
	debug: boolean,
	checkpoints: { SavedCheckpoint },
	objects: string,
}

export type CompletionData = {
	completedTowers: { string },
	completedAjTowers: { string },
	towerStats: { [string]: TowerStat },
	completedTowerRushes: { string },
	towerRushStats: { [string]: TowerStat },
	elo: number,
}

export type PlayerData = {
	towers: number,
	allJumps: number,
	elo: number,
	eloHistoryImported: boolean,
	eloTowers: { string },
	eloAjTowers: { string },
	eloModifierRuns: { [string]: string },
	completedTowers: { string },
	completedAjTowers: { string },
	towerStats: { [string]: TowerStat },
	completedTowerRushes: { string },
	towerRushStats: { [string]: TowerStat },
	boardTimes: { [string]: number },
	settings: ConfigTypes.Settings,
	backpackSlots: { [string]: number },
	backpackFilters: {
		groups: { string },
		disabled: { string },
		excepted: { string },
	},
	uiLayout: {
		x: { [string]: number },
		y: { [string]: number },
		scale: { [string]: number },
	},
	custom: {
		numbers: { [string]: number },
		strings: { [string]: string },
		flags: { [string]: boolean },
	},
	savedRuns: { [number]: SavedRun },
	savedRunStates: { [number]: SavedRunState },
	tickets: number,
	claimedGamePassRewards: { string },
	ownedShopItems: { string },
	dismissedWarnings: { string },
	ownedCosmetics: CosmeticTypes.OwnedCosmetics,
	equippedCosmetics: CosmeticTypes.EquippedCosmetics,
}

return nil
