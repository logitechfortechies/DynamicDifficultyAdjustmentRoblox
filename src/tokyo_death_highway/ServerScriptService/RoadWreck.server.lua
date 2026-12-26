--!nocheck
-- RoadWreck (ServerScriptService, Tokoyo Death Highway only, Dec 26 2026): what a vehicle does to the things on the road.
-- The truck throws cars aside and knocks lamps, poles and small things over; a tank rolls over the cars and takes the guard rails too.
-- Nothing here comes back: the road is laid again with every loop. The falling is drawn by RoadWreckClient (attributes Fall, FallAt).
--   _G.TLN_RoadBlast(pos, radius, power)   shells and rockets (DestructionService)
-- Anything with a prompt on it, or with somebody beside it, stays where it is: the people on this road need their things.
local RS, RunService = game:GetService("ReplicatedStorage"), game:GetService("RunService")
local HG = RS:WaitForChild("HorrorGame")
local PlaceConfig = require(HG:WaitForChild("Modules"):WaitForChild("PlaceConfig"))
if PlaceConfig.matchMode() ~= "Endless" and workspace:GetAttribute("PlaceMode") ~= "Endless" then return end
local root = workspace:WaitForChild("HighwayChunks", 60)
if not root then return end
local Kind = require(HG.Modules:WaitForChild("RoadKind"))
local V3 = Vector3.new
local fx = HG:WaitForChild("Remotes"):FindFirstChild("RoadWreckFx") or Instance.new("RemoteEvent")
fx.Name, fx.Parent = "RoadWreckFx", HG.Remotes
local op = OverlapParams.new()
op.FilterType, op.FilterDescendantsInstances, op.MaxParts = Enum.RaycastFilterType.Include, { root }, 160
local rnd = Random.new()
local last = setmetatable({}, { __mode = "k" })

local keep = Kind.keep
local function open(m) for _, p in ipairs(m:GetDescendants()) do if p:IsA("BasePart") then p.CanCollide, p.CanQuery, p.CanTouch = false, false, false end end end
local function fall(m, dir)
	if m:GetAttribute("Fall") then return end
	open(m)
	m:SetAttribute("Fall", dir)
	m:SetAttribute("FallAt", workspace:GetServerTimeNow())
end
local function flatten(m, fire)
	if m:GetAttribute("Flat") then return end
	m:SetAttribute("Flat", true)
	local base = m:GetPivot()
	open(m)
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then
			local l = base:ToObjectSpace(p.CFrame)
			p.CFrame = base * CFrame.new(l.X, l.Y * 0.42, l.Z) * l.Rotation
			local up = math.abs(l.UpVector.Y) > 0.7 and V3(1, 0.42, 1) or math.abs(l.RightVector.Y) > 0.7 and V3(0.42, 1, 1) or V3(1, 1, 0.42)
			p.Size *= up
			if not p:IsA("MeshPart") or p.Transparency < 1 then p.Color = p.Color:Lerp(Color3.new(0.1, 0.095, 0.09), fire and 0.7 or 0.2) end
		end
	end
	fx:FireAllClients("wreck", base.Position + V3(0, 2, 0), fire)
end
-- the truck: aside, turning, a little hop, and out of its way
local function throwCar(m, dir, sp, at)
	if os.clock() - (last[m] or 0) < 0.5 then return end
	last[m] = os.clock()
	local a = m:GetPivot()
	local side = V3(-dir.Z, 0, dir.X)
	local off = (a.Position - at):Dot(side)
	local s = off >= 0 and 1 or -1
	local b = CFrame.new(a.Position + side * s * math.clamp(12.5 - math.abs(off), 2, 12.5) + dir * math.clamp(sp * 0.22, 3, 15)) * CFrame.Angles(0, math.rad(rnd:NextNumber(18, 55)) * -s, 0) * a.Rotation
	local t0, dur = os.clock(), 0.55
	fx:FireAllClients("hit", a.Position + V3(0, 2, 0), sp)
	task.spawn(function()
		while m.Parent do
			local k = math.min((os.clock() - t0) / dur, 1)
			local e = 1 - (1 - k) ^ 2
			m:PivotTo(a:Lerp(b, e) + V3(0, math.sin(k * math.pi) * math.clamp(sp / 40, 0.2, 1.4), 0))
			if k >= 1 then break end
			RunService.Heartbeat:Wait()
		end
	end)
	if _G.ReportEnemyNoise then pcall(_G.ReportEnemyNoise, a.Position, 150) end
end

local function step()
	local f = workspace:FindFirstChild("Vehicles")
	for _, v in ipairs(f and f:GetChildren() or {}) do
		local ch = v:IsA("Model") and v:FindFirstChild("Chassis")
		if ch and not ch.Anchored then
			local vel = ch.AssemblyLinearVelocity * V3(1, 0, 1)
			local sp = vel.Magnitude
			local seat = v:FindFirstChild("Seats") and v.Seats:FindFirstChild("DriveSeat")
			local th = seat and seat:IsA("VehicleSeat") and seat.Throttle or 0
			local push = sp <= 5 and th ~= 0 -- the nose against something and the foot down
			if sp > 5 or push then
				local dir = push and (ch.CFrame.LookVector * V3(1, 0, 1)).Unit * th or vel.Unit
				local heavy = v:GetAttribute("Tracked") == true
				if push then sp = 12 end
				local size = v:GetAttribute("CrushBox") or V3(11, 8, 22)
				local at = CFrame.lookAt(ch.Position + dir * (size.Z * 0.5 + sp * 0.1), ch.Position + dir * 100) + V3(0, 2, 0)
				local done = {}
				for _, p in ipairs(workspace:GetPartBoundsInBox(at, V3(size.X, size.Y, 4 + sp * 0.26), op)) do
					local m = p.CanCollide and Kind.model(p, root)
					if m and not done[m] then
						done[m] = true
						local k = Kind.of(m)
						if k and Kind.breaks(k, sp, heavy) and not keep(m) then
							if k == "car" then if heavy then flatten(m) else throwCar(m, dir, sp, ch.Position) end
							else fall(m, dir) if _G.ReportEnemyNoise and k ~= "small" then pcall(_G.ReportEnemyNoise, ch.Position, 90) end end
						end
					end
				end
			end
		end
	end
end
_G.TLN_RoadBlast = function(pos, radius, power)
	local done = {}
	for _, p in ipairs(workspace:GetPartBoundsInRadius(pos, radius * 0.8, op)) do
		local m = Kind.model(p, root)
		if m and not done[m] then
			done[m] = true
			local k = Kind.of(m)
			if k and not keep(m) then
				local d = (m:GetPivot().Position - pos) * V3(1, 0, 1)
				d = d.Magnitude > 0.1 and d.Unit or V3(1, 0, 0)
				if k == "car" then if (power or 0) >= 300 then flatten(m, true) end
				elseif k ~= "tree" or (power or 0) >= 300 then fall(m, d) end
			end
		end
	end
end
while true do
	task.wait(0.08)
	local ok, e = pcall(step)
	if not ok then warn("[RoadWreck] " .. tostring(e)) task.wait(3) end
end
