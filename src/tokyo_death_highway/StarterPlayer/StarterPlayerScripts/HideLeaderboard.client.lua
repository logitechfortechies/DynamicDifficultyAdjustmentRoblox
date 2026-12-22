-- Hides the default Roblox leaderboard/player list tab on the client.
local Players = game:GetService("Players")
local player = Players.LocalPlayer

local function hideLeaderboard()
	pcall(function()
		player:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	end)
end

hideLeaderboard()
-- Re-apply shortly after join in case the CoreGui state resets during loading.
task.delay(3, hideLeaderboard)
task.delay(10, hideLeaderboard)