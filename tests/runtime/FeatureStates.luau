const Support = require("./Support")
const fs = require("@lune/fs")

const function noop(): () end

const function dependencies(source: string): Support.Loaded
	const result = {}
	for name in string.gmatch(source, 'require%("([^"]+)"%)') do
		result[name] = { start = noop, startAsync = noop, markStarted = noop, setStage = noop }
	end
	return result
end

for _, allJumps in { false, true } do
	for _, practice in { false, true } do
		const config = { allJumpsEnabled = allJumps, practiceEnabled = practice, emotes = {} }
		const enabled = allJumps or practice
		for _, path in { "src/Server/init.server.luau", "src/Client/init.client.luau" } do
			const source = fs.readFile(path)
			const deps = dependencies(source)
			local starts = 0
			const function checkpointStart(): ()
				starts += 1
			end
			deps["@Server/Towers/AllJumps"] = { start = checkpointStart }
			deps["@Client/Towers/AllJumps/AllJumpsController"] = { start = checkpointStart }
			deps["@Config/Project"] = config
			deps["@Config/Messages"] = Support.messages
			deps["@Shared/KitVersion"] = { version = "test", channel = "test" }
			deps["@Shared/Shop/EconomyFeatures"] = {
				personalServersEnabled = function(): boolean
					return false
				end,
				cosmeticsEnabled = function(): boolean
					return false
				end,
				shopEnabled = function(): boolean
					return false
				end,
			}
			deps["@Client/ClientObjects/Framework"] = {
				CharacterManager = { Init = noop },
				FlipManager = { Init = noop },
				LightingManager = { Init = noop },
				ClientObjectManager = { Init = noop },
				GuiManager = { Init = noop },
			}
			Support.loadSource(source, path, deps, {}, {
				game = {
					SetAttribute = noop,
					GetService = function()
						return {
							SetCoreGuiEnabled = noop,
							FindFirstChild = function()
								return {}
							end,
						}
					end,
				},
				task = { spawn = noop, defer = noop },
				print = noop,
			})
			assert(
				starts == (if enabled then 1 else 0),
				`{path}: checkpoints start for either enabled mode`
			)
		end

		const menuSource = fs.readFile("src/Client/Menu/MenuController.luau")
		const removeMode = assert(string.match(menuSource, "\n(%a+ function removeMode%(.-\nend)"))
		const removeDisabled =
			assert(string.match(menuSource, "\n(%a+ function removeDisabledModes%(.-\nend)"))
		const destroyed: { [string]: boolean } = {}
		const container = {
			FindFirstChild = function(_self: unknown, name: string)
				return {
					Destroy = function()
						destroyed[name] = true
					end,
				}
			end,
		}
		const remove = Support.loadSource(
			removeMode .. "\n" .. removeDisabled .. "\nreturn removeDisabledModes",
			"Menu modes",
			{},
			{},
			{
				ProjectConfig = config,
				EconomyFeatures = {
					shopEnabled = function(): boolean
						return true
					end,
					cosmeticsEnabled = function(): boolean
						return true
					end,
				},
				SavedRunSlots = {
					config = function()
						return {}
					end,
				},
				ModifierRules = {
					enabled = function(): boolean
						return true
					end,
				},
				updateGroups = noop,
			}
		)
		remove({ buttons = container, menus = container, hud = container })
		assert(
			(destroyed.AllJumpsMobileFrame ~= true) == enabled,
			"shared mobile controls survive in Practice-only places"
		)
		assert(
			(destroyed.AllJumpButton ~= true) == allJumps
				and (destroyed.PracticeButton ~= true) == practice,
			"mode selection remains independently gated"
		)

		const path = "src/Client/Settings/Menu/Controls.luau"
		local source = fs.readFile(path)
		const deps = dependencies(source)
		const bound: { [string]: boolean } = {}
		const applied: { [string]: boolean } = {}
		deps["@Config/Project"] = config
		deps["@Client/ClientObjects/Framework"] = { flipBinds = {} }
		deps["@Client/Settings/InputActions"] = {
			setKey = function(action: string)
				applied[action] = true
			end,
		}
		deps["@Shared/Settings/Schema"] = { mobileDPadModes = {} }
		deps["@Shared/Instances"] = {
			findLabel = function(): nil
				return nil
			end,
		}
		deps["@Config/Messages"] = Support.messages
		-- Keep the production visibility/registration loops; replace only the
		-- individual widget bindings, whose input behavior has its own suites.
		const stubs: { [string]: string } = {
			setupKeybindButton = "const function setupKeybindButton(button) recordBinding(button.name) return nil end",
			bindResetAll = "const function bindResetAll() end",
		}
		for name, stub in stubs do
			const updated, replaced =
				string.gsub(source, "\n%a+ function " .. name .. "%(.-\nend", "\n" .. stub, 1)
			assert(replaced == 1, `fixture could not replace {name}`)
			source = updated
		end
		source = string.gsub(
			source,
			"return Controls%s*$",
			"return { setup = setupControls, apply = applySavedKeys }"
		)
		const controls = Support.loadSource(source, path, deps, { UserInputService = {} }, {
			recordBinding = function(name: string)
				bound[name] = true
			end,
		})
		controls.setup({
			settingsMenu = {
				FindFirstChild = function()
					return container
				end,
			},
			register = noop,
		})
		controls.apply({ allJumpsPlace = "K", allJumpsRemove = "L", allJumpsTeleport = "P" })
		for _, row in { "Place", "Remove", "Teleport" } do
			assert(
				(bound[row] == true) == enabled,
				"checkpoint binding rows follow both feature flags"
			)
			assert(
				(applied["AllJumps" .. row] == true) == enabled,
				"saved checkpoint bindings follow both flags"
			)
		end
	end
end

do
	const path = "src/Client/Cosmetics/CosmeticsMenu.luau"
	local source = fs.readFile(path)
	const deps = dependencies(source)
	deps["@Shared/Shop/EconomyFeatures"] = {
		cosmeticCategoryEnabled = function(): boolean
			return true
		end,
	}
	deps["@Packages/trove"] = { new = Support.trove }
	deps["@Client/UI/WarnOnce"] = {
		forPrefix = function()
			return noop
		end,
	}
	source = string.gsub(
		source,
		"return CosmeticsMenu%s*$",
		"return { apply = applyState, catalog = function() return catalog end }"
	)
	const menu = Support.loadSource(source, path, deps, {})
	menu.apply({ success = true, catalog = { Trails = { Kept = {} }, Auras = {} } })
	menu.apply({ success = false, catalog = { Trails = {}, Auras = {} } })
	assert(
		menu.catalog().Trails.Kept ~= nil,
		"failed refreshes preserve the last successful catalog"
	)
	menu.apply({ success = true, catalog = { Trails = { Updated = {} }, Auras = {} } })
	assert(
		menu.catalog().Trails.Updated ~= nil and menu.catalog().Trails.Kept == nil,
		"later successful refreshes still replace the catalog"
	)
end

print(
	"PASS feature states: all mode combinations, mobile controls, saved keys and failed cosmetics refreshes"
)
return nil
