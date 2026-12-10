const Workspace = game:GetService("Workspace")

const EconomyConfig = require("@Config/Economy")
const EconomyFeatures = require("@Shared/Shop/EconomyFeatures")
const GamePassesConfig = require("@Config/GamePasses")
const Instances = require("@Shared/Instances")
const TowersConfig = require("@Config/Towers")

type Registry = {
	Cmdr: { Util: { MakeEnumType: (name: string, values: { string }) -> unknown } },
	RegisterType: (self: Registry, name: string, argumentType: unknown) -> (),
}

const function getSortedKeys<V>(dictionary: { [string]: V }): { string }
	const values: { string } = {}
	for key in dictionary do
		table.insert(values, key)
	end
	table.sort(values)
	return values
end

const function getTowerNamesAsync(): { string }
	const values: { string } = {}
	const towers = Instances.waitForChildAsync(Workspace, "Towers")
	for _, tower in towers:GetChildren() do
		if (tower:IsA("Folder") or tower:IsA("Model")) and tower.Name ~= "EverpresentCOs" then
			table.insert(values, tower.Name)
		end
	end
	table.sort(values)
	return values
end

const function getMarkerNamesAsync(): { string }
	const values: { string } = {}
	const seen: { [string]: boolean } = {}
	for _, marker in Instances.waitForChildAsync(Workspace, "Markers"):GetDescendants() do
		if marker:IsA("BasePart") and not seen[marker.Name] then
			seen[marker.Name] = true
			table.insert(values, marker.Name)
		end
	end
	table.sort(values)
	return values
end

const function getCatalogTowerNames(): { string }
	const values: { string } = {}
	for acronym in TowersConfig.towers do
		if TowersConfig.rushes[acronym] == nil then
			table.insert(values, acronym)
		end
	end
	table.sort(values)
	return values
end

const function getGamePassNames(): { string }
	const values: { string } = {}
	for passName, pass in GamePassesConfig do
		if EconomyFeatures.gamePassActive(pass) then
			table.insert(values, passName)
		end
	end
	table.sort(values)
	return values
end

const function registerTypesAsync(registry: Registry): ()
	const makeEnum = registry.Cmdr.Util.MakeEnumType
	const difficultyNames = { "default" }
	const cosmeticIds: { string } = {}
	const seenCosmetics: { [string]: boolean } = {}

	for _, difficulty in TowersConfig.difficulties do
		table.insert(difficultyNames, difficulty.name)
	end
	for _, items in EconomyConfig.cosmetics do
		for cosmeticId in items do
			if not seenCosmetics[cosmeticId] then
				seenCosmetics[cosmeticId] = true
				table.insert(cosmeticIds, cosmeticId)
			end
		end
	end
	table.sort(cosmeticIds)

	registry:RegisterType("tower", makeEnum("tower", getTowerNamesAsync()))
	registry:RegisterType("anyTower", makeEnum("tower", getCatalogTowerNames()))
	registry:RegisterType("completionMode", makeEnum("mode", { "Normal", "AllJumps" }))
	registry:RegisterType("marker", makeEnum("marker", getMarkerNamesAsync()))
	registry:RegisterType("towerRush", makeEnum("tower rush", getSortedKeys(TowersConfig.rushes)))
	registry:RegisterType("towerMode", makeEnum("tower mode", { "Normal", "Practice", "AllJumps" }))
	registry:RegisterType("difficulty", makeEnum("difficulty", difficultyNames))
	registry:RegisterType("cosmeticCategory", makeEnum("cosmetic category", { "Trails", "Auras" }))
	registry:RegisterType("cosmetic", makeEnum("cosmetic", cosmeticIds))
	registry:RegisterType(
		"shopItem",
		makeEnum("shop item", getSortedKeys(EconomyConfig.shop.items))
	)
	registry:RegisterType("gamePass", makeEnum("game pass", getGamePassNames()))
end

return registerTypesAsync
