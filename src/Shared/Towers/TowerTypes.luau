export type DifficultyInfo = {
	name: string,
	rating: number,
	color: Color3,
	fancyFont: boolean,
	announceGlobally: boolean,
	announceAllJumpsGlobally: boolean,
	image: string?,
	emoji: string?,
}

export type EndingInfo = {
	name: string,
	difficulty: string,
	badgeId: number,
	preventTowerBadge: boolean,
	parentTower: string,
	winroomMarker: string,
}

export type TowerInfo = {
	name: string,
	difficulty: string,
	badgeId: number,
	towerPoints: number,
	allJumpsPoints: number?,
	ajBadgeId: number?,
	noBoosts: boolean?,
	folder: Instance,
	spawnLocation: BasePart,
	clientObjects: Instance?,
	endings: { [string]: EndingInfo },
	minimumTime: number,
	checkpoints: { BasePart },
	checkpointCount: number,
}

export type PlayerMode = "Normal" | "AllJumps" | "Practice"

export type PlayerInfo = {
	player: Player,
	gameTimer: number,
	lastRestart: number,
	currentTower: string,
	towerBansBoosts: boolean?,
	currentCheckpoint: number,
	towerTimer: number,
	mode: PlayerMode,
	currentTowerRush: string,
	currentTowerRushIndex: number,
	currentTowerRushSplitTime: number,
	touchEventBusy: boolean,
	isLoadingTower: boolean,
	awaitingReady: boolean,
	loadId: number,
	towerCharacter: Model?,
	debugItemUsed: boolean,
	boostItemUsed: boolean,
	boostItemNames: { [string]: string },
	modifiers: { string },
}

return nil
