-- LobbyHudCleaner (Lobby only): keeps the Sanctuary clean by hiding combat-only HUDs until you step into the Ring or Range!
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local PlaceConfig = require(RS:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("PlaceConfig"))
if not PlaceConfig.isLobby() then return end

local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")

local RING_ONLY = { "MeleeHud", "ParryKeyHint", "ParryHUD", "RingHud" }
local COMBAT_ONLY = { "ThreatHud", "GrabEscapeGui" }

local function apply()
	local inRing = player:GetAttribute("InRing") == true
	local inRange = player:GetAttribute("InRange") == true
	for _, n in ipairs(RING_ONLY) do
		local g = pg:FindFirstChild(n)
		if g and g:IsA("ScreenGui") then g.Enabled = inRing end
	end
	for _, n in ipairs(COMBAT_ONLY) do
		local g = pg:FindFirstChild(n)
		if g and g:IsA("ScreenGui") then g.Enabled = false end
	end
	local ch = pg:FindFirstChild("CrosshairGui")
	if ch and ch:IsA("ScreenGui") then ch.Enabled = inRange or inRing end
end

player:GetAttributeChangedSignal("InRing"):Connect(apply)
player:GetAttributeChangedSignal("InRange"):Connect(apply)
pg.ChildAdded:Connect(function() task.defer(apply) end)
task.spawn(function()
	while true do
		apply()
		task.wait(0.8)
	end
end)
