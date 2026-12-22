if workspace:GetAttribute("MatchMode") == "Endless" or workspace:GetAttribute("PlaceMode") == "Endless" or game.PlaceId == 85800212472359 then return end
-- ShelterDoorService
-- Connects the Shimokawa Underground B1 shutter bulkhead directly to the Flooded B1 Emergency Shelter beneath it.

local wi = workspace:WaitForChild("WardInteriors", 15)
local sh = wi and wi:WaitForChild("FloodedUnderpassShelter", 15)
if not sh then return end

local entryDoor = sh:WaitForChild("UndergroundEntryDoor", 10)
local exitDoor  = sh:WaitForChild("ShelterExitDoor", 10)
local enterPrompt = entryDoor and entryDoor:FindFirstChild("ShelterEnterPrompt")
local exitPrompt  = exitDoor and exitDoor:FindFirstChild("ShelterExitPrompt")

local cooldown = {}
local function stepThrough(player, targetCF)
	local now = os.clock()
	if now - (cooldown[player] or 0) < 0.7 then return end
	cooldown[player] = now
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum or hum.Health <= 0 then return end
	pcall(function() player:RequestStreamAroundAsync(targetCF.Position, 2.5) end)
	char:PivotTo(targetCF)
end

if enterPrompt then
	enterPrompt.Triggered:Connect(function(player)
		-- Step inside the Flooded B1 Emergency Shelter facing deeper into the flooded hall (+Z)
		local dest = CFrame.lookAt(Vector3.new(317, -18.5, 16.0), Vector3.new(317, -18.5, 38.0))
		stepThrough(player, dest)
	end)
end

if exitPrompt then
	exitPrompt.Triggered:Connect(function(player)
		-- Return onto Shimokawa Underground B1 stair landing facing back up the stairs (-Z)
		local dest = CFrame.lookAt(Vector3.new(317, -3.5, 1.4), Vector3.new(317, -3.5, -14.0))
		stepThrough(player, dest)
	end)
end

print("[ShelterDoorService] Shimokawa Underground -> B1 Emergency Shelter active.")
