-- Thunderbolt tool client script: sends the clicked world position to the server

local tool = script.Parent
local remote = tool:FindFirstChild("StrikeRequest")
if not remote or not remote:IsA("RemoteEvent") then return end

local Players = game:GetService("Players")
local player = Players.LocalPlayer
local mouse = player:GetMouse()

tool.Activated:Connect(function()
	local hit = mouse.Hit
	if hit then
		remote:FireServer(hit.Position)
	end
end)
