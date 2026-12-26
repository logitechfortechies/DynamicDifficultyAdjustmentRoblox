--!nocheck
-- VoidGuard (Script, ServerScriptService, Highway and Ward: keep identical) - Dec 23 2026
-- Nobody falls out of the world. Remembers the last solid ground each player stood on; when somebody drops far
-- below it with nothing underneath, they are put back there (or beside the truck when that ground is gone).
local Players = game:GetService("Players")
local DROP = 40       -- studs under the last good ground
local LOOK = 260      -- how far down there may still be something to land on

local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
rp.RespectCanCollide = true
local function under(pos, depth, skip)
	rp.FilterDescendantsInstances = skip
	return workspace:Raycast(pos + Vector3.new(0, 1, 0), Vector3.new(0, -depth, 0), rp)
end

local good = {} -- player -> { cf, since }
workspace:GetAttributeChangedSignal("Highway_KmOffset"):Connect(function() table.clear(good) end) -- the world was moved back to zero

local function truck()
	local vf = workspace:FindFirstChild("Vehicles")
	local v = vf and vf:FindFirstChild("TLN_HMV")
	return v and (v:FindFirstChild("Chassis") or v.PrimaryPart), v
end

local function rescue(p, char, root, skip)
	local g = good[p]
	local cf = g and under(g.cf.Position, 12, skip) and g.cf
	if not cf then
		local ch = truck()
		if ch then
			for _, off in ipairs({ Vector3.new(-9, 3, 0), Vector3.new(9, 3, 0), Vector3.new(0, 3, 16) }) do
				local at = (ch.CFrame * CFrame.new(off)).Position
				local hit = under(at + Vector3.new(0, 4, 0), 24, skip)
				if hit then cf = CFrame.new(hit.Position + Vector3.new(0, 3.2, 0)) break end
			end
		end
	end
	if not cf then
		local s = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
		cf = s and s.CFrame + Vector3.new(0, 4, 0) or CFrame.new(0, 12, 0)
	end
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	char:PivotTo(cf + Vector3.new(0, 0.6, 0))
	warn(("[VoidGuard] %s fell out of the world at %s and was put back"):format(p.Name, tostring(root.Position)))
end

local function eachPlayer(now)
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if root and hum and hum.Health > 0 and not hum.SeatPart and not root.Anchored then
			local skip = { char }
			local g = good[p]
			local hit = under(root.Position, 7, skip)
			if hit and hit.Instance.Anchored and math.abs(root.AssemblyLinearVelocity.Y) < 6 then
				if not g or now - g.since > 0.5 then good[p] = { cf = CFrame.new(root.Position) * root.CFrame.Rotation, since = now } end
			elseif root.AssemblyLinearVelocity.Y < -25 and ((g and root.Position.Y < g.cf.Y - DROP) or (not g and root.Position.Y < -60)) and not under(root.Position, LOOK, skip) then
				rescue(p, char, root, skip)
			end
		end
	end
end

Players.PlayerRemoving:Connect(function(p) good[p] = nil end)
while true do
	task.wait(0.25)
	local ok, err = pcall(eachPlayer, os.clock())
	if not ok then warn("[VoidGuard] " .. tostring(err)) end
end
