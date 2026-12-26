--!nocheck
-- RespawnButton (StarterPlayerScripts, Dec 24 2026): hands Roblox's own Respawn button to RespawnService.
local RS, StarterGui = game:GetService("ReplicatedStorage"), game:GetService("StarterGui")
local remote = RS:WaitForChild("HorrorGame"):WaitForChild("Remotes"):WaitForChild("RespawnRequest", 60)
if not remote then return end
local pressed = Instance.new("BindableEvent")
pressed.Name, pressed.Parent = "Pressed", script
pressed.Event:Connect(function() remote:FireServer() end)
for _ = 1, 120 do -- the menu is not ready in the first moments
	if pcall(function() StarterGui:SetCore("ResetButtonCallback", pressed) end) then break end
	task.wait(0.5)
end
