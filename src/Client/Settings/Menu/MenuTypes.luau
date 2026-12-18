const ConfigTypes = require("@Shared/ConfigTypes")
const SettingSlider = require("@Client/UI/Components/SettingSlider")

type SettingKey = ConfigTypes.SettingKey

export type ApplyKey = SettingKey | "keybinds"

export type SettingApplier = (value: unknown) -> ()

export type ToggleDef = {
	type: "toggle",
	frame: string,
	key: SettingKey?,
	invert: boolean?,
	mobileOnly: boolean?,
	pcOnly: boolean?,
	onChanged: ((boolean) -> ())?,
}

export type ChoiceDef = {
	type: "choice",
	frame: string,
	key: SettingKey?,
	mobileOnly: boolean?,
	pcOnly: boolean?,
	options: { string },
	onSelected: ((string) -> ())?,
}

export type SliderDef = {
	type: "slider",
	frame: string,
	key: SettingKey,
	mobileOnly: boolean?,
	pcOnly: boolean?,
	min: number,
	max: number,
	increment: number,
	defaultValue: number,
	formatValue: (number) -> string,
	onChanged: ((number) -> ())?,
	storedToIndex: ((unknown) -> number)?,
}

export type BindContext = {
	settingsMenu: Frame,
	menus: Instance,
	bindToggle: (button: TextButton, onChanged: (boolean) -> ()) -> ((boolean) -> ())?,
	bindDropdown: (
		container: GuiObject,
		options: { string },
		onSelected: (string) -> ()
	) -> ((string) -> ())?,
	bindChecklist: (
		container: GuiObject,
		options: { string },
		none: string,
		onChanged: (string, boolean) -> (),
		summary: (({ string }) -> string)?
	) -> ((string, boolean) -> ())?,
	bindSlider: (
		frame: Frame,
		config: SettingSlider.SliderConfig,
		label: TextLabel?,
		formatValue: (number) -> string,
		onChanged: (number) -> ()
	) -> ((number) -> ())?,
	findSettingParts: (root: Instance, frameName: string) -> (Frame?, TextLabel?),
	register: (key: ApplyKey, setter: SettingApplier?) -> (),
	ownConnection: (connection: RBXScriptConnection) -> (),
	ownCleanup: (cleanup: () -> ()) -> (),
}

type CustomDef = {
	type: "custom",
	setup: (context: BindContext) -> (),
}

export type RowDef = ToggleDef | ChoiceDef | SliderDef

export type SettingDef = RowDef | CustomDef

const MenuTypes = {}

return MenuTypes
