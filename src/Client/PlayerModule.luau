--[=[
	Roblox's PlayerModule, loaded, for the few features that reach into its
	camera or control module. Typed `unknown`: a place is free to replace it,
	so each caller casts it to the little it reads, and guards that.
]=]

const Players = game:GetService("Players")

const Instances = require("@Shared/Instances")

const localPlayer = Players.LocalPlayer

const PlayerModule = {}

const function load(module: Instance?): unknown
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	-- dynamic require: Roblox copies PlayerModule into PlayerScripts at run
	-- time, and a place is free to replace it, so it is found by name and
	-- guarded.
	const ok, loaded = pcall(require, module)
	return if ok then loaded else nil
end

function PlayerModule.find(): unknown
	const playerScripts = localPlayer:FindFirstChild("PlayerScripts")
	return load(if playerScripts ~= nil then playerScripts:FindFirstChild("PlayerModule") else nil)
end

function PlayerModule.waitAsync(): unknown
	const playerScripts = Instances.waitForChildAsync(localPlayer, "PlayerScripts")
	return load(Instances.waitForChildAsync(playerScripts, "PlayerModule"))
end

return PlayerModule
