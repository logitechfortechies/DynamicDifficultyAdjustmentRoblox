--!nocheck
-- UnstuckService (server) - handles the UNSTUCK button in the ward field menu.
--   Client fires Remotes.UnstuckRequest; the server validates (cooldown, alive, has a
--   character), then raycasts straight down from high above the player to find the
--   highest open surface at their position and pivots the character onto it. If the
--   raycast finds nothing (open void), the character is lifted a few studs instead.
--   Feedback goes back through the GameHint remote.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HG = ReplicatedStorage:WaitForChild("HorrorGame")
local Remotes = HG:WaitForChild("Remotes")
local unstuckRemote = Remotes:WaitForChild("UnstuckRequest")
local gameHint = Remotes:FindFirstChild("GameHint")

local COOLDOWN = 30
local lastUse = {}

Players.PlayerRemoving:Connect(function(player)
	lastUse[player] = nil
end)

local function hint(player, text, kind)
	if gameHint then gameHint:FireClient(player, text, kind) end
end

unstuckRemote.OnServerEvent:Connect(function(player)
	local now = os.clock()
	local last = lastUse[player]
	if last and now - last < COOLDOWN then
		hint(player, ("Unstuck is cooling down - wait %d seconds."):format(math.ceil(COOLDOWN - (now - last))), "locked")
		return
	end

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		hint(player, "Unstuck needs a living character.", "locked")
		return
	end

	lastUse[player] = now

	-- find the highest surface at the player's XZ (ignoring their own character)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char }
	local result = workspace:Raycast(root.Position + Vector3.new(0, 200, 0), Vector3.new(0, -400, 0), params)

	local pivot = char:GetPivot()
	if result then
		-- keep the character's facing direction, move onto the surface
		char:PivotTo(CFrame.new(result.Position + Vector3.new(0, 4, 0)) * (pivot - pivot.Position))
	else
		-- no ground above: lift straight up out of whatever the player is wedged in
		char:PivotTo(pivot + Vector3.new(0, 8, 0))
	end

	hint(player, "Unstuck used - moved to the nearest open ground above you.", "info")
end)

print("[UnstuckService] Active - ward unstuck button (30s cooldown)")