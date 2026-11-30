local RS = game:GetService("ReplicatedStorage")
local PlaceConfig = require(RS:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("PlaceConfig"))
if not PlaceConfig.isLobby() then return end

local shelter = workspace:WaitForChild("Lobby"):WaitForChild("UnderBridgeShelter", 15)
local fx = shelter and shelter:WaitForChild("ShrineCandleFX", 10)
local pr = fx and fx:FindFirstChild("JizoPrompt")
if not pr then return end

local gameHint = RS.HorrorGame:WaitForChild("Remotes"):WaitForChild("GameHint")
local cd = {}
local LINES = {
	"The stone Jizo keeps watch beneath the bridge. Your wounds ease.",
	"Warm incense cuts through the mountain rain. You feel steadier for the ward.",
	"A quiet prayer for those still trapped beyond the torii.",
}
pr.Triggered:Connect(function(p)
	if os.clock() - (cd[p] or 0) < 4 then return end
	cd[p] = os.clock()
	local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then hum.Health = hum.MaxHealth end
	gameHint:FireClient(p, LINES[math.random(1, #LINES)], "info")
end)
