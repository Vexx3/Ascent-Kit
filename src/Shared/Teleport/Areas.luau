const ConfigTypes = require("@Shared/ConfigTypes")
const WorldsConfig = require("@Config/Worlds")

export type Area = {
	id: string,
	name: string,
	worldId: string,
	worldName: string,
	placeId: number,
	emblem: string?,
	image: string?,
	requirements: ConfigTypes.Requirements?,
	disabled: boolean?,
	extended: boolean?,
}

const THUMBNAIL_WIDTH = 768
const THUMBNAIL_HEIGHT = 432

const areas: { Area } = {}
for _, world in WorldsConfig.worlds do
	for _, area in world.areas do
		const resolved: Area = {
			id = area.id,
			name = area.name,
			worldId = world.id,
			worldName = world.name,
			placeId = area.placeId,
			emblem = area.emblem,
			image = area.image,
			requirements = area.requirements,
			disabled = area.disabled,
			extended = area.extended,
		}
		table.insert(areas, resolved)
	end
end

const Areas = {}

function Areas.list(): { Area }
	return areas
end

function Areas.image(area: { image: string?, placeId: number }): string
	if area.image ~= nil and area.image ~= "" then
		return area.image
	end
	return `rbxthumb://type=GameThumbnail&id={area.placeId}&w={THUMBNAIL_WIDTH}&h={THUMBNAIL_HEIGHT}`
end

return Areas
