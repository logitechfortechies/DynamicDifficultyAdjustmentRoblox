--!nocheck
-- StanceServer (Script, ServerScriptService, all places) - Dec 26 2026: crouched or lying down, as the player's client says; everybody else reads
-- the attributes Stance (0, 1, 2) and Crouching on the character: enemies and soldiers (noticed later, no noise), blasts, rounds.
local Players = game:GetService("Players")
local remotes = game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Remotes")
local remote = remotes:FindFirstChild("Stance") or Instance.new("RemoteEvent")
remote.Name, remote.Parent = "Stance", remotes
local last = {}
remote.OnServerEvent:Connect(function(p, n, lean)
	if type(n) ~= "number" or (n ~= 0 and n ~= 1 and n ~= 2) then return end
	local now, l = os.clock(), last[p] or { 0, 14 }
	l[2] = math.min(14, l[2] + (now - l[1]) * 8)
	l[1] = now
	last[p] = l
	if l[2] < 1 then return end
	l[2] -= 1
	local ch = p.Character
	local h = ch and ch:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 then return end
	if h.SeatPart then n = 0 end
	lean = (n < 2 and not h.SeatPart and (lean == 1 or lean == -1)) and lean or nil -- (Dec 26 2026) round a corner while aiming
	ch:SetAttribute("Lean", lean)
	ch:SetAttribute("Stance", n > 0 and n or nil)
	ch:SetAttribute("Crouching", n > 0 and true or nil)
end)
Players.PlayerRemoving:Connect(function(p) last[p] = nil end)
