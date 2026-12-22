-- Thunderbolt tool server script: validates strike requests and calls the lightning module

local tool = script.Parent
local remote = tool:FindFirstChild("StrikeRequest")
if not remote or not remote:IsA("RemoteEvent") then return end

local assets = game:GetService("ServerStorage"):FindFirstChild("ZeusAssets")
local strikeModule = assets and assets:FindFirstChild("LightningStrike")
if not strikeModule then return end
local LightningStrike = require(strikeModule)

local MAX_RANGE = 500
local COOLDOWN = 1.5
local lastStrike = {}

remote.OnServerEvent:Connect(function(player, position)
	if typeof(position) ~= "Vector3" then return end

	-- Only the player actually holding this tool may call strikes with it
	local character = player.Character
	if not character or tool.Parent ~= character then return end

	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	if (position - hrp.Position).Magnitude > MAX_RANGE then return end

	local now = os.clock()
	if lastStrike[player] and now - lastStrike[player] < COOLDOWN then return end
	lastStrike[player] = now

	LightningStrike.strikeAt(position)
end)
