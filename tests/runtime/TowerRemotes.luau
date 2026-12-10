const Support = require("./Support")
const damage = Support.signal()
const queued = {}
const player = { Name = "Tester" }
const humanoid = { Health = 100, MaxHealth = 100 }

function humanoid:TakeDamage(amount: number)
	self.Health = math.max(0, self.Health - amount)
end
player.Character = {
	FindFirstChildOfClass = function()
		return humanoid
	end,
}
const remote = {
	OnServerEvent = damage,
	IsA = function(_, class)
		return class == "RemoteEvent"
	end,
}
const module = Support.load("src/Server/Towers/TowerRemotes.luau", {}, {
	ReplicatedStorage = {
		FindFirstChild = function(_, name)
			return if name == "DamageEvent" then remote else nil
		end,
	},
}, { task = {
	delay = function(_, callback)
		table.insert(queued, callback)
	end,
} })
module.start()

const function settle()
	for _, callback in queued do
		callback()
	end
	table.clear(queued)
end

damage:Fire(player, 10)
assert(humanoid.Health == 90, "a plain damage value must apply")

damage:Fire(player, 10)
assert(humanoid.Health == 90, "a second hit inside the cooldown must be dropped")
damage:Fire(player, "Heals")
assert(humanoid.Health == 90, "a heal inside a hit's cooldown is dropped too, as in v6")
settle()

damage:Fire(player, "Heals")
assert(humanoid.Health == 100, "Heals must heal to full")
damage:Fire(player, 20)
assert(humanoid.Health == 80, "a heal must not start the cooldown")
settle()

damage:Fire(player, "kills")
assert(humanoid.Health == 75, "a string other than Heals must deal v6's default of 5")
settle()

damage:Fire(player, -1000)
assert(humanoid.Health == 100, "healing never goes past MaxHealth")

damage:Fire(player, math.huge)
assert(humanoid.Health == 0, "framework instakill damage must remain lethal")

print("PASS tower damage remote: the v6 kit's damage, heals, default and cooldown")

return nil
