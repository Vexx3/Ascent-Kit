--[=[
	Every line of text the kit shows a player, in one place.

	Reword these to suit your game, or translate them. Anything in curly braces
	is filled in for you; the braces each message understands are named above
	it. Win announcements and chat tags are not here -- those live in Config >
	Chat, beside the webhook messages that mirror them.

	Notifications draw rich text, so <b> and <font> work in them, and a plain
	& has to be written &amp;.
]=]

const ConfigTypes = require("@Shared/ConfigTypes")

const Messages: ConfigTypes.Messages = {
	-- Every loading screen's line, in the tower places and the hub. Leave the
	-- dots off: they are animated on. playerData is the first thing anyone
	-- reads, so it is worth making it sound like you.
	loading = {
		playerData = "Loading data",
		-- A teleport names where it goes when the server knows: {Destination}
		-- is the Area's name, or the word below for the hub.
		teleporting = "Teleporting",
		teleportingTo = "Teleporting to {Destination}",
		hub = "the hub",
		-- {Tower} is the full name and {Acronym} is its short name.
		tower = "Loading {Tower}",
		clientObjects = "Loading client objects",
		unloadClientObjects = "Unloading client objects",
		loadObby = "Loading obby",
		unloadObby = "Unloading obby",
		loadLobby = "Loading lobby",
		unloadLobby = "Unloading lobby",
	},

	-- The ring select screen, in its own place. Only used if your game has one;
	-- see Config > RingSelect.
	ringSelect = {
		-- {Tip} is one of the tips below, a new one every few seconds.
		tip = "Tip: {Tip}",
		-- Picked at random, never the same one twice in a row. These name the
		-- keys the kit ships with, so change them if you change those.
		tips = {
			"Press Q and E to switch between Worlds.",
			"Use A and D, or the arrow keys, to pick a ring.",
			"Press W and S to switch between a ring and its subrealm.",
			"Press Enter to play the ring you have picked.",
			"Beating a tower in All Jumps still counts towards your progress.",
			"Hover over your progress to see it as a percentage.",
			"Turn off the Detailed Progress Meter in Settings for one bar instead of one per tower.",
			"A locked ring tells you exactly what you still need to open it.",
		},
		-- Beside the tick in the bottom corner. {Total} is every tower there is.
		totalBeaten = "{Beaten}",
		-- The Play button: ready, locked, still loading, and a World with
		-- nothing in it.
		play = "PLAY",
		locked = "Locked",
		waiting = "Loading data...",
		noAreas = "No Areas",
		-- The server list's create button for a player without the pass. {Label}
		-- is the button's own text.
		requiresPass = "{Label} (Requires Gamepass)",
	},

	-- What a player is told when their saved data cannot be used and they have
	-- to be removed. Each case is listed separately on purpose: "please rejoin"
	-- is good advice for a busy data service and bad advice for data this
	-- server is too old to read.
	dataKicks = {
		-- Their data from an older version of the kit could not be read, and
		-- starting them fresh would have thrown it away.
		legacyImportFailed = "We couldn't check your existing data, and we didn't want to start you from scratch. Please rejoin!",
		-- A migration step in Shared > Accounts > Migrations did not finish.
		migrationFailed = "We couldn't update your data to this version of the game. Please rejoin!",
		-- Their save is from a newer release than this server is running, which
		-- happens for a few minutes during a rolling update.
		versionAhead = "Your data is from a newer version of the game than this server. Please rejoin!",
		-- Their save does not fit Shared > Accounts > Template.
		schemaMismatch = "Your saved data doesn't match this version of the game. Please rejoin!",
		-- Roblox's data service is throttling. Usually over in seconds.
		rateLimited = "Roblox's data service is busy right now. Please rejoin in a moment!",
		-- The catch-all for a load that failed some other way.
		loadFailed = "We couldn't load your data. Please rejoin!",
		-- They joined a second server, which took the session with it. Kicking
		-- the older one is what stops two servers saving over each other.
		sessionStolen = "Your data was opened on another server, so this session ended. Please rejoin!",
		sessionInterrupted = "Your data session ended before it finished loading. Please rejoin!",
		-- The catch-all for a session that ended some other way.
		sessionEnded = "Your data session has ended. Please rejoin!",
		-- They joined while an administrator's `data-erase` was deleting their
		-- data on this server.
		erasing = "Your data is being reset. Please rejoin in a few minutes!",
	},

	-- The All Jumps column on the player list. Your game's word for a tower
	-- names the other one, from Config > Project.
	allJumpsLeaderstat = "All-jumps",

	-- Prefixes on a win announcement, saying how far the news travelled.
	wins = {
		globalPrefix = "[GLOBAL]:",
		serverPrefix = "[SERVER]:",
	},

	-- {Amount} is the number and {Currency} is the currency word from Config >
	-- Project, already singular or plural to match it. {Tower} is the tower's
	-- acronym in its difficulty colour, {TowerWord} is what your game calls a
	-- tower, {Cooldown} is how long until that tower pays out again, and
	-- {GamePass} is the pass's name.
	rewards = {
		towerTickets = "You received {Amount} {Currency} for beating {Tower}! More can be earned from this {TowerWord} after {Cooldown}.",
		gamePassTickets = "You received {Amount} {Currency} for owning {GamePass}!",
	},

	-- `newBest` is sent when a win beats the player's best time on a tower or
	-- rush, never for a first time or a slower one; set it to "" to send none.
	-- {Run} is the tower or rush in its difficulty colour, wrapped in
	-- `allJumps` for that mode's own best, {Time} is the new best and {Saved}
	-- how much faster it was. `hud` fills a BestTime label in TowerGUI, if the
	-- place has one, while the pointer is over the timer.
	personalBests = {
		newBest = "New personal best on {Run}: {Time}, {Saved} faster!",
		allJumps = "{Run} (All Jumps)",
		hud = "Best: {Time}",
	},

	-- The Leaderboards menu. boardTitle heads a fastest-times board: {Acronym}
	-- is the tower's short name and {Name} its full one. rushes heads the
	-- rushes not listed under any Area.
	leaderboards = {
		loading = "Loading...",
		failed = "This board could not be loaded. Try again in a moment.",
		empty = "Nobody is on this board yet.",
		noTimes = "No times yet. Be the first!",
		you = "You",
		none = "—",
		boardTitle = "{Name} ({Acronym})",
		rushes = "Rushes",
	},

	-- Shown when a player cannot be sent where they asked to go.
	teleports = {
		failed = "Teleport failed. Please try again.",
		timedOut = "Teleport timed out. Please try again.",
		requestFailed = "The teleport request failed. Please try again.",
		dataStillLoading = "Your player data is still loading. Please try again.",
		unknownDestination = "That destination is not configured.",
		hubNotConfigured = "Return to Hub is not configured in Config > Worlds.",
		-- Shown to a player who reached an Area they have not unlocked by a
		-- route other than the menu, just before they are sent to the hub.
		-- {Reason} is one of the lock messages below.
		areaLocked = "You haven't unlocked this area yet. {Reason}",
		-- Rejoin, pressed in a personal server this server cannot find the way
		-- back into.
		cannotRejoin = "You can't rejoin this server. Use its code to get back in.",
	},

	-- The friends playing, on the Teleport page's Servers tab. {Name} is the
	-- friend's display name.
	friends = {
		loading = "Looking for your friends...",
		nonePlaying = "No friends currently playing.",
		-- Some friends are in the game, but every one of them is somewhere this
		-- player has not unlocked yet.
		noneReachable = "No friends are in an area you have unlocked.",
		loadFailed = "Could not load your friends list. Please try again.",
		dataStillLoading = "Your player data is still loading. Please try again.",
		notJoinable = "That friend is no longer joinable.",
		alreadyHere = "You are already in that server.",
		-- Roblox does not say whether a server is a personal one, and the
		-- teleport opens a fresh public server rather than failing, so arrival is
		-- the only honest moment to say something.
		couldNotJoin = "Could not join {Name}. They may be in a personal or full server.",
	},

	-- Personal servers. {Code} is the join code.
	personalServers = {
		notEnabled = "Personal Servers is not enabled in Config > GamePasses.",
		passRequired = "The Personal Servers game pass is required to create a server.",
		alreadyInside = "You are already in your personal server.",
		creating = "Creating your personal server...",
		createFailed = "Could not create a personal server. Please try again.",
		codeCreateFailed = "Could not create a personal server code. Please try again.",
		codeInvalid = "That personal server code is invalid or expired.",
		codeJoinsClosed = "That personal server is not accepting code joins.",
		codeExpired = "That personal server code has expired.",
		alreadyInThatServer = "You are already in that personal server.",
		destinationGone = "That personal server destination is no longer configured.",
		lastServerGone = "Your last personal server has closed.",
		ownerLeftKick = "The personal server closed after its owner left.",
		notTheOwner = "Only the personal server owner can change sharing.",
		sharingAlreadyOn = "Personal server sharing is already enabled.",
		sharingAlreadyOff = "Personal server sharing is already disabled.",
		sharingEnableFailed = "Could not enable personal server sharing. Please try again.",
		sharingEnabled = "Personal server sharing enabled.",
		sharingDisableFailed = "Could not disable personal server sharing. Please try again.",
		sharingDisabled = "Personal server sharing disabled.",
		notTheOwnerCode = "Only the personal server owner can regenerate the code.",
		sharingRequiredForCode = "Enable personal server sharing first.",
		codeRegenerateFailed = "Could not regenerate the personal server code. Please try again.",
		codeRegenerated = "Personal server code regenerated.",
		codeStillActive = "Could not regenerate the personal server code. The current code is still active.",
		codeRegenerateDisabledSharing = "Could not regenerate the code, so personal server sharing was disabled.",
		changeInProgress = "A personal server change is already running.",
		changeTooSoon = "Please wait before changing the server again.",
		changeFailed = "The personal server change failed. Please try again.",
		-- Every Area is a separate published place and a reserved server exists in
		-- only one, so changing Area leaves the personal server behind.
		leavingOnAreaChange = "Heads up: changing area leaves your personal server.",
		-- To everyone else when the owner leaves. {Time} is how long is left,
		-- such as "10 minutes".
		ownerLeft = "The owner left. This personal server will close in {Time}.",
		-- And when they come back in time, which calls the closing off.
		ownerReturned = "The server owner has rejoined.",
	},

	-- Lag free personal servers, which keep only the towers their owner names.
	-- {Towers} is a list of acronyms, {Area} an Area's name, {Count} the most
	-- towers one server can name and {Tower} a saved run's tower.
	lagFree = {
		-- In the Teleport page's box, beside the Personal Server switch.
		placeholder = "Lag free: e.g. ToAST, ToEM",
		unknown = "No such tower: {Towers}.",
		elsewhere = "Not in {Area}: {Towers}.",
		tooMany = "Name at most {Count} towers.",
		failed = "Couldn't set up a lag free server. Please try again.",
		-- To everyone in a lag free server, as they arrive.
		here = "Lag free server: only {Towers}.",
		savedRunNotHere = "{Tower} isn't in this lag free server.",
	},

	-- How long something lasts, in the words a notification uses: a ticket
	-- cooldown, or how long a personal server has left. {Count} is the number.
	durations = {
		week = "a week",
		weeks = "{Count} weeks",
		day = "a day",
		days = "{Count} days",
		hour = "an hour",
		hours = "{Count} hours",
		minute = "a minute",
		minutes = "{Count} minutes",
		seconds = "{Count} seconds",
	},

	-- What a tower with a `warning` in Config > Towers shows as it loads.
	-- `default` is the words for `warning = true`. {TowerName} is filled in.
	towerWarning = {
		title = "Warning",
		default = "Certain content in this tower may be harmful for people prone to "
			.. "photosensitivity or auditory triggers (e.g. flashes of light, loud sounds). If "
			.. "you experience such issues or have a diagnosed medical condition (e.g. "
			.. "epilepsy), please proceed with caution or exit the tower.",
		dontShowAgain = "Don't show again for this tower",
		proceed = "Proceed",
		exit = "Exit Tower",
	},

	-- The questions the red menu buttons and the two tower modes ask. Take the group
	-- out and they act at once; a player can switch them off for themselves
	-- with Confirmations in Settings > Gameplay. {TowerWord} is from Config > Project, and
	-- {Mode} the mode button's own words.
	confirmations = {
		restart = {
			title = "Restart Run?",
			body = "You go back to the start, and the timer starts over.",
			confirm = "Restart",
		},
		exit = {
			title = "Exit {TowerWord}?",
			body = "Your run ends, and you go back to the lobby.",
			confirm = "Exit",
		},
		rejoin = {
			title = "Rejoin?",
			body = "You leave and join this server again. A run in progress ends.",
			confirm = "Rejoin",
		},
		hub = {
			title = "Go to the Hub?",
			body = "You leave this server for the hub. A run in progress ends.",
			confirm = "Go",
		},
		modeOn = {
			title = "Switch to {Mode}?",
			body = "Your run ends and starts over in {Mode}.",
			confirm = "Switch",
		},
		practiceOn = {
			title = "Switch to {Mode}?",
			body = "You keep your position and timer. This attempt can no longer earn a win.",
			confirm = "Switch",
		},
		modeOff = {
			title = "Leave {Mode}?",
			body = "Your run ends and starts over as a normal run.",
			confirm = "Leave",
		},
		-- Settings > Visual's Reset UI Layout.
		resetLayout = {
			title = "Reset UI Layout?",
			body = "Every button you moved or resized goes back to where it started.",
			confirm = "Reset",
		},
		cancel = "Cancel",
	},

	-- Things that go wrong on the way into a run, or at the end of one.
	towers = {
		-- Every tower in a rush has to be in the same published place, because the
		-- run never leaves the server it started in. The Output names them.
		rushUnavailable = "That tower rush isn't available here.",
		-- A run that used a Studio test tool from ServerStorage >
		-- StarterPackStudio skips the anti-cheat, so it earns nothing.
		debugRun = "That run used a Studio test tool, so it doesn't count.",
		-- The menu button that leaves a run. {TowerWord} is from Config > Project.
		exit = "Exit {TowerWord}",
		-- Shown when the player hovers over the tower acronym.
		timerDetails = "{Tower} - {Difficulty} ({Rating})",
		-- The restart prompt: while the key is held, and between a double tap's
		-- two presses.
		restartHolding = "Restarting",
		restartTapAgain = "Press again to restart",
	},

	-- Why the anti-cheat removed somebody, shown on their kick screen and in
	-- the anti-cheat log.
	antiCheat = {
		wrongTower = "Touched the winpad of a tower you're not in",
		tooEarly = "Completed the tower too early",
		outOfOrder = "Completed the tower out of order",
	},

	-- An Area's requirements, one line per rule. A card and a refusal show the
	-- first one not met; the hub lists them all, with the met ones in green
	-- and {Difficulty} in its own colour. {Tower} is an acronym, {TowerWord}
	-- what your game calls a tower (plural when {Required} is more than one),
	-- {Badge} a badge's name, and {Count} how many of the {Required} the player
	-- has so far.
	locks = {
		tower = "Beat {Tower} ({Count}/1)",
		completions = "Beat {Required} {TowerWord} ({Count}/{Required})",
		oneCompletion = "Beat 1 {TowerWord} ({Count}/1)",
		difficulty = "Beat {Required} {Difficulty}+ {TowerWord} ({Count}/{Required})",
		oneDifficulty = "Beat 1 {Difficulty}+ {TowerWord} ({Count}/1)",
		elo = "Reach {Required} Elo ({Count}/{Required})",
		badge = "Get the {Badge} badge ({Count}/1)",
		-- An Area whose requirements name a difficulty Config > Towers does not
		-- have. The Output says which when the server starts.
		misconfigured = "This area isn't open yet.",
	},

	-- The Teleport menu's buttons. {Length} is how long a code is.
	teleportMenu = {
		enter = "Enter",
		-- Empty, so a locked Area's button shows just its padlock. A word here
		-- is drawn over it unless you move `EnterButton > LockIcon` in Studio.
		locked = "",
		loading = "Loading data...",
		-- The switch under the Areas that sends Enter to a personal server
		-- instead. Without the On and Off lines it reads `personalServer` and
		-- shows which by its colour alone.
		personalServer = "Personal Server",
		personalServerOn = "Personal Server: ON",
		personalServerOff = "Personal Server: OFF",
		-- On a friend's row when they are in this same server.
		here = "Here",
		invalidCode = "Enter a valid {Length}-character personal server code.",
	},

	-- The ticket shop. {Currency} is the plural currency word from Config >
	-- Project, {Item} an item's name and {Price} a price.
	shop = {
		notEnough = "You do not have enough {Currency}.",
		purchased = "Purchased {Item}.",
		alreadyOwned = "You already own this item.",
		unavailable = "This item is not available right now.",
		-- The featured row rotated between pressing Buy and the purchase
		-- arriving, so the price is not the one they saw.
		priceChanged = "The shop just rotated and that price changed. Check it and try again.",
		dataStillLoading = "Your player data is still loading. Please try again.",
		failed = "Purchase failed. Please try again.",
		tooSoon = "Please wait a moment before trying again.",
		promptFailed = "Could not open the purchase prompt. Please try again.",
		-- An item's buy button: free, bought, free and already theirs, and
		-- waiting on the server.
		free = "Free",
		owned = "Purchased",
		obtained = "Obtained",
		pending = "...",
		-- Game passes, which are priced in Robux.
		robuxPrice = "R$ {Price}",
		buy = "Buy",
		purchase = "Purchase",
		passOwned = "Owned",
		notForSale = "Unavailable",
		-- The item panel. RichText is on, and what fills the braces is escaped.
		description = "Description: {Description}",
		rarity = "Rarity: {Rarity}",
		type = "Type: {Type}",
		types = {
			Items = "Item",
			Trails = "Trail",
			Auras = "Aura",
			GamePass = "Game Pass",
		},
	},

	-- Equipping a trail or an aura.
	cosmetics = {
		categoryOff = "That cosmetic category is turned off.",
		invalid = "That cosmetic doesn't exist.",
		dataStillLoading = "Your player data is still loading. Please try again.",
		locked = "You have not unlocked this cosmetic yet.",
		failed = "Could not equip that cosmetic. Please try again.",
		tooSoon = "Please wait a moment before trying again.",
		equipped = "Cosmetic equipped.",
		unequipped = "Cosmetic unequipped.",
		-- Under a card's name. A locked card shows a padlock there instead.
		statusEquipped = "Equipped",
		statusOwned = "Owned",
		-- How to unlock a locked one, for a cosmetic with no `hint` of its own.
		-- {Tower} is an acronym, {Difficulty} a difficulty and {Count} a number.
		hints = {
			tower = "Beat {Tower}.",
			difficulty = "Beat a {Difficulty} tower.",
			towerCount = "Beat {Count} towers.",
			group = "Join the game's Roblox group.",
			premium = "Have Roblox Premium.",
			gameplay = "Unlock this cosmetic through gameplay.",
		},
	},

	-- The Completions chart. {Name} is a username. In a tower's details, each
	-- label from `attempts` to `timeSpent` has its number or time beside it.
	completions = {
		loadingOwn = "Loading your Completions data...",
		loading = "Loading Completions data...",
		noSuchPlayer = 'Player "{Name}" does not exist',
		noData = "No Completions data found for {Name}",
		failed = "Could not load Completions. Please try again.",
		title = "{Name}'s Completions",
		-- In place of a best time, or a hardest tower, there is none of yet.
		none = "N/A",
		attempts = "Attempts",
		wins = "Normal Wins",
		allJumpsWins = "All Jumps Wins",
		bestWin = "Best Normal Time (Itemless)",
		bestAllJumpsWin = "Best All Jumps Time (Itemless)",
		timeSpent = "Time Spent",
		-- Shown in your own tower details while the tower won't pay tickets yet.
		ticketCooldown = "Ticket Cooldown",
		-- After each Area's count, as in "7/12 Normal (58.3%)". Extended is
		-- shown while the Extended Completions setting is on.
		normal = "Normal",
		extended = "Extended",
	},

	-- Discord activity. Each suffix starts with the space separating it from
	-- the tower name. Difficulty is included in the text when it has no icon.
	discordPresence = {
		ringSelect = "Ring Select",
		lobby = "Lobby",
		playing = "Playing {Tower}",
		rush = " [Tower Rush: {Index}/{Total}]",
		practice = " [Practice]",
		allJumps = " [All Jumps]",
		difficulty = " · {Difficulty}",
	},

	-- The spectate panel. {Fps} is the frame rate the watched player reports,
	-- and {Count} how many are watching them, whoever is reading included.
	spectate = {
		practice = "[Practice]",
		allJumps = "[All-jumping]",
		fps = "FPS: {Fps}",
		fpsUnknown = "FPS: --",
		spectator = "{Count} spectator",
		spectators = "{Count} spectators",
		-- Shown while the watched run has modifiers.
		modifiers = "[Modifiers]",
	},

	-- The All Jumps and Practice checkpoint panel. {Count} is how many
	-- checkpoints the player has placed.
	checkpoints = {
		placed = "Checkpoints Placed: {Count}",
		transparencyInvalid = "Enter a transparency from 0 to 1.",
		numberInvalid = "Enter a checkpoint number from 1 to {Count}.",
		none = "Place a checkpoint first.",
	},

	-- The Saved Runs menu and what it says back. {Slot} is a slot's number,
	-- {Name} its name, {Tower} the tower's acronym or the rush's key, in its
	-- difficulty colour in a slot's row, {Time} the run's time,
	-- {Checkpoints} the checkpoint or checkpoints line, {Index} and {Count}
	-- where in a rush it is, {Wins} the All Jumps wins a slot needs, {Pass} the
	-- pass it needs, and {Area} where a load is going.
	savedRuns = {
		-- A line above the slots. Empty shows nothing.
		note = "",
		slotName = "Slot {Slot}",
		-- The first choice in Auto Save, beside the slots to save into.
		autoSaveOff = "Off",
		empty = "Empty",
		info = "{Tower} - {Time} - {Checkpoints}",
		checkpoint = "{Count} checkpoint",
		checkpoints = "{Count} checkpoints",
		rush = "{Tower}, tower {Index} of {Count}",
		boosted = " (boosted)",
		requiresAllJumps = "Needs {Wins} All Jumps wins",
		requiresPass = "Needs the {Pass} pass",
		lock = "Lock",
		unlock = "Unlock",
		confirmLoad = "Load {Name}? Your run now ends, and you go to {Tower} at {Time}.",
		confirmOverwrite = "{Name} already holds a run. Save over it?",
		confirmDelete = "Delete {Name}? It can't be brought back.",
		saved = "Saved to slot {Slot}.",
		loaded = "Loaded {Name}.",
		deleted = "Deleted {Name}.",
		edited = "Slot {Slot} updated.",
		teleporting = "Taking you to {Area} to carry on.",
		locked = "You haven't unlocked that slot yet.",
		slotLocked = "{Name} is locked. Unlock it first.",
		cooldown = "Wait a moment before trying that again.",
		notAllJumps = "Runs are saved in All Jumps.",
		noCheckpoint = "Place a checkpoint first.",
		emptySlot = "That slot is empty.",
		unavailable = "Saved runs aren't available right now.",
		busy = "Wait for the tower to finish loading.",
		-- A run whose tower is gone, on its row and when loaded, and one whose
		-- tower was rebuilt so that none of its checkpoints can be reached.
		missing = "That run's tower isn't in this game any more.",
		towerChanged = "{Name}'s tower has changed too much since it was saved to carry on.",
		autoSaveFull = "Auto Save is paused: every slot holds a run.",
		-- Asked once a run when Auto Save has no free slot: whether to save over
		-- the slot the player picked. {Slot}, {Name}, {Tower} and {Time} are that
		-- slot's run.
		overwriteTitle = "Overwrite a saved run?",
		autoSaveOverwrite = 'Auto Save is about to overwrite Slot {Slot} ("{Name}"), which '
			.. "holds {Tower} ({Time}). Replace it with your current run? If you choose No, "
			.. "Auto Save stays off until you restart your run.",
		overwriteYes = "Yes",
		overwriteNo = "No",
		-- A run played with modifiers: added to its row, and why one can't be
		-- saved.
		modifiers = " - {Count} modifiers",
		notWithModifiers = "A run with {Name} can't be saved.",
	},

	-- The Modifiers menu and what it says back. {Multiplier} is a ticket
	-- multiplier, {Percent} an Elo change with its sign, {Tickets} and {Elo} a
	-- whole set's, {Tower} the tower or rush, {Count} how many modifiers,
	-- {Name} one modifier's name, and {List} several.
	modifiers = {
		-- The picked tower, above the modifiers: {Acronym} is its short name
		-- and {Name} its full one. rushes heads the rushes not listed under
		-- any Area.
		title = "{Name} ({Acronym})",
		rushes = "Rushes",
		-- The chips on a modifier's row.
		ticketsChip = "×{Multiplier} tickets",
		eloChip = "{Percent}% Elo",
		noBadge = "No badge",
		legitOnly = "Normal only",
		noSave = "Can't be saved",
		doesntCount = "Doesn't count",
		-- The line above Play. For the tower picked, what a win pays in
		-- {Count} {Currency} and what the tower counts for in Elo, each with
		-- the set's {Multiplier}; summary when it has neither to show.
		summaryTickets = "{Count} {Currency} (×{Multiplier})",
		summaryElo = "{Count} Elo (×{Multiplier})",
		summary = "Tickets ×{Tickets}, Elo ×{Elo}",
		-- summary, while Elo is off in Config > Elo.
		summaryTicketsOnly = "Tickets ×{Tickets}",
		summaryNone = "Pick at least one modifier to play.",
		pickTower = "Pick a tower first.",
		noModifiers = "Pick at least one modifier.",
		-- What starting a run says back.
		started = "{Tower} with {Count} modifiers.",
		notHere = "That tower isn't in this place.",
		notAllowedInMode = "{Name} is Normal only.",
		unknownModifier = "That modifier isn't in this game.",
		busy = "Wait for the tower to finish loading.",
		cooldown = "Wait a moment before trying that again.",
		unavailable = "Modifiers aren't available right now.",
		-- Under the timer while a run has modifiers.
		hud = "[Modifiers]",
		-- Winning a run with a modifier whose win doesn't count.
		runDoesntCount = "A win with {List} doesn't count.",
	},

	-- The settings menu. {TowerWord} is from Config > Project, {Song} is what
	-- is playing, and {Version} is the place version.
	settingsMenu = {
		-- A keybind row waiting for its new key or button.
		waitingForKey = "[Press a key / esc to cancel]",
		waitingForButton = "[Press a button / select to cancel]",
		-- A keybind with no key. And the toast when a key just chosen is also
		-- another row's, which keeps it: {Key} and {Action}. "" says nothing.
		unbound = "None",
		keybindShared = "{Key} also does {Action}.",
		loadingBehavior = "{TowerWord} Loading Behavior",
		-- Under the timer while the Truss Fix setting is on.
		trussFixOn = "Truss Fix ON",
		music = "Music: {Song}",
		noMusic = "N/A",
		placeVersion = "Place Version: {Version}",
		-- Once a newer version of the place is published. RichText is on.
		placeVersionOutdated = "Place Version: {Version} (<b>OUTDATED</b>)",
		-- The Performance Stats in the topbar, with its labels on: the
		-- frame rate, the frame rate before the first count, and the ping in
		-- milliseconds. With labels off it shows the bare numbers.
		fps = "FPS: {Fps}",
		fpsUnknown = "FPS: --",
		ping = "Ping: {Ping}MS",
		-- Performance Stats's ticks, and what it reads with none ticked.
		performanceStats = {
			fps = "FPS",
			ping = "Ping",
			labels = "Show Labels",
			none = "Off",
		},
		-- The count in the bottom left corner the Show Spectator Count setting
		-- turns on.
		spectatorCount = "Spectators: {Count}",
		-- Shown for a moment when the FPS keys change the cap.
		fpsCapNotice = "FPS Cap: {Cap} FPS",
		fpsCapNoticeOff = "FPS Cap: Off",
		-- On the FPS Cap setting's rate, which is clicked to make the FPS keys
		-- skip it, or use it again.
		fpsCapSkipHint = "Click to skip this rate with the FPS keys",
		fpsCapSkippedHint = "Skipped by the FPS keys. Click to use it again",
		-- What each Controls row does, shown while the pointer is over it, by the
		-- row's name. `emote` is every emote row. A row of your own can have one.
		controlHints = {
			Menu = "Opens and closes this menu.",
			Spectate = "Watches another player in this server.",
			QuickRestart = "Hold to start your run over.",
			CornerFlip = "In a flip part, carries you round the corner facing the other way.",
			Checkpoints = "Opens the checkpoint panel, in All Jumps and Practice.",
			Place = "Saves a checkpoint where you stand, in All Jumps and Practice.",
			Teleport = "Teleports you back to your last checkpoint.",
			Remove = "Deletes your last checkpoint.",
			ResetObjects = "Puts the tower's buttons and moving parts back as they started, in All Jumps and Practice.",
			SpectatePrevious = "While spectating, watches the player before.",
			SpectateNext = "While spectating, watches the next player.",
			FPSIncrease = "Raises your FPS cap to the next rate.",
			FPSDecrease = "Lowers your FPS cap to the next rate.",
			ResetKeybinds = "Puts every key back to the game's own.",
			emote = "Plays this emote.",
		},
		-- A row's Reset and Clear buttons. {Key} is the key Reset puts back.
		resetKeyHint = "Back to {Key}",
		clearKeyHint = "Leave it without a key",
		-- The last heading on the Credits page, while `showAscent` is on in
		-- Config > Credits.
		madeWithAscent = "Made with Ascent",
	},

	-- The buttons along the bottom of Edit UI Layout.
	editLayout = {
		undo = "Undo",
		-- Named for what it resets: plain "Reset" beside Cancel and Save reads
		-- as resetting everything, which is the button in Settings.
		resetThis = "Reset This",
		cancel = "Cancel",
		save = "Save",
	},

	-- The featured row in the shop changes on a fixed clock. {time} is filled
	-- in with how long is left, such as "30 seconds".
	shopRotation = {
		warning = "The shop's daily item rotation will be refreshed in {time}.",
		refreshed = "The shop's daily item rotation has refreshed!",
	},

	-- Gifting a game pass. {Name} is the other player's username and {Pass} the
	-- pass's key in Config > GamePasses.
	gifts = {
		noRecipient = "Type the username of who the gift is for.",
		notYourself = "You can't gift something to yourself.",
		notFound = "There is no player called {Name}.",
		alreadyOwns = "{Name} already has {Pass}.",
		tooSoon = "Wait a few seconds before sending another gift.",
		alreadyPending = "Your last {Pass} gift is still going through. Try again in a couple of minutes.",
		failed = "Couldn't send that gift. Try again in a moment.",
		unconfirmed = "We couldn't confirm your {Pass} gift went through, so don't send it again.",
		sent = "You gifted {Pass} to {Name}!",
		cancelled = "Gift cancelled. You can gift {Pass} again in a couple of minutes.",
		received = "{Name} gifted you {Pass}!",
		-- The send button while the gift is going through.
		sending = "Sending...",
		-- Stands in for {Name} when the sender's username cannot be looked up.
		someone = "Someone",
		credit = "{Pass} was already theirs, so your gift is saved. Gift it to someone else for free.",
	},

	-- Shown to everyone when the server is about to close, whatever is closing
	-- it: a Roblox restart, an admin, or a personal server whose owner left.
	-- {time} is how long is left, such as "5m 30s"; {message} is why.
	shutdown = {
		scheduled = "This server will be shutdown in {time}",
		withReason = "This server will be shutdown in {time} (Reason: {message})",
	},

	-- Shown to everyone still in the server when an administrator closes it.
	shutdownKick = "This server was shut down by an administrator.",

	-- Shown to a player removed with the `kick` command when whoever ran it
	-- gave no reason of their own.
	kickedByAdmin = "You were removed from this server by a moderator.",

	commands = {
		-- Answered by the console when somebody who is not an administrator
		-- runs a command. Both halves of the console say the same thing.
		notAuthorized = "You do not have permission to use the administrator console.",
		-- A staff member running a command above their role. {Role} is the
		-- lowest role that can.
		needsRole = "That command needs the {Role} role.",
		-- To a player muted or unmuted from the console.
		muted = "You have been muted.",
		unmuted = "You can chat again.",
	},
}

return Messages
