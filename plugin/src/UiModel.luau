const StarterGui = game:GetService("StarterGui")

const UiModel = {}

export type Cost = "stops" | "errors" | "menu" | "breaks"

type Requirement = {
	name: string,
	class: string,
	deep: boolean?,
	cost: Cost,
	why: string,
	loose: boolean?,
	children: { Requirement }?,
}

type Screen = {
	name: string,
	cost: Cost,
	why: string,
	children: { Requirement },
}

type Missing = {
	screen: string,
	path: string,
	requirement: Requirement,
	wrongClass: string?,
}

const function need(
	name: string,
	class: string,
	cost: Cost,
	why: string,
	children: { Requirement }?
): Requirement
	return { name = name, class = class, cost = cost, why = why, children = children }
end

const function nested(
	name: string,
	class: string,
	cost: Cost,
	why: string,
	children: { Requirement }?
): Requirement
	return { name = name, class = class, deep = true, cost = cost, why = why, children = children }
end

const function loosen(requirement: Requirement): Requirement
	requirement.loose = true
	const children = requirement.children
	if children ~= nil then
		for _, child in children do
			loosen(child)
		end
	end
	return requirement
end

const function label(name: string, cost: Cost, why: string): Requirement
	return need(name, "TextLabel", cost, why)
end

const function button(name: string, cost: Cost, why: string): Requirement
	return need(name, "GuiButton", cost, why)
end

const function frame(name: string, cost: Cost, why: string, children: { Requirement }?): Requirement
	return need(name, "Frame", cost, why, children)
end

const function image(name: string, cost: Cost, why: string): Requirement
	return need(name, "ImageLabel", cost, why)
end

const function statRow(name: string, what: string): Requirement
	return nested(name, "Frame", "menu", what, {
		label("Label", "menu", "What the number is."),
		label("Value", "menu", "The number or time."),
	})
end

const function progressBar(name: string, what: string): Requirement
	return frame(name, "menu", what, {
		frame("Fill", "menu", "The filled part of the bar."),
		label("ProgressLabel", "menu", "The percentage written on the bar."),
	})
end

const function completionsMenu(): Requirement
	const menu = loosen(frame("CompletionsMenu", "breaks", "The Completions chart.", {
		frame("NotificationFrame", "menu", "Where the chart says a name could not be found.", {
			label("InfoLabel", "menu", "What went wrong."),
			button("CloseButton", "menu", "Dismisses it."),
		}),
		frame("DetailsScrim", "menu", "Shades the chart while a tower's record is open.", {
			need(
				"DetailsFrame",
				"ScrollingFrame",
				"menu",
				"One tower's record, opened by clicking it.",
				{
					nested("NameLabel", "TextLabel", "menu", "The tower's name."),
					nested("DifficultyLabel", "TextLabel", "menu", "Its rating."),
					nested("Close", "GuiButton", "menu", "Closes the record."),
					statRow("Attempts", "How many times it was entered."),
					statRow("TimeSpent", "How long was spent in it."),
					statRow("Wins", "How many times it was beaten."),
					statRow("BestWin", "The best time."),
					statRow("AllJumpsWins", "How many times it was beaten in All Jumps."),
					statRow("BestAllJumpsWin", "The best All Jumps time."),
					nested(
						"TicketCooldown",
						"Frame",
						"breaks",
						"Optional. How long until the tower pays tickets again, shown only while it waits.",
						{
							label("Label", "breaks", "What the time is."),
							label("Value", "breaks", "The time left."),
						}
					),
				}
			),
		}),
		label("DifficultyHover", "menu", "The tooltip shown over a tower."),
		frame("Header", "menu", "Whose chart this is, and how it is sorted.", {
			label("PlayerName", "menu", "Their name."),
			image("PlayerAvatar", "menu", "Their avatar."),
			nested("AreaButton", "GuiButton", "menu", "Sorts by Area."),
			nested("DifficultyButton", "GuiButton", "menu", "Sorts by difficulty."),
			nested("UsernameBox", "TextBox", "menu", "Whose chart to show instead."),
			nested("LookupButton", "GuiButton", "menu", "Shows that player's chart."),
		}),
		frame("Stats", "menu", "How they are doing, a box apiece.", {
			frame("EloStat", "menu", "Their Elo.", {
				label("PlayerElo", "menu", "The number."),
			}),
			frame("ProgressStat", "menu", "How much of the whole game is done.", {
				progressBar("TotalNormalProgressBar", "The bar."),
			}),
			frame("HardestStat", "menu", "Their hardest tower.", {
				label("PlayerHardest", "menu", "The tower."),
			}),
			frame("PlaytimeStat", "breaks", "Optional. How long they have spent in towers.", {
				label("PlayerPlaytime", "breaks", "The time."),
			}),
		}),
		frame("PlacesContainer", "menu", "Holds one block per Area.", {
			frame(
				"PlaceTemplate",
				"menu",
				"Copied once per Area. Left in place and hidden, never deleted.",
				{
					frame("List", "menu", "Holds that Area's towers.", {
						need("TowerTemplate", "GuiButton", "menu", "Copied once per tower.", {
							label("TowerName", "menu", "The tower's acronym."),
							image("Emblem", "menu", "Its difficulty emblem."),
						}),
					}),
					frame("PlaceInfo", "menu", "The Area's own heading.", {
						label("PlaceName", "menu", "The Area's name."),
						image("Icon", "menu", "Its emblem."),
						image("Icon2", "menu", "Its emblem again, for the two-icon layout."),
					}),
					progressBar("NormalProgressBar", "How much of this Area is done."),
				}
			),
		}),
	}))
	menu.loose = nil
	return menu
end

const function teleportMenu(): Requirement
	return frame("TeleportMenu", "breaks", "The teleport menu.", {
		need("OptionsHolder", "ScrollingFrame", "menu", "The row of World tabs along the top.", {
			button(
				"World1Button",
				"menu",
				"Copied once per World, whatever your first World is called."
			),
			button("Servers", "menu", "Opens the Servers tab."),
		}),
		need(
			"World1Menu",
			"ScrollingFrame",
			"menu",
			"Copied once per World, and holds that World's Areas.",
			{
				need("Place", "ImageLabel", "menu", "One Area's card, copied once per Area.", {
					label("PlaceName", "menu", "The Area's name."),
					button("EnterButton", "menu", "Goes there."),
				}),
			}
		),
		nested(
			"PersonalServerToggle",
			"GuiButton",
			"menu",
			"Switches Enter to a personal server. Hidden when the game offers none."
		),
		nested(
			"LagFreeBox",
			"TextBox",
			"breaks",
			"Optional. The towers a lag free personal server keeps, shown with the switch.",
			{
				need("Preview", "TextLabel", "breaks", "Draws them in colour over the box."),
			}
		),
		need(
			"ServersMenu",
			"ScrollingFrame",
			"menu",
			"The Servers tab: joining by code, the owner's server, and friends playing.",
			{
				nested("InputCode", "TextBox", "menu", "Where a code is typed."),
				nested("JoinCode", "GuiButton", "menu", "Joins the typed code."),
				nested(
					"YourServer",
					"GuiObject",
					"breaks",
					"Optional. The owner's controls, shown only to them in their own server.",
					{
						frame("ToggleServerCode", "breaks", "Shares the server's code.", {
							nested("ToggleButton", "TextButton", "breaks", "The switch."),
						}),
						frame("ServerCodeFrame", "breaks", "The code, while it is shared.", {
							nested("CodeBox", "TextBox", "breaks", "Shows the code."),
							nested("RegenButton", "TextButton", "breaks", "Replaces it."),
						}),
					}
				),
				nested("Friends", "GuiObject", "menu", "Holds the friends playing.", {
					need(
						"Friend",
						"ImageLabel",
						"menu",
						"One friend's row, copied once per friend.",
						{
							image("PlayerThumb", "menu", "Their avatar."),
							label("PlayerInfo", "menu", "Their name and where they are."),
							button("EnterButton", "menu", "Joins them."),
						}
					),
				}),
				nested("InfoLabel", "TextLabel", "menu", "Says when there is nobody to join."),
			}
		),
	})
end

const function checkpointPanel(): Requirement
	return nested("AJSettings", "GuiObject", "breaks", "Optional. The checkpoint panel.", {
		nested("CheckpointPlaced", "TextLabel", "menu", "How many checkpoints are placed."),
		nested("CPLoadCam", "Instance", "menu", "Whether a checkpoint turns the camera back.", {
			need("ToggleButton", "TextButton", "menu", "The switch."),
		}),
		nested("CPTransparency", "Instance", "menu", "How see-through the markers are.", {
			need("InputBox", "TextBox", "menu", "Where the number is typed."),
			button("Button", "menu", "Applies it."),
		}),
		nested("TPCheckpoint", "Instance", "menu", "Teleports to a checkpoint by number.", {
			need("InputBox", "TextBox", "menu", "Where the number is typed."),
			button("Button", "menu", "Teleports there."),
		}),
		nested(
			"CPLoadButtons",
			"Instance",
			"breaks",
			"Optional. Whether a checkpoint puts buttons back.",
			{
				need("ToggleButton", "TextButton", "breaks", "The switch."),
			}
		),
		nested(
			"CPLoadLighting",
			"Instance",
			"breaks",
			"Optional. Whether a checkpoint puts lighting back.",
			{
				need("ToggleButton", "TextButton", "breaks", "The switch."),
			}
		),
		nested(
			"CPLoadBoosts",
			"Instance",
			"breaks",
			"Optional. Whether a checkpoint puts boosts back.",
			{
				need("ToggleButton", "TextButton", "breaks", "The switch."),
			}
		),
		nested(
			"CPLoadObjects",
			"Instance",
			"breaks",
			"Optional. Whether a checkpoint puts keys, morphers and pushboxes back.",
			{
				need("ToggleButton", "TextButton", "breaks", "The switch."),
			}
		),
	})
end

const function spectateFrame(): Requirement
	return nested(
		"SpectateFrame",
		"Frame",
		"menu",
		"The spectate panel. Its parts may sit anywhere in it.",
		{
			nested("DisplayName", "TextLabel", "menu", "Their display name."),
			nested("Username", "TextLabel", "menu", "Their username."),
			nested("BoostUsed", "TextLabel", "menu", "What boosts they have used."),
			nested("PlayerFPS", "TextLabel", "breaks", "Optional. Their frame rate."),
			nested(
				"SpectatorCount",
				"TextLabel",
				"breaks",
				"Optional. How many are watching them."
			),
			nested("CurrentTower", "TextLabel", "menu", "The tower they are in."),
			nested("TowerTimer", "TextLabel", "menu", "How long they have been in it."),
			nested("TRProgress", "TextLabel", "menu", "How far through a rush they are."),
			nested("Mode", "TextLabel", "menu", "Practice or All Jumps."),
			nested("HealthBar", "Instance", "menu", "Their health.", {
				nested("Fill", "GuiObject", "menu", "The filled part of it."),
			}),
			nested("Modifiers", "TextLabel", "breaks", "Optional. The run's modifiers."),
			nested(
				"RunRow",
				"GuiObject",
				"breaks",
				"Optional. Groups the rush, tower, timer and health readouts."
			),
			nested("Next", "GuiButton", "menu", "Watches the next player."),
			nested("Previous", "GuiButton", "menu", "Watches the previous one."),
		}
	)
end

function UiModel.screens(): { Screen }
	return {
		{
			name = "TowerGUI",
			cost = "stops",
			why = "The heads-up display, and the first thing the client asks for.",
			children = {
				need("PlayerScale", "UIScale", "breaks", "Sizes the HUD to the UI Scale setting."),
				need(
					"TimerPanel",
					"GuiButton",
					"breaks",
					"The timer's box, a button: clicking it hides the timer.",
					{
						label("Timer", "breaks", "How long you have been in it."),
					}
				),
				nested(
					"TowerAcronym",
					"TextLabel",
					"breaks",
					"Which tower you are in. Pointing at it shows the full name."
				),
				nested(
					"RestartPrompt",
					"GuiObject",
					"breaks",
					"The hold-to-restart prompt, its Fill as wide as the hold is far along.",
					{
						need("Fill", "GuiObject", "breaks", "Fills as restart is held."),
					}
				),
				nested(
					"NoticeLabel",
					"TextLabel",
					"breaks",
					"Optional. A line shown for a moment, such as the FPS keys' new cap."
				),
				nested(
					"TowerRushProgress",
					"TextButton",
					"breaks",
					"How far through a rush you are. Clicking it opens RushPanel."
				),
				nested(
					"RushPanel",
					"GuiObject",
					"breaks",
					"The rush's towers, opened from TowerRushProgress, with a CloseButton.",
					{
						nested("TowerRushName", "TextLabel", "breaks", "Which rush you are in."),
						nested("CloseButton", "GuiButton", "breaks", "Closes the panel."),
					}
				),
				nested("BoostsUsed", "GuiObject", "breaks", "What boosts you have used."),
				nested("PracticeMode", "TextLabel", "breaks", "That Practice is on."),
				nested("AJMode", "TextLabel", "breaks", "That All Jumps is on."),
				nested(
					"ModifiersLabel",
					"TextLabel",
					"breaks",
					"Optional. The modifiers the run is played with."
				),
				nested(
					"CurrentStatus",
					"Frame",
					"breaks",
					"Holds the tower acronym and hover details."
				),
				nested(
					"HighFPSFixHint",
					"GuiObject",
					"breaks",
					"Optional. Says the High FPS Physics Fix is on; Hide UI never fades it."
				),
				nested(
					"TRProgressList",
					"ScrollingFrame",
					"breaks",
					"The list of towers in a rush.",
					{
						label("TowerName", "breaks", "Copied once per tower in the rush."),
					}
				),
				nested("BoostList", "ScrollingFrame", "breaks", "The list of boosts used.", {
					label("ItemName", "breaks", "Copied once per boost."),
				}),
				nested(
					"LoadingScreen",
					"GuiObject",
					"breaks",
					"Covers the screen while data loads and during a teleport. A Frame or a CanvasGroup.",
					{
						label(
							"LoadingLabel",
							"breaks",
							"What is loading, with dots that count up."
						),
					}
				),
			},
		},
		{
			name = "HUD",
			cost = "errors",
			why = "The buttons and panels on screen while playing, under the menu.",
			children = {
				need("PlayerScale", "UIScale", "breaks", "Sizes the HUD to the UI Scale setting."),
				frame("ButtonsHolder", "errors", "The buttons on screen while playing.", {
					button("MenuButton", "breaks", "Opens the menu."),
					button("SpectateButton", "breaks", "Optional. Opens spectate."),
					button("AJMenuButton", "breaks", "Optional. Opens the checkpoint panel."),
				}),
				button("RestartButton", "breaks", "Optional. Held on a phone to restart."),
				need(
					"SpectatorsLabel",
					"TextLabel",
					"breaks",
					"Optional. The Show Spectator Count setting's count."
				),
				need(
					"KeyOverlay",
					"GuiObject",
					"breaks",
					"Optional. The Keyboard Overlay setting's keys and mouse, each part named for what it shows."
				),
				spectateFrame(),
				checkpointPanel(),
				need(
					"TunnelVision",
					"GuiObject",
					"breaks",
					"Optional. The Tunnel Vision modifier's view, cloned while it runs."
				),
				need(
					"EditLayoutBar",
					"GuiObject",
					"breaks",
					"Edit UI Layout's buttons, cloned while it is open. Without it, it does not open.",
					{
						nested("UndoButton", "GuiButton", "breaks", "Takes back the last move."),
						nested(
							"ResetButton",
							"GuiButton",
							"breaks",
							"Puts the picked control back."
						),
						nested("CancelButton", "GuiButton", "breaks", "Leaves without saving."),
						nested("SaveButton", "GuiButton", "breaks", "Saves the layout."),
					}
				),
				need(
					"EditLayoutParts",
					"Folder",
					"breaks",
					"Edit UI Layout's shade, snap guides, grip and outline, cloned while it is open. "
						.. "Without them, it does not open.",
					{
						nested("Scrim", "Frame", "breaks", "The shade over the screen."),
						nested("GuideX", "Frame", "breaks", "The upright snap line."),
						nested("GuideY", "Frame", "breaks", "The level snap line."),
						nested("Grip", "Frame", "breaks", "The resize handle, with a Ring inside."),
						nested("Outline", "UIStroke", "breaks", "The outline round each control."),
					}
				),
			},
		},
		{
			name = "MainMenu",
			cost = "errors",
			why = "Every menu in the game.",
			children = {
				need("PlayerScale", "UIScale", "breaks", "Sizes the menu to the UI Scale setting."),
				need(
					"PromptDialog",
					"GuiObject",
					"breaks",
					"Optional. Auto Save's overwrite question and a tower's warning. Without it, neither is asked.",
					{
						nested("Title", "TextLabel", "breaks", "The question's heading."),
						nested("Body", "TextLabel", "breaks", "What it asks."),
						nested("Confirm", "GuiButton", "breaks", "Yes, or Proceed."),
						nested("Cancel", "GuiButton", "breaks", "No, or Exit Tower."),
					}
				),
				frame("Main", "errors", "The menu itself.", {
					nested(
						"RejoinButton",
						"GuiButton",
						"breaks",
						"Optional. Rejoins the server, from anywhere in the menu."
					),
					nested(
						"HubButton",
						"GuiButton",
						"breaks",
						"Optional. Goes back to the hub, from anywhere in the menu."
					),
					nested(
						"TicketsLabel",
						"TextLabel",
						"breaks",
						"Optional. The player's tickets."
					),
					frame(
						"ButtonsContainer",
						"errors",
						"The menu's buttons, in any groups: the tabs along the top and the actions "
							.. "below. A button called <b>XButton</b> here opens the menu called "
							.. "<b>XMenu</b>.",
						{
							nested(
								"RestartButton",
								"GuiButton",
								"breaks",
								"Optional. Restarts the tower."
							),
							nested(
								"ExitButton",
								"GuiButton",
								"breaks",
								"Optional. Leaves the tower."
							),
						}
					),
					frame("MenusContainer", "errors", "Holds every menu panel.", {
						completionsMenu(),
						frame("ShopMenu", "breaks", "The ticket shop."),
						frame("SettingsMenu", "breaks", "The settings panel.", {
							frame("SettingsTabs", "menu", "The tabs along the top."),
						}),
						teleportMenu(),
						frame("CosmeticsMenu", "breaks", "Optional. Trails and auras."),
						frame("SavedRunsMenu", "breaks", "Optional. Saved runs, a row per slot.", {
							nested("List", "ScrollingFrame", "menu", "Holds the slots."),
							nested(
								"SlotTemplate",
								"Frame",
								"menu",
								"One slot's row, cloned for every slot.",
								{
									nested("SlotName", "TextLabel", "menu", "The slot's name."),
									nested("Info", "TextLabel", "menu", "What the slot holds."),
									nested(
										"EditButton",
										"GuiButton",
										"menu",
										"Renames or locks it."
									),
									nested("DeleteButton", "GuiButton", "menu", "Empties it."),
									nested(
										"SaveButton",
										"GuiButton",
										"menu",
										"Saves the run to it."
									),
									nested(
										"LoadButton",
										"GuiButton",
										"menu",
										"Carries its run on."
									),
								}
							),
							nested(
								"ConfirmDialog",
								"Frame",
								"breaks",
								"Optional. Asks before a load, a delete or a save over a run.",
								{
									nested("Confirm", "GuiButton", "menu", "Goes ahead."),
									nested("Cancel", "GuiButton", "menu", "Closes it."),
								}
							),
							nested(
								"EditDialog",
								"Frame",
								"breaks",
								"Optional. Renames and locks a slot.",
								{
									nested("NameBox", "TextBox", "menu", "The slot's name."),
									nested("SaveName", "GuiButton", "menu", "Keeps the name."),
									nested(
										"LockButton",
										"GuiButton",
										"menu",
										"Locks or unlocks it."
									),
									nested("Cancel", "GuiButton", "menu", "Closes it."),
								}
							),
						}),
						frame(
							"ModifiersMenu",
							"breaks",
							"Optional. Starts a run with modifiers.",
							{
								nested(
									"TowerList",
									"ScrollingFrame",
									"menu",
									"The towers to pick from."
								),
								nested("TowerTitle", "TextLabel", "menu", "The tower picked."),
								nested("LegitButton", "GuiButton", "menu", "Picks Normal."),
								nested("AllJumpsButton", "GuiButton", "menu", "Picks All Jumps."),
								nested("List", "ScrollingFrame", "menu", "Holds the modifiers.", {
									need(
										"ModifierTemplate",
										"Frame",
										"menu",
										"One modifier's row, cloned for each.",
										{
											nested(
												"ModifierName",
												"TextLabel",
												"menu",
												"Its name."
											),
											nested(
												"Description",
												"TextLabel",
												"menu",
												"What it does."
											),
											nested("Rewards", "TextLabel", "menu", "What it pays."),
											nested(
												"ToggleButton",
												"TextButton",
												"menu",
												"Picks it."
											),
										}
									),
								}),
								nested("Summary", "TextLabel", "menu", "What the picked set pays."),
								nested("PlayButton", "GuiButton", "menu", "Starts the run."),
							}
						),
						frame("LeaderboardsMenu", "breaks", "Optional. The global leaderboards.", {
							frame("LeaderboardTabs", "menu", "The tabs along the top.", {
								button("TowersTab", "menu", "Opens the Towers board."),
								button("AllJumpsTab", "menu", "Opens the All Jumps board."),
								button("EloTab", "menu", "Opens the Elo board."),
								button("FastestTab", "menu", "Opens the fastest times."),
							}),
							frame("TowersBoard", "menu", "The Towers board: List, YouRow, Status."),
							frame("AllJumpsBoard", "menu", "The All Jumps board."),
							frame("EloBoard", "menu", "The Elo board."),
							frame(
								"FastestBoard",
								"menu",
								"The fastest times on a tower or rush.",
								{
									nested(
										"TowerList",
										"ScrollingFrame",
										"menu",
										"The towers to pick from."
									),
									nested("Times", "Frame", "menu", "The board of times."),
									nested(
										"BoardTitle",
										"TextLabel",
										"menu",
										"Names the tower showing."
									),
									nested(
										"NormalMode",
										"GuiButton",
										"menu",
										"Shows Normal times."
									),
									nested(
										"AllJumpsMode",
										"GuiButton",
										"menu",
										"Shows All Jumps times."
									),
								}
							),
						}),
					}),
				}),
			},
		},
	}
end

function UiModel.screenGui(screen: Screen): ScreenGui?
	const found = StarterGui:FindFirstChild(screen.name)
	return if found ~= nil and found:IsA("ScreenGui") then found else nil
end

const function walk(
	screen: Screen,
	parent: Instance,
	prefix: string,
	requirements: { Requirement },
	missing: { Missing }
): ()
	for _, requirement in requirements do
		const path = `{prefix} > {requirement.name}`
		const found = parent:FindFirstChild(requirement.name, requirement.deep == true)

		if found == nil then
			table.insert(missing, { screen = screen.name, path = path, requirement = requirement })
			continue
		end

		if requirement.loose ~= true and not found:IsA(requirement.class) then
			table.insert(missing, {
				screen = screen.name,
				path = path,
				requirement = requirement,
				wrongClass = found.ClassName,
			})
			continue
		end

		if requirement.children ~= nil then
			walk(screen, found, path, requirement.children, missing)
		end
	end
end

function UiModel.check(screen: Screen): { Missing }
	const missing: { Missing } = {}
	const gui = UiModel.screenGui(screen)
	if gui == nil then
		return missing
	end
	walk(screen, gui, screen.name, screen.children, missing)
	return missing
end

return UiModel
