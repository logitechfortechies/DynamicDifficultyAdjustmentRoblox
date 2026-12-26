--!nocheck
-- LoadingScreen (ReplicatedFirst): the join screen, drawn by ScreenKit in the title screen's own look, so the title follows on from it.
-- A teleport arrival keeps the screen TravelClient carried over (ArrivalScreen fades that one).
local Players, ReplicatedFirst, ContentProvider, TeleportService = game:GetService("Players"), game:GetService("ReplicatedFirst"), game:GetService("ContentProvider"), game:GetService("TeleportService")
local ok, arriving = pcall(function() return TeleportService:GetArrivingTeleportGui() end)
if ok and arriving then return end
pcall(function() ReplicatedFirst:RemoveDefaultLoadingScreen() end)
local Kit = require(ReplicatedFirst:WaitForChild("ScreenKit"))
local h = Kit.open({ to = "join", name = "LoadingScreen", order = 200, instant = true, status = "CONNECTING", p = 0.04, fade = 0.9 })
if not game:IsLoaded() then game.Loaded:Wait() end
h:set(0.35, "LOADING")
-- the queue never runs dry with this many models: wait for the first wave (5 s at most), the rest streams in behind the title
local start = math.max(1, ContentProvider.RequestQueueSize)
local peak, t1 = start, os.clock()
while os.clock() - t1 < 5 do
	local q = ContentProvider.RequestQueueSize
	peak = math.max(peak, q)
	h:set(0.35 + 0.5 * (1 - math.clamp(q / peak, 0, 1)), "LOADING")
	if q <= math.max(2, peak * 0.25) and os.clock() - t1 > 1.2 then break end
	task.wait(0.15)
end
h:set(0.92, "ALMOST THERE")
Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("MainMenuGui", 8)
h:look(1.8, 3.5) -- long enough to see the picture
h:set(1, "READY")
task.wait(0.35)
h:close(0.8)
Kit.warm("home") -- the picture behind PLAY
