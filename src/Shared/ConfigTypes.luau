const Elo = require("@Shared/Accounts/Elo")

export type Elo = Elo.Config

export type AdminRole = {
	name: string,
	userIds: { number }?,
	groupRank: number?,
}

export type Admin = {
	enabled: boolean,
	allowStudio: boolean,
	activationKeys: { Enum.KeyCode },
	groupId: number,
	roles: { AdminRole },
	permissions: { [string]: string },
	commands: { [string]: string },
	userIds: { number }?,
	maxTicketChange: number,
	maxTicketBalance: number,
	saveTimeout: number,
	consoleIcon: string?,
}

export type ChatTag = {
	text: string,
	color: Color3?,
	colors: { Color3 }?,
}

type ChatGroupTag = {
	groupId: number,
	roles: { [number]: string },
}

type ChatTags = {
	styles: { [string]: ChatTag },
	byUser: { [number]: string },

	byGroup: { ChatGroupTag },
}

type ChatMessages = {
	winMessage: string,
	allJumpsWinMessage: string,
	boostsUsedMessage: string,
	modifiersMessage: string?,
	channel: string,
	fontFace: string,
	fontSize: number,
	fancyFontFace: string,
	fancyFontSize: number,
}

type WebhookMessages = {
	enabled: boolean,
	normalMessage: string,
	allJumpsMessage: string,
	rushMessage: string,
	allJumpsRushMessage: string,
	boostsUsedMessage: string,
	modifiersMessage: string?,
	antiCheat: boolean,
}

export type RunEndReason =
	"died"
	| "restarted"
	| "exited"
	| "quit"
	| "practice"
	| "allJumps"
	| "normal"
	| "savedRun"

export type FarLevel = {
	word: string,
	at: number,
}

type FarActions = {
	died: string?,
	restarted: string?,
	exited: string?,
	quit: string?,
	practice: string?,
	allJumps: string?,
	normal: string?,
	savedRun: string?,
}

export type FarMessages = {
	chat: boolean,
	chatMessage: string,
	discord: boolean,
	webhook: string,
	discordMessage: string,
	actions: FarActions,
	allJumpsRuns: boolean,
	boostedRuns: boolean,
	sets: { [string]: { FarLevel } },
	byDifficulty: { [string]: string },
	byType: { [string]: string },
}

export type Chat = {
	tags: ChatTags,
	messages: ChatMessages,
	webhooks: WebhookMessages,
	antiCheatKickMessages: { string },
	farMessages: FarMessages?,
}

type LoadingMessages = {
	playerData: string,
	teleporting: string,
	teleportingTo: string,
	hub: string,
	tower: string?,
	clientObjects: string?,
	unloadClientObjects: string?,
	loadObby: string?,
	unloadObby: string?,
	loadLobby: string?,
	unloadLobby: string?,
}

type WinPrefixes = {
	globalPrefix: string,
	serverPrefix: string,
}

type RewardMessages = {
	towerTickets: string,
	gamePassTickets: string,
}

type PersonalBestMessages = {
	newBest: string,
	allJumps: string,
	hud: string,
}

export type LeaderboardMessages = {
	loading: string,
	failed: string,
	empty: string,
	noTimes: string,
	you: string,
	none: string,
	boardTitle: string,
	rushes: string,
}

type TeleportMessages = {
	failed: string,
	timedOut: string,
	requestFailed: string,
	dataStillLoading: string,
	unknownDestination: string,
	hubNotConfigured: string,
	areaLocked: string,
	cannotRejoin: string,
}

type DurationMessages = {
	week: string,
	weeks: string,
	day: string,
	days: string,
	hour: string,
	hours: string,
	minute: string,
	minutes: string,
	seconds: string,
}

type FriendMessages = {
	loading: string,
	nonePlaying: string,
	noneReachable: string,
	loadFailed: string,
	dataStillLoading: string,
	notJoinable: string,
	alreadyHere: string,
	couldNotJoin: string,
}

type CommandMessages = {
	notAuthorized: string,
	needsRole: string,
	muted: string,
	unmuted: string,
}

type ShopRotationMessages = {
	warning: string,
	refreshed: string,
}

type PersonalServerMessages = {
	notEnabled: string,
	passRequired: string,
	alreadyInside: string,
	creating: string,
	createFailed: string,
	codeCreateFailed: string,
	codeInvalid: string,
	codeJoinsClosed: string,
	codeExpired: string,
	alreadyInThatServer: string,
	destinationGone: string,
	lastServerGone: string,
	ownerLeftKick: string,
	notTheOwner: string,
	sharingAlreadyOn: string,
	sharingAlreadyOff: string,
	sharingEnableFailed: string,
	sharingEnabled: string,
	sharingDisableFailed: string,
	sharingDisabled: string,
	notTheOwnerCode: string,
	sharingRequiredForCode: string,
	codeRegenerateFailed: string,
	codeRegenerated: string,
	codeStillActive: string,
	codeRegenerateDisabledSharing: string,
	changeInProgress: string,
	changeTooSoon: string,
	changeFailed: string,
	leavingOnAreaChange: string,
	ownerLeft: string,
	ownerReturned: string,
}

type DataKickMessages = {
	legacyImportFailed: string,
	migrationFailed: string,
	versionAhead: string,
	schemaMismatch: string,
	rateLimited: string,
	loadFailed: string,
	sessionStolen: string,
	sessionInterrupted: string,
	sessionEnded: string,
	erasing: string,
}

type TowerMessages = {
	rushUnavailable: string,
	debugRun: string,
	exit: string,
	timerDetails: string?,
	restartHolding: string?,
	restartTapAgain: string?,
}

type AntiCheatMessages = {
	wrongTower: string,
	tooEarly: string,
	outOfOrder: string,
}

type LockMessages = {
	tower: string,
	completions: string,
	oneCompletion: string,
	difficulty: string,
	oneDifficulty: string,
	elo: string,
	badge: string,
	misconfigured: string,
}

type TeleportMenuMessages = {
	enter: string,
	locked: string,
	loading: string,
	personalServer: string,
	personalServerOn: string?,
	personalServerOff: string?,
	here: string,
	invalidCode: string,
}

type ShopMessages = {
	notEnough: string,
	purchased: string,
	alreadyOwned: string,
	unavailable: string,
	priceChanged: string,
	dataStillLoading: string,
	failed: string,
	tooSoon: string,
	promptFailed: string,
	free: string,
	owned: string,
	obtained: string,
	pending: string,
	robuxPrice: string,
	buy: string,
	purchase: string,
	passOwned: string,
	notForSale: string,
	description: string,
	rarity: string,
	type: string,
	types: { [ShopType]: string },
}

type CosmeticHintMessages = {
	tower: string,
	difficulty: string,
	towerCount: string,
	group: string,
	premium: string,
	gameplay: string,
}

type CosmeticMessages = {
	categoryOff: string,
	invalid: string,
	dataStillLoading: string,
	locked: string,
	failed: string,
	tooSoon: string,
	equipped: string,
	unequipped: string,
	statusEquipped: string?,
	statusOwned: string?,
	hints: CosmeticHintMessages,
}

type CompletionMessages = {
	loadingOwn: string,
	loading: string,
	noSuchPlayer: string,
	noData: string,
	failed: string,
	title: string,
	none: string,
	attempts: string,
	wins: string,
	allJumpsWins: string,
	bestWin: string,
	bestAllJumpsWin: string,
	timeSpent: string,
	ticketCooldown: string?,
	normal: string?,
	extended: string?,
}

export type DiscordPresenceMessages = {
	ringSelect: string,
	lobby: string,
	playing: string,
	rush: string,
	practice: string,
	allJumps: string,
	difficulty: string,
}

type SpectateMessages = {
	practice: string,
	allJumps: string,
	fps: string,
	fpsUnknown: string,
	spectator: string,
	spectators: string,
	modifiers: string?,
}

type CheckpointMessages = {
	placed: string,
	transparencyInvalid: string,
	numberInvalid: string,
	none: string,
}

export type ModifierMessages = {
	title: string,
	rushes: string,
	ticketsChip: string,
	eloChip: string,
	noBadge: string,
	legitOnly: string,
	noSave: string,
	doesntCount: string,
	summary: string,
	summaryTicketsOnly: string,
	summaryTickets: string,
	summaryElo: string,
	summaryNone: string,
	noModifiers: string,
	pickTower: string,
	started: string,
	notHere: string,
	notAllowedInMode: string,
	unknownModifier: string,
	busy: string,
	cooldown: string,
	unavailable: string,
	hud: string,
	runDoesntCount: string,
}

type LagFreeMessages = {
	placeholder: string,
	unknown: string,
	elsewhere: string,
	tooMany: string,
	failed: string,
	here: string,
	savedRunNotHere: string,
}

type SavedRunMessages = {
	note: string,
	slotName: string,
	autoSaveOff: string?,
	empty: string,
	info: string,
	checkpoint: string,
	checkpoints: string,
	rush: string,
	boosted: string,
	requiresAllJumps: string,
	requiresPass: string,
	lock: string,
	unlock: string,
	confirmLoad: string,
	confirmOverwrite: string,
	confirmDelete: string,
	saved: string,
	loaded: string,
	deleted: string,
	edited: string,
	teleporting: string,
	locked: string,
	slotLocked: string,
	cooldown: string,
	notAllJumps: string,
	noCheckpoint: string,
	emptySlot: string,
	unavailable: string,
	busy: string,
	missing: string,
	towerChanged: string?,
	autoSaveFull: string,
	modifiers: string?,
	notWithModifiers: string?,
	overwriteTitle: string?,
	autoSaveOverwrite: string?,
	overwriteYes: string?,
	overwriteNo: string?,
}

type TowerWarningMessages = {
	title: string,
	default: string,
	dontShowAgain: string,
	proceed: string,
	exit: string,
}

type ConfirmationMessage = {
	title: string,
	body: string,
	confirm: string,
}

type ConfirmationMessages = {
	restart: ConfirmationMessage,
	exit: ConfirmationMessage,
	rejoin: ConfirmationMessage,
	hub: ConfirmationMessage,
	modeOn: ConfirmationMessage,
	practiceOn: ConfirmationMessage?,
	modeOff: ConfirmationMessage,
	resetLayout: ConfirmationMessage?,
	cancel: string,
}

type SettingsMenuMessages = {
	waitingForKey: string,
	waitingForButton: string,
	loadingBehavior: string,
	trussFixOn: string?,
	music: string,
	noMusic: string,
	placeVersion: string,
	placeVersionOutdated: string,
	fps: string,
	fpsUnknown: string,
	ping: string?,
	performanceStats: { fps: string, ping: string, labels: string, none: string }?,
	unbound: string?,
	keybindShared: string?,
	spectatorCount: string?,
	fpsCapNotice: string?,
	fpsCapNoticeOff: string?,
	fpsCapSkipHint: string?,
	fpsCapSkippedHint: string?,
	controlHints: { [string]: string }?,
	resetKeyHint: string?,
	clearKeyHint: string?,
	madeWithAscent: string?,
}

type EditLayoutMessages = {
	undo: string,
	resetThis: string,
	cancel: string,
	save: string,
}

type ShutdownMessages = {
	scheduled: string,
	withReason: string,
}

type GiftMessages = {
	noRecipient: string,
	notYourself: string,
	notFound: string,
	alreadyOwns: string,
	tooSoon: string,
	alreadyPending: string,
	failed: string,
	unconfirmed: string,
	sent: string,
	cancelled: string,
	received: string,
	sending: string,
	someone: string,
	credit: string,
}

type RingSelectMessages = {
	tip: string,
	tips: { string },
	totalBeaten: string,
	play: string,
	locked: string,
	waiting: string,
	noAreas: string,
	requiresPass: string,
}

export type Messages = {
	loading: LoadingMessages,
	ringSelect: RingSelectMessages,
	dataKicks: DataKickMessages,
	wins: WinPrefixes,
	rewards: RewardMessages,
	personalBests: PersonalBestMessages?,
	leaderboards: LeaderboardMessages?,
	savedRuns: SavedRunMessages?,
	lagFree: LagFreeMessages?,
	modifiers: ModifierMessages?,
	towerWarning: TowerWarningMessages?,
	confirmations: ConfirmationMessages?,
	teleports: TeleportMessages,
	friends: FriendMessages,
	personalServers: PersonalServerMessages,
	durations: DurationMessages,
	allJumpsLeaderstat: string,
	towers: TowerMessages,
	antiCheat: AntiCheatMessages,
	locks: LockMessages,
	teleportMenu: TeleportMenuMessages,
	shop: ShopMessages,
	cosmetics: CosmeticMessages,
	completions: CompletionMessages,
	discordPresence: DiscordPresenceMessages?,
	spectate: SpectateMessages,
	checkpoints: CheckpointMessages,
	settingsMenu: SettingsMenuMessages,
	editLayout: EditLayoutMessages,
	shopRotation: ShopRotationMessages,
	gifts: GiftMessages,
	shutdown: ShutdownMessages,
	shutdownKick: string,
	kickedByAdmin: string,
	commands: CommandMessages,
}

export type Rarity = "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythic"
export type ShopCategory = "Items" | "Trails" | "Auras"
type ShopType = ShopCategory | "GamePass"
export type CosmeticCategory = "Trails" | "Auras"
export type CosmeticSlot = "Trail" | "Aura"

type TowerTickets = {
	multiplier: number?,
	allowRebeats: boolean?,
}

type Tickets = {
	cooldownDays: number,
	rewards: { [string]: number },
	perTower: { [string]: TowerTickets },
}

export type ShopItem = {
	name: string,
	description: string,
	price: number,
	category: ShopCategory,
	rarity: Rarity,
	icon: string?,
	featuredOnly: boolean?,
	template: string?,
}

type FeaturedShop = {
	enabled: boolean?,
	refreshMinutes: number,
	refreshWarning: number?,
	itemCount: number,
	discountPercent: number,
	categories: { ShopCategory },
}

type Shop = {
	featured: FeaturedShop,
	items: { [string]: ShopItem },
}

export type UnlockRule =
	{ type: "Tower", tower: string }
	| { type: "Difficulty", difficulty: string }
	| { type: "TowerCount", count: number }
	| { type: "Group", groupId: number, minRank: number? }
	| { type: "Premium" }

export type CosmeticItem = {
	name: string,
	rarity: Rarity,
	template: string?,
	hint: string?,
	unlocks: { UnlockRule },
	bodyPart: string?,
	attachmentName: string?,
	attachment0Name: string?,
	attachment1Name: string?,
	position0: Vector3?,
	position1: Vector3?,
}

type Cosmetics = { [CosmeticCategory]: { [string]: CosmeticItem } }

type EconomyToggles = {
	tickets: boolean,
	shop: boolean,
	cosmetics: boolean,
	cosmeticCategories: { [CosmeticCategory]: boolean },
}

export type Economy = {
	enabled: EconomyToggles,
	tickets: Tickets,
	shop: Shop,
	cosmetics: Cosmetics,
	rarityColors: { [string]: Color3 },
}

export type ToolGamePass = {
	id: number,
	kind: "Tool",
	tool: string,
	giftProductId: number?,
	disabled: boolean?,
}

type VipGamePass = {
	id: number,
	kind: "VIP",
	ticketMultiplier: number,
	trail: string,
	chatTag: string,
	tickets: number,
	giftProductId: number?,
	disabled: boolean?,
}

type PersonalServersGamePass = {
	id: number,
	kind: "PersonalServers",
	giftProductId: number?,
	disabled: boolean?,
}

type SaveSlotsGamePass = {
	id: number,
	kind: "SaveSlots",
	giftProductId: number?,
	disabled: boolean?,
}

export type GamePass = ToolGamePass | VipGamePass | PersonalServersGamePass | SaveSlotsGamePass
export type GamePasses = { [string]: GamePass }

type TeamNames = {
	start: string,
	winners: string,
}

type GameplayTimings = {
	touchDebounce: number,
	teleportCooldown: number,
	teleportTimeout: number,
	maximumQuickResetDelay: number,
	doubleTapRestartWindow: number?,
	shutdownWarnings: { number }?,
	shutdownNotice: number?,
}

export type Project = {
	configVersion: number,
	towerWord: string,
	towerWordPlural: string,
	currencyWord: string,
	currencyWordPlural: string,
	discordPresence: { enabled: boolean?, name: string? }?,
	teamNames: TeamNames,
	timings: GameplayTimings,
	emotes: { string },
	fpsCaps: { number },
	allJumpsEnabled: boolean,
	practiceEnabled: boolean,
	leaderboardsEnabled: boolean?,
	dataStoreKey: string,
	dataStoreKeyStudio: string,
	dataStoreStudioMode: "Mock" | "Live" | "NoSave",
	timerSyncInterval: number,
	checkpointInterval: number,
	restartCooldown: number,
	restartResetsTowerRush: boolean,
	winpadInterval: number,
	winpadsChangeColor: boolean,
	winpadsChangeMaterial: boolean,
	useDisplayName: boolean,
	teleportHeight: number,
	allJumpsMarkerSize: Vector3,
	hidePlayersNearDistance: number,
	checkpointsMissingWarning: boolean,
	noMinimumTimeWarning: boolean,
	r15Warning: boolean,
	uncataloguedTowerWarning: boolean,
	savedRuns: SavedRunsConfig?,
}

type ModifierEffect =
	"Spin"
	| "LowFieldOfView"
	| "Blur"
	| "Earthquake"
	| "TunnelVision"
	| "NoStopping"
	| "NoColors"
	| "FirstPerson"
	| "Darkness"
	| "CosmicClone"
	| "LowGravity"
	| "InvertedMovement"

export type ModifierSettings = {
	degreesPerSecond: number?,
	fieldOfView: number?,
	size: number?,
	everyMin: number?,
	everyMax: number?,
	lasts: number?,
	strength: number?,
	minSpeed: number?,
	grace: number?,
	stillFor: number?,
	damage: number?,
	every: number?,
	brightness: number?,
	contrast: number?,
	count: number?,
	delay: number?,
	reach: number?,
	hitCooldown: number?,
	color: Color3?,
	scale: number?,
}

export type Modifier = {
	key: string,
	name: string,
	description: string,
	effect: ModifierEffect?,
	settings: ModifierSettings?,
	tickets: number?,
	elo: number?,
	allJumps: boolean?,
	badges: boolean?,
	savedRuns: boolean?,
	counts: boolean?,
}

export type ModifierLimits = {
	min: number,
	max: number,
}

export type Modifiers = {
	enabled: boolean,
	tickets: ModifierLimits,
	elo: ModifierLimits,
	excludedTowers: { string }?,
	list: { Modifier },
}

export type SavedRunSlot = {
	allJumps: number?,
	gamePass: string?,
}

export type SavedRunsConfig = {
	enabled: boolean?,
	slots: { SavedRunSlot },
	autoSaveInterval: number,
	maxCheckpoints: number,
	cooldown: number,
	clearOnWin: boolean,
}

export type TowerLoadingBehavior = "Load All" | "Unload Towers" | "Unload All"
export type InvisiblePlayerMode = "Off" | "Not Friended" | "Everyone Else" | "Near" | "You"
export type HideCosmeticsMode = "Off" | "Everyone Else" | "Yours" | "All"
export type AudioVisualizerMode = "Off" | "Low" | "Medium" | "High" | "OMG Why" | "AAAAA"
export type MobileDPadMode = "Off" | "Mode 1" | "Mode 2"
export type RestartMode = "Hold" | "Double Tap" | "Off"

type Keybinds = {
	quickRestart: string,
	cornerFlipKeyboard: string,
	cornerFlipController: string,
	allJumpsPlace: string,
	allJumpsTeleport: string,
	allJumpsRemove: string,
	fpsIncrease: string,
	fpsDecrease: string,
	quickRestartController: string?,
	allJumpsPlaceController: string?,
	allJumpsTeleportController: string?,
	allJumpsRemoveController: string?,
	menu: string?,
	spectate: string?,
	checkpoints: string?,
	spectatePrevious: string?,
	spectateNext: string?,
	spectatePreviousController: string?,
	spectateNextController: string?,
	resetObjects: string?,
	emotes: { [string]: string },
}

type SettingsCategory = "Gameplay" | "Visual" | "Audio" | "Controls" | "Chat" | "Misc"

export type CustomToggle = {
	kind: "toggle",
	default: boolean,
	name: string?,
	category: SettingsCategory?,
	order: number?,
	frame: string?,
}

export type CustomNumber = {
	kind: "number",
	default: number,
	min: number,
	max: number,
	increment: number?,
	name: string?,
	category: SettingsCategory?,
	order: number?,
	frame: string?,
}

export type CustomChoice = {
	kind: "choice",
	default: string,
	options: { string },
	name: string?,
	category: SettingsCategory?,
	order: number?,
	frame: string?,
}

export type CustomKey = {
	kind: "key",
	default: string,
	name: string?,
	category: SettingsCategory?,
	order: number?,
	frame: string?,
}

export type CustomSetting = CustomToggle | CustomNumber | CustomChoice | CustomKey

export type CustomSettings = { [string]: CustomSetting }

export type CustomSettingValues = {
	toggles: { [string]: boolean },
	numbers: { [string]: number },
	choices: { [string]: string },
}

export type Settings = {
	restartMode: RestartMode,
	quickResetDelay: number,
	restartOnDeath: boolean,
	highFPSPhysicsFix: boolean,
	alignmentButtons: boolean,
	emoteButtons: boolean,
	towerLoadingBehavior: TowerLoadingBehavior,
	fpsDisplay: boolean,
	pingDisplay: boolean?,
	statsLabels: boolean?,
	hideTimer: boolean,
	hideUI: boolean,
	flipIndication: boolean,
	extendedCompletions: boolean,
	disableProgress: boolean,
	hideDisabledItems: boolean,
	invisiblePlayers: InvisiblePlayerMode,
	hideCosmetics: HideCosmeticsMode,
	keyDisplayLimit: number,
	hideBubbleChat: boolean,
	alignmentDot: boolean,
	transparentAccessories: boolean,
	audioVisualizer: AudioVisualizerMode,
	reduceMotion: boolean,
	confirmActions: boolean?,
	uiScale: number,
	mobileDPad: MobileDPadMode,
	musicVolume: number,
	musicVolumeSteps: { number }?,
	fpsCap: string,
	fpsCapSkipped: { string }?,
	showSpectatorCount: boolean,
	keyOverlay: boolean,
	winMessages: boolean,
	legitWinMessagesOnly: boolean,
	checkpointCamera: boolean,
	checkpointTransparency: number,
	checkpointButtons: boolean,
	checkpointLighting: boolean,
	checkpointBoosts: boolean,
	checkpointObjects: boolean,
	autoSaveRuns: boolean,
	autoSaveSlot: number,
	keybinds: Keybinds,
	custom: CustomSettingValues,
}

export type SettingKey =
	"restartMode"
	| "keyOverlay"
	| "quickResetDelay"
	| "restartOnDeath"
	| "highFPSPhysicsFix"
	| "alignmentButtons"
	| "emoteButtons"
	| "towerLoadingBehavior"
	| "fpsDisplay"
	| "pingDisplay"
	| "statsLabels"
	| "hideTimer"
	| "hideUI"
	| "flipIndication"
	| "extendedCompletions"
	| "disableProgress"
	| "hideDisabledItems"
	| "invisiblePlayers"
	| "hideCosmetics"
	| "keyDisplayLimit"
	| "hideBubbleChat"
	| "alignmentDot"
	| "transparentAccessories"
	| "audioVisualizer"
	| "reduceMotion"
	| "confirmActions"
	| "uiScale"
	| "mobileDPad"
	| "musicVolume"
	| "fpsCap"
	| "checkpointCamera"
	| "checkpointTransparency"
	| "checkpointButtons"
	| "checkpointLighting"
	| "checkpointBoosts"
	| "checkpointObjects"
	| "autoSaveRuns"
	| "autoSaveSlot"
	| "showSpectatorCount"
	| "fpsCapSkipped"
	| "winMessages"
	| "legitWinMessagesOnly"

export type KeybindAction =
	"quickRestart"
	| "cornerFlipKeyboard"
	| "cornerFlipController"
	| "allJumpsPlace"
	| "allJumpsTeleport"
	| "allJumpsRemove"
	| "fpsIncrease"
	| "fpsDecrease"
	| "quickRestartController"
	| "allJumpsPlaceController"
	| "allJumpsTeleportController"
	| "allJumpsRemoveController"
	| "menu"
	| "spectate"
	| "checkpoints"
	| "resetObjects"
	| "spectatePrevious"
	| "spectateNext"
	| "spectatePreviousController"
	| "spectateNextController"

export type Tower = {
	name: string,
	difficulty: number,
	area: string,
	badgeId: number?,
	ajBadgeId: number?,
	minimumTime: number?,
	towerPoints: number?,
	allJumpsPoints: number?,
	type: string?,
	noBoosts: boolean?,
	extended: boolean?,
	farMessages: string?,
	warning: (string | boolean)?,
}

export type TowerType = {
	name: string,
	ticketMultiplier: number?,
	noBoosts: boolean?,
}

export type TowerRush = {
	winroomMarker: string?,
	towers: { string },
	noBoosts: boolean?,
}

type Difficulty = {
	name: string,
	color: Color3,
	fancyFont: boolean?,
	announceGlobally: boolean?,
	announceAllJumpsGlobally: boolean?,
	image: string?,
	emoji: string?,
}

export type SubDifficulty = {
	upTo: number,
	name: string,
	color: Color3,
}

export type DifficultyCategory = {
	name: string,
	from: number,
	to: number,
	color: Color3,
	webhook: string?,
}

export type CreditsGroup = {
	title: string,
	people: { string | number },
}

export type Credits = {
	groups: { CreditsGroup },
	showAscent: boolean?,
}

export type GoalBadge = {
	id: number,
	towerCompletions: number?,
	difficulties: { [string]: number }?,
	requiredTowers: { string }?,
	completedAreas: { string }?,
	elo: number?,
	sessionMinutes: number?,
	allJumps: boolean?,
}

export type Towers = {
	types: { [string]: TowerType },
	defaultType: string,
	towers: { [string]: Tower },
	rushes: { [string]: TowerRush },
	goalBadges: { GoalBadge }?,
	firstRating: number?,
	difficulties: { Difficulty },
	subDifficulties: { SubDifficulty },
	categories: { DifficultyCategory },
}

type ButtonStyle = {
	backgroundColor: Color3,
	strokeColor: Color3,
}

type Timing = {
	loadingScreenFade: number,
	menuOpen: number,
	menuClose: number,
	settingsToggle: number?,
	notification: number,
	notificationFade: number,
	loadingDots: number?,
	hideUIFadeIn: number?,
	hideUIFadeOut: number?,
	hideUILinger: number?,
	hideUITapLinger: number?,
	fpsCapNotice: number?,
}

export type Visuals = {
	completions: {
		beaten: Color3,
		allJumpsBeaten: Color3,
		notBeaten: Color3,
		rainbowSpeed: number,
	},
	towerSigns: { beaten: Color3, allJumpsBeaten: Color3 },
	towerRush: { current: Color3, done: Color3, upcoming: Color3 },
	menu: {
		toggleOn: Color3?,
		toggleOff: Color3?,
		selected: Color3?,
		equipped: Color3?,
		shopText: Color3?,
	}?,
	shopBuyButton: { affordable: ButtonStyle, unaffordable: ButtonStyle }?,
	allJumpsMarker: {
		color: Color3,
		material: Enum.Material,
	},
	timing: Timing,
	audioVisualizerStrength: { [string]: number },
	flipIndication: { body: Color3, edges: Color3 }?,
	cosmeticPreview: { distance: number, height: number }?,
	screenScaling: boolean?,
	layoutEditor: {
		background: Color3,
		panel: Color3?,
		text: Color3?,
		guide: Color3,
		outline: Color3,
	}?,
}

type BadgeRequirement = {
	id: number,
	name: string?,
}

export type Requirements = {
	towerCompletions: number?,
	difficulties: { [string]: number }?,
	requiredTowers: { string }?,
	requiredBadges: { BadgeRequirement }?,
	elo: number?,
	scope: ("World" | "All")?,
}

export type TeleportArea = {
	id: string,
	name: string,
	placeId: number,
	emblem: string?,
	image: string?,
	requirements: Requirements?,
	disabled: boolean?,
	sub: boolean?,
	extended: boolean?,
}

export type TeleportWorld = {
	id: string,
	name: string,
	areas: { TeleportArea },
	disabled: boolean?,
}

type PersonalServers = {
	enabled: boolean?,
	codeLength: number,
	ownerLeaveGracePeriod: number,
	free: boolean?,
	lagFree: boolean?,
}

export type Worlds = {
	hubPlaceId: number,
	personalServers: PersonalServers,
	worlds: { TeleportWorld },
}

type RingSelectKeys = {
	worldBack: { string },
	worldForward: { string },
	areaBack: { string },
	areaForward: { string },
	selectMain: { string },
	selectSub: { string },
	play: { string },
}

export type RingSelect = {
	keys: RingSelectKeys,
	detailedProgress: boolean,
	progressMeter: ("Choice" | "Simple" | "Detailed")?,
	saveSettings: boolean?,
	beatenColor: Color3,
	notBeatenColor: Color3,
	hoverColor: Color3?,
	cameraFolder: string,
	cameraPartName: string,
	cameraTween: TweenInfo,
	worldFade: number,
	worldHold: number,
	scrollTween: TweenInfo,
	loadingScreen: RingSelectLoading,
}

type RingSelectLoading = {
	minimumTime: number,
	tipInterval: number,
}

return nil
