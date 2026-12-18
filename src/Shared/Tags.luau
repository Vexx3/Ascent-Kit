type Authored = "Boost" | "Heal" | "NoBoosts" | "OnlyInStudio" | "HideUI" | "FitText"

type Derived = "AscentWinpad" | "PracticeTool" | "OBJ_POINTER" | "AscentLayoutEdit"

type Style =
	"Selected"
	| "Active"
	| "On"
	| "Locked"
	| "Equipped"
	| "Affordable"
	| "Current"
	| "Error"
	| "Success"
	| "Award"
	| "Purchase"
	| "Mine"
	| "Gold"
	| "Silver"
	| "Bronze"
	| "Skipped"
	| "Checkable"
	| "Danger"
	| "Disabled"
	| "Practice"
	| "AllJumps"

type Backpack =
	"BackpackSlot"
	| "BackpackSlotName"
	| "BackpackSlotNumber"
	| "BackpackTooltip"
	| "BackpackPanel"
	| "BackpackSearch"
	| "BackpackFilter"
	| "BackpackHint"

type Framework = "CO_Visual/LightingChanger"

export type Name = Authored | Derived | Style | Backpack | Framework

const Tags = {
	boost = "Boost" :: Authored,
	heal = "Heal" :: Authored,
	noBoosts = "NoBoosts" :: Authored,
	onlyInStudio = "OnlyInStudio" :: Authored,
	hideUI = "HideUI" :: Authored,
	fitText = "FitText" :: Authored,

	winpad = "AscentWinpad" :: Derived,
	practiceTool = "PracticeTool" :: Derived,
	objectPointer = "OBJ_POINTER" :: Derived,
	layoutEdit = "AscentLayoutEdit" :: Derived,

	selected = "Selected" :: Style,
	active = "Active" :: Style,
	on = "On" :: Style,
	locked = "Locked" :: Style,
	equipped = "Equipped" :: Style,
	affordable = "Affordable" :: Style,
	current = "Current" :: Style,
	error = "Error" :: Style,
	success = "Success" :: Style,
	award = "Award" :: Style,
	purchase = "Purchase" :: Style,
	mine = "Mine" :: Style,
	gold = "Gold" :: Style,
	silver = "Silver" :: Style,
	bronze = "Bronze" :: Style,
	skipped = "Skipped" :: Style,
	checkable = "Checkable" :: Style,
	danger = "Danger" :: Style,
	disabled = "Disabled" :: Style,
	practice = "Practice" :: Style,
	allJumps = "AllJumps" :: Style,

	backpackSlot = "BackpackSlot" :: Backpack,
	backpackSlotName = "BackpackSlotName" :: Backpack,
	backpackSlotNumber = "BackpackSlotNumber" :: Backpack,
	backpackTooltip = "BackpackTooltip" :: Backpack,
	backpackPanel = "BackpackPanel" :: Backpack,
	backpackSearch = "BackpackSearch" :: Backpack,
	backpackFilter = "BackpackFilter" :: Backpack,
	backpackHint = "BackpackHint" :: Backpack,

	everpresentLightingChanger = "CO_Visual/LightingChanger" :: Framework,
}

return table.freeze(Tags)
