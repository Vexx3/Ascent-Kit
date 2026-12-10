const Players = game:GetService("Players")

const Trove = require("@Packages/trove")

const localPlayer = Players.LocalPlayer

const EachCharacter = {}

function EachCharacter.bind(setup: (character: Model, trove: Trove.Trove) -> ()): () -> ()
	const trove = Trove.new()
	const characterTrove = trove:Extend()
	const function bind(character: Model): ()
		characterTrove:Clean()
		characterTrove:Add(task.spawn(setup, character, characterTrove))
	end
	trove:Add(localPlayer.CharacterAdded:Connect(bind))
	if localPlayer.Character ~= nil then
		bind(localPlayer.Character)
	end
	return function()
		trove:Destroy()
	end
end

return EachCharacter
