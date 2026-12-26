--!nocheck
-- ArrivalScreen (ReplicatedFirst): keeps the screen TravelClient sent along with the teleport up until the character stands in the new place.
local Players, TeleportService, ReplicatedFirst, ContentProvider = game:GetService("Players"), game:GetService("TeleportService"), game:GetService("ReplicatedFirst"), game:GetService("ContentProvider")
local ok, gui = pcall(function() return TeleportService:GetArrivingTeleportGui() end)
if not ok or not gui then return end
pcall(function() ReplicatedFirst:RemoveDefaultLoadingScreen() end)
local player = Players.LocalPlayer
local Kit = require(ReplicatedFirst:WaitForChild("ScreenKit"))
local role, mode = workspace:GetAttribute("PlaceRole"), workspace:GetAttribute("PlaceMode")
local h
if gui:FindFirstChild("Black") and gui.Black:FindFirstChild("Low") then h = Kit.adopt(gui)
else gui:Destroy() h = Kit.open({ to = mode == "Endless" and "road" or role == "Match" and "ward" or "home", instant = true, p = 0.4 }) end -- sent by an older server
local t0 = os.clock()
h:set(0.45, "LOADING")
if not game:IsLoaded() then game.Loaded:Wait() end
h:set(0.55, "LOADING")
local peak, t1 = math.max(1, ContentProvider.RequestQueueSize), os.clock()
while os.clock() - t1 < 5 do
	local q = ContentProvider.RequestQueueSize
	peak = math.max(peak, q)
	h:set(0.55 + 0.3 * (1 - math.clamp(q / peak, 0, 1)), "LOADING")
	if q <= math.max(2, peak * 0.25) and os.clock() - t1 > 1 then break end
	task.wait(0.15)
end
h:set(0.88, "ALMOST THERE")
local char = player.Character or player.CharacterAdded:Wait()
local root = char:WaitForChild("HumanoidRootPart", 15)
if root then pcall(function() player:RequestStreamAroundAsync(root.Position, 6) end) end
task.wait(1) -- the server puts you in your place
while os.clock() - t0 < 2.2 do task.wait(0.1) end
h:set(1, "READY")
task.wait(0.35)
h:close(0.9)
