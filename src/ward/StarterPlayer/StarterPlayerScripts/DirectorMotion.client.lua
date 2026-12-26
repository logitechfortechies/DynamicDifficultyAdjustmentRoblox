--!nocheck
-- DirectorMotion (LocalScript, StarterPlayerScripts, Ward + Highway: keep identical) - Dec 23 2026
-- Brings the directors to life when they show up in the world (OverseerModel): the jaw, the tape
-- reels, the lanterns, the bells and the mirror, and a smooth glide between the server's positions.
local RunService = game:GetService("RunService")
local OverseerModel = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("OverseerModel"))

local live = {} -- model -> animator
local function look(m)
	if live[m] or not m:IsA("Model") then return end
	if m.Name ~= "BroadcasterDrone" and m.Name ~= "OracleKaguraLantern" then return end
	task.spawn(function()
		local t0 = os.clock()
		while m.Parent and not (m:GetAttribute("Director") and m:FindFirstChild("Root")) and os.clock() - t0 < 5 do task.wait() end
		if m.Parent and not live[m] then live[m] = OverseerModel.animator(m) end
	end)
end
for _, m in ipairs(workspace:GetChildren()) do look(m) end
workspace.ChildAdded:Connect(look)
workspace.ChildRemoved:Connect(function(m)
	if live[m] then live[m].destroy(); live[m] = nil end
end)
RunService.PreSimulation:Connect(function(dt)
	for _, a in pairs(live) do a.step(dt) end
end)
RunService:BindToRenderStep("DirectorGlide", Enum.RenderPriority.First.Value, function(dt)
	for _, a in pairs(live) do a.glide(dt) end
end)
