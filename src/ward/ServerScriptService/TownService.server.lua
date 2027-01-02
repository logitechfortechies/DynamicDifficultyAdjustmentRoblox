-- TownService (server, Dec 25 2026): starts the doors and the lift of the new Ward once the mode is known (TownGates)
local PlaceConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("PlaceConfig"))
if not PlaceConfig.isMatch() then return end
local t0 = os.clock()
while workspace:GetAttribute(PlaceConfig.MODE_ATTRIBUTE) == nil and os.clock() - t0 < 12 do task.wait(0.1) end
require(script.Parent:WaitForChild("TownGates")).start(workspace:GetAttribute(PlaceConfig.MODE_ATTRIBUTE))
-- the pieces the clients throw
local HG = game:GetService("ReplicatedStorage").HorrorGame
if not HG:FindFirstChild("TownFx") then
	local f = Instance.new("Folder")
	f.Name = "TownFx"
	for _, n in ipairs({ "TK_Chunks", "TK_Crater", "TK_Shards" }) do local m = game:GetService("ServerStorage").TownTemplates[n]:Clone() m.Parent = f end
	f.Parent = HG
end

-- (everything breaks 1) Jan 2 2027
