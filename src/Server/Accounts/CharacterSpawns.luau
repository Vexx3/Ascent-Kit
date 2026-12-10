const Players = game:GetService("Players")

const listeners: { (player: Player, character: Model) -> () } = {}
const connections: { [Player]: RBXScriptConnection? } = {}

const CharacterSpawns = {}

const function watch(player: Player): ()
	if connections[player] ~= nil then
		return
	end
	connections[player] = player.CharacterAdded:Connect(function(character)
		-- Each in its own thread: one feature's error must not cost the features
		-- listed after it this spawn.
		for _, listener in listeners do
			task.spawn(listener, player, character)
		end
	end)
end

const function forget(player: Player): ()
	const connection = connections[player]
	if connection ~= nil then
		connection:Disconnect()
		connections[player] = nil
	end
end

Players.PlayerAdded:Connect(watch)
Players.PlayerRemoving:Connect(forget)
for _, player in Players:GetPlayers() do
	watch(player)
end

function CharacterSpawns.each(listener: (player: Player, character: Model) -> ()): ()
	table.insert(listeners, listener)
end

return CharacterSpawns
