const Players = game:GetService("Players")

const Instances = require("@Shared/Instances")

export type Name = "MainMenu" | "HUD" | "TowerGUI" | "EffectGUI" | "RingSelect"

const WAIT_SECONDS = 10

const localPlayer = Players.LocalPlayer

const Screens = {}

function Screens.playerGuiAsync(): PlayerGui
	return Instances.waitForChildAsync(localPlayer, "PlayerGui") :: PlayerGui
end

function Screens.waitForAsync(name: Name): ScreenGui?
	const screen = Screens.playerGuiAsync():WaitForChild(name, WAIT_SECONDS)
	return if screen ~= nil and screen:IsA("ScreenGui") then screen else nil
end

function Screens.find(name: Name): ScreenGui?
	const playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if playerGui == nil then
		return nil
	end
	const screen = playerGui:FindFirstChild(name)
	return if screen ~= nil and screen:IsA("ScreenGui") then screen else nil
end

return Screens
