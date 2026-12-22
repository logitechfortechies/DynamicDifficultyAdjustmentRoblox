-- TestYenGrant: gives each player 99,000 Yen when they join, for testing.
-- Only runs in Studio so it can never affect the live game.
-- Delete this script when you're done testing.

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

if not RunService:IsStudio() then return end

local GRANT_AMOUNT = 99000

local function grantYen(player)
	-- Wait until WardSecretsService has loaded this player's profile
	-- (it sets the "Yen" attribute once the profile is ready).
	local t0 = os.clock()
	while player:GetAttribute("Yen") == nil and os.clock() - t0 < 15 do
		task.wait(0.1)
	end
	if player:GetAttribute("Yen") == nil then return end

	local hooks = game:GetService("ServerStorage"):FindFirstChild("GameHooks")
	local addYenHook = hooks and hooks:FindFirstChild("AddYen")
	if addYenHook then
		addYenHook:Fire(player, GRANT_AMOUNT)
	end
end

Players.PlayerAdded:Connect(grantYen)
for _, player in Players:GetPlayers() do
	task.spawn(grantYen, player)
end