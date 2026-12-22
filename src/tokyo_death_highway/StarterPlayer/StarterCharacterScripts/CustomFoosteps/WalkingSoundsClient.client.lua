-- WalkingSoundsClient
--
-- Footstep audio now lives in StarterPlayerScripts.FootstepClient (Dec 15 2026).
-- This script only keeps two jobs from the old looped-footstep system:
--   * report WalkSpeed changes to the server (UpdateWalkspeed remote), and
--   * remove the default Roblox "Running" loop from this character.

local players = game:GetService("Players")
local replicatedStorage = game:GetService("ReplicatedStorage")

local player = players.LocalPlayer
local character = script.Parent.Parent
local humanoid = character:WaitForChild("Humanoid", 10)
if not humanoid then return end

local root = character:WaitForChild("HumanoidRootPart", 10)
local runningSound = root and root:FindFirstChild("Running")
if runningSound then
	runningSound:Destroy()
end

local updateWalkspeedRemote = replicatedStorage:WaitForChild("UpdateWalkspeed", 15)
if not updateWalkspeedRemote then return end

humanoid:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
	updateWalkspeedRemote:FireServer(humanoid.WalkSpeed)
end)
