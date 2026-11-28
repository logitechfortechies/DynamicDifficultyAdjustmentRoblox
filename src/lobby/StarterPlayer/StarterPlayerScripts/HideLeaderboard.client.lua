--!nocheck
-- HideLeaderboard (client) - removes the default Roblox leaderboard tab (player list)
-- from the top of the screen. SetCoreGuiEnabled can fail if called before the core GUI
-- loads, so retry until it sticks.
local StarterGui = game:GetService("StarterGui")

local done = false
while not done do
	done = pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	end)
	if not done then task.wait(0.5) end
end

print("[HideLeaderboard] Default leaderboard tab disabled")