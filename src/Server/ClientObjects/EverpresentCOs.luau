const Players = game:GetService("Players")

const InstanceDelivery = require("@Shared/InstanceDelivery")

type Delivery = { folder: Folder, descriptor: InstanceDelivery.Descriptor }
const deliveries: { [Player]: Delivery? } = {}
const EverpresentCOs = {}

function EverpresentCOs.request(player: Player, template: Folder): InstanceDelivery.Descriptor?
	if player.Parent ~= Players then
		return nil
	end
	const existing = deliveries[player]
	if existing ~= nil then
		return existing.descriptor
	end
	if not template.Archivable then
		warn("EverpresentCOs must be Archivable so it can be delivered to clients.")
		return nil
	end
	const folder = template:Clone()
	folder.Name = "EverpresentCOs"
	const descriptor = InstanceDelivery.send(player, folder)
	if descriptor == nil then
		return nil
	end
	deliveries[player] = { folder = folder, descriptor = descriptor }
	return descriptor
end

function EverpresentCOs.clear(player: Player): ()
	const delivery = deliveries[player]
	deliveries[player] = nil
	if delivery ~= nil then
		delivery.folder:Destroy()
	end
end

return EverpresentCOs
