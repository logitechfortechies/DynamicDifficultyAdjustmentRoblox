--!nocheck
-- RespawnButton (StarterPlayerScripts, Dec 24 2026): hands Roblox's own Respawn button to RespawnService.
-- On the Highway it is grey in the first loop (HighwayLoop.RESET_FROM).
local RS, StarterGui = game:GetService("ReplicatedStorage"), game:GetService("StarterGui")
local remote = RS:WaitForChild("HorrorGame"):WaitForChild("Remotes"):WaitForChild("RespawnRequest", 60)
if not remote then return end
local pressed = Instance.new("BindableEvent")
pressed.Name, pressed.Parent = "Pressed", script
pressed.Event:Connect(function() remote:FireServer() end)
local Loop
do
	local M = RS.HorrorGame.Modules
	local PC = require(M:WaitForChild("PlaceConfig"))
	local m = M:FindFirstChild("HighwayLoop")
	if m and (PC.matchMode() == "Endless" or workspace:GetAttribute("PlaceMode") == "Endless") then Loop = require(m) end
end
local function set()
	local ok = Loop == nil or Loop.canReset()
	for _ = 1, 120 do -- the menu is not ready in the first moments
		if pcall(function() StarterGui:SetCore("ResetButtonCallback", ok and pressed or false) end) then break end
		task.wait(0.5)
	end
end
set()
if Loop then workspace:GetAttributeChangedSignal("Loop_N"):Connect(set) end
