-- UnstuckService (server): handles the UNSTUCK HUD button.
--   Nudges the character upward to free it from geometry; if it hasn't moved
--   after a couple of seconds (still wedged), respawns the character instead.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local HG = RS:FindFirstChild("HorrorGame")
if not HG then return end
local Remotes = HG:FindFirstChild("Remotes")
if not Remotes then return end

local remote = Remotes:FindFirstChild("Unstuck")
if not remote then
	remote = Instance.new("RemoteEvent")
	remote.Name = "Unstuck"
	remote.Parent = Remotes
end

local COOLDOWN = 30
local lastUse = {}

remote.OnServerEvent:Connect(function(player)
	local now = os.clock()
	if lastUse[player] and now - lastUse[player] < COOLDOWN then return end

	local character = player.Character
	if not character then return end
	local hrp = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not hrp or not humanoid or humanoid.Health <= 0 then return end

	lastUse[player] = now

	-- Nudge upward and kill residual velocity so physics can settle.
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.CFrame = hrp.CFrame + Vector3.new(0, 4, 0)

	local posAtNudge = hrp.Position
	task.delay(2, function()
		local char = player.Character
		if not char then return end
		local h = char:FindFirstChild("HumanoidRootPart")
		local hu = char:FindFirstChildOfClass("Humanoid")
		-- Still wedged in the same spot (and alive): fall back to a respawn.
		if h and hu and hu.Health > 0 and (h.Position - posAtNudge).Magnitude < 2 then
			player:LoadCharacter()
		end
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	lastUse[player] = nil
end)