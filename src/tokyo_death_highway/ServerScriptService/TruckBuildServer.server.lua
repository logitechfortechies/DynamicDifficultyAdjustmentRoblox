--!nocheck
-- TruckBuildServer (ServerScriptService, Tokyo Death Highway only, Dec 23 2026)
-- A run starts with the truck in pieces (Alex, Dec 26: "you have to assemble everything"): four wheels, four doors, the bonnet, the battery
-- and the roof gun lie round it. Bring each one over (cargo: ConvoyVehicleService, hands: HandWork) and bolt it on. Nobody drives before that,
-- and the day does not start to run out either (HighwayDirector reads Truck_Need).
--   workspace.Truck_Need   "WheelFL,DoorFR,..." while something is missing, nil when it is done
--   workspace.Truck_SkipBuild = true   leaves the truck whole (tests)
-- The pieces are the truck's own meshes; only the battery and the stands are new (Tools\ward_kit\cargo_kit.py, CK_Shop).
local Players, RS, SS = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local HG = RS:WaitForChild("HorrorGame")
local PlaceConfig = require(HG:WaitForChild("Modules"):WaitForChild("PlaceConfig"))
if PlaceConfig.matchMode() ~= "Endless" and workspace:GetAttribute("PlaceMode") ~= "Endless" then return end
if workspace:GetAttribute("Truck_SkipBuild") then return end
workspace:SetAttribute("Truck_Need", "?") -- closed until we know the truck is whole

local api = SS:WaitForChild("GameHooks"):WaitForChild("ConvoyServiceAPI", 30)
local cargo = workspace:WaitForChild("HighwayCargo", 30)
local kits = SS:FindFirstChild("HighwayTemplates")
local gameHint = HG.Remotes:FindFirstChild("GameHint")
if not api or not cargo then workspace:SetAttribute("Truck_Need", nil) return end

local hmv
for _ = 1, 120 do
	hmv = api:Invoke("GetHMV")
	if hmv then break end
	task.wait(0.25)
end
local ch = hmv and hmv:FindFirstChild("Chassis")
if not ch then workspace:SetAttribute("Truck_Need", nil) return end

-- piece: which of the truck's models, what it is called, how it is carried, where it lies beside the truck (x = right, z = back; flat = on its side)
local PIECES = {
	{ id = "WheelFL", model = "WheelFL", label = "Front wheel", verb = "Roll it", kind = "roll", slow = 0.88, x = -13, z = -8, turn = 25 },
	{ id = "WheelFR", model = "WheelFR", label = "Front wheel", verb = "Roll it", kind = "roll", slow = 0.88, x = 13, z = -9, turn = -35 },
	{ id = "WheelRL", model = "WheelRL", label = "Rear wheel", verb = "Roll it", kind = "roll", slow = 0.88, x = -13, z = 11, turn = 70 },
	{ id = "WheelRR", model = "WheelRR", label = "Rear wheel", verb = "Roll it", kind = "roll", slow = 0.88, x = 13, z = 13, turn = -60 },
	{ id = "DoorFL", model = "DoorFL", label = "Front door", verb = "Pick up", slow = 0.9, x = -15, z = -2, turn = 70, flat = true },
	{ id = "DoorFR", model = "DoorFR", label = "Driver's door", verb = "Pick up", slow = 0.9, x = 15, z = -2, turn = 110, flat = true },
	{ id = "DoorRL", model = "DoorRL", label = "Rear door", verb = "Pick up", slow = 0.9, x = -16, z = 5, turn = 20, flat = true },
	{ id = "DoorRR", model = "DoorRR", label = "Rear door", verb = "Pick up", slow = 0.9, x = 16, z = 6, turn = -15, flat = true },
	{ id = "Battery", label = "Battery", verb = "Pick up", x = 9, z = -16, turn = 20, at = CFrame.new(-2.7, 3.55, -0.5) },
	{ id = "Hood", model = "Hood", label = "Bonnet", verb = "Pick up", slow = 0.8, x = -8, z = -18.5, turn = 12, reach = Vector3.new(4.6, 5.2, -7) },
	{ id = "RoofGun", model = "TurretGun", label = "Roof gun", verb = "Pick up", slow = 0.8, x = 6, z = 18, turn = 80, across = true, work = "load", reach = Vector3.new(4.5, 6.9, 0.6) },
}
local frame = ch.CFrame * (ch:GetAttribute("ChToVeh") or CFrame.new()) -- vehicle space: ground point, front = -Z
local need, total = {}, #PIECES

local function publish()
	local l = {}
	for _, p in ipairs(PIECES) do if need[p.id] then l[#l + 1] = p.id end end
	workspace:SetAttribute("Truck_Total", total)
	workspace:SetAttribute("Truck_Need", #l > 0 and table.concat(l, ",") or nil)
end
local function shown(p, on)
	for _, m in ipairs(p.meshes) do
		m[1].Transparency = on and m[2] or 1
		for _, d in ipairs(m[1]:GetChildren()) do -- the flag and the number come off with the door
			if d:IsA("Decal") then d.Transparency = on and 0 or 1 elseif d:IsA("SurfaceGui") then d.Enabled = on end
		end
	end
end
local function boxOf(parts, f)
	local lo, hi = Vector3.one * 1e5, Vector3.one * -1e5
	for _, b in ipairs(parts) do
		local cf, h = f:ToObjectSpace(b.CFrame), b.Size / 2
		local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
		local e = Vector3.new(math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(l.X) * h.Z, math.abs(r.Y) * h.X + math.abs(u.Y) * h.Y + math.abs(l.Y) * h.Z,
			math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(l.Z) * h.Z)
		lo, hi = lo:Min(cf.Position - e), hi:Max(cf.Position + e)
	end
	return lo, hi
end
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude

-- the loose copy: same meshes round an upright grab box
local function loose(p)
	local m = Instance.new("Model")
	m.Name = "Cargo_Part_" .. p.id
	local root = Instance.new("Part")
	root.Name, root.Transparency, root.CastShadow = "Root", 1, false
	if p.model then
		local src = {}
		for _, x in ipairs(p.meshes) do src[#src + 1] = x[1] end
		local lo, hi = boxOf(src, frame)
		root.Size, root.CFrame = hi - lo, frame * CFrame.new((lo + hi) / 2)
		for _, x in ipairs(p.meshes) do
			local c = x[1]:Clone()
			for _, d in ipairs(c:GetChildren()) do
				if d:IsA("Decal") then d.Transparency = 0 elseif d:IsA("SurfaceGui") then d.Enabled = true elseif not d:IsA("SurfaceAppearance") then d:Destroy() end
			end
			c.Transparency, c.Anchored, c.CanCollide, c.CanTouch, c.CanQuery = x[2], true, false, false, false
			c.Parent = m
		end
	else
		local t = kits and kits:FindFirstChild("TDH_" .. p.id)
		if not t then root:Destroy() m:Destroy() return nil end
		local c = t:Clone()
		root.Size, root.CFrame = c.PrimaryPart.Size, c.PrimaryPart.CFrame
		for _, d in ipairs(c:GetChildren()) do
			if d ~= c.PrimaryPart then
				for _, w in ipairs(d:GetChildren()) do if w:IsA("WeldConstraint") then w:Destroy() end end
				d.Anchored, d.CanQuery = true, false
				d.Parent = m
			end
		end
		c:Destroy()
	end
	root.Anchored, root.CanCollide, root.CanTouch = true, true, false
	root.Parent = m
	m.PrimaryPart = root
	m:SetAttribute("CargoType", "Part_" .. p.id)
	m:SetAttribute("CargoLabel", p.label)
	m:SetAttribute("CarrySlow", p.slow)
	m:SetAttribute("CarryKind", p.kind)
	local s = root.Size
	m:SetAttribute("CarryCF", p.kind == "roll" and CFrame.new(0, s.Y / 2 - 2.95, -(s.Y / 2 + 0.55))
		or p.across and CFrame.new(0, -0.35, -(0.75 + s.X / 2)) * CFrame.Angles(0, math.rad(90), 0)
		or s.X < s.Z and CFrame.new(0, -0.1, -(0.75 + s.X / 2)) * CFrame.Angles(0, math.rad(90), 0)
		or CFrame.new(0, -0.45, -(0.72 + s.Z / 2)))
	local pr = Instance.new("ProximityPrompt")
	pr.Name, pr.ActionText, pr.ObjectText = "CargoPrompt", p.verb, p.label
	pr.HoldDuration, pr.MaxActivationDistance, pr.RequiresLineOfSight = 0.35, 9, false
	pr:SetAttribute("HandWork", "take")
	pr.Parent = root
	return m
end
-- somewhere free on the ground near where it belongs
local function lay(p, m)
	local s = m.PrimaryPart.Size
	local turn = CFrame.Angles(0, math.rad(p.turn or 0), 0)
	local tip = p.flat and CFrame.Angles(0, 0, math.rad(90)) or CFrame.new()
	local h = p.flat and s.X or s.Y
	rp.FilterDescendantsInstances = { m, hmv }
	local op = OverlapParams.new()
	op.FilterType, op.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { m, workspace.Terrain }
	for ring = 0, 5 do
		for k = 0, ring == 0 and 0 or 7 do
			local a = k / 8 * math.pi * 2
			local lx, lz = p.x + math.cos(a) * ring * 3, p.z + math.sin(a) * ring * 3
			local w = frame * Vector3.new(lx, 0, lz)
			local x, z = w.X, w.Z
			local r_ = math.max(s.X, s.Z) / 2
			local hit = workspace:Raycast(Vector3.new(x, 40, z), Vector3.new(0, -60, 0), rp)
			if hit and math.abs(hit.Position.Y - frame.Position.Y) < 1.2 and (math.abs(lx) > 5.4 + r_ or math.abs(lz) > 11 + r_) then -- not under the truck
				local at = CFrame.new(hit.Position + Vector3.new(0, h / 2 + 0.04, 0)) * turn
				local busy = false
				for _, b in ipairs(workspace:GetPartBoundsInBox(at + Vector3.new(0, 0.6, 0), Vector3.new(math.max(s.X, s.Z), h, math.max(s.X, s.Z)), op)) do
					if b.CanCollide and b.Transparency < 1 then busy = true break end
				end
				if not busy then m:PivotTo(at * tip) return end
			end
		end
	end
	m:PivotTo(CFrame.new((frame * Vector3.new(p.x, h / 2, p.z))) * turn * tip)
end

local stands = Instance.new("Folder")
stands.Name = "TruckStands"
stands.Parent = workspace
local function sound(id, pos, vol)
	local a = Instance.new("Attachment")
	a.Parent = workspace.Terrain
	a.WorldPosition = pos
	local s = Instance.new("Sound")
	s.SoundId, s.Volume, s.RollOffMaxDistance = "rbxassetid://" .. id, vol, 90
	s.Parent = a
	s:Play()
	game:GetService("Debris"):AddItem(a, 5)
end

local function fitted(p, player)
	if not need[p.id] then return end
	if not api:Invoke("TakeCarried", player, "Part_" .. p.id) then return end
	need[p.id] = nil
	p.prompt.Parent:Destroy()
	if p.meshes then shown(p, true) end
	if p.stand then p.stand:Destroy() end
	sound(9118046636, p.goal.Position, 0.8)
	publish()
	if next(need) == nil then
		hmv:SetAttribute("Unbuilt", nil)
		stands:Destroy()
		if gameHint then gameHint:FireAllClients("The truck is ready. Get in.", "info") end
	end
end

for _, p in ipairs(PIECES) do
	if p.model then
		p.meshes = {}
		local src = hmv:FindFirstChild(p.model)
		for _, d in ipairs(src and src:GetChildren() or {}) do
			if d:IsA("BasePart") and d.Name ~= "Pivot" then table.insert(p.meshes, { d, d.Transparency }) end
		end
	end
	local m = (not p.model or #p.meshes > 0) and loose(p) or nil
	if m then
		p.goal = p.model and m.PrimaryPart.CFrame or frame * p.at -- where it belongs, in the loose piece's own frame
		need[p.id] = true
		if p.meshes then shown(p, false) end
		if p.kind == "roll" then
			local t = kits and kits:FindFirstChild("TDH_JackStand")
			if t then
				local s = t:Clone()
				local v = frame:PointToObjectSpace(p.goal.Position)
				s:PivotTo(frame * CFrame.new(v.X - math.sign(v.X) * 1.15, s.PrimaryPart.Size.Y / 2, v.Z))
				s.Parent = stands
				p.stand = s
			end
		end
		local at = Instance.new("Attachment")
		at.Name = "Fit_" .. p.id
		at.CFrame = ch.CFrame:ToObjectSpace(p.reach and frame * CFrame.new(p.reach) or p.goal)
		at.Parent = ch
		local pr = Instance.new("ProximityPrompt")
		pr.Name, pr.ActionText, pr.ObjectText = "FitPart", p.work == "load" and "Lift it up" or "Bolt it on", p.label
		pr.HoldDuration, pr.MaxActivationDistance, pr.RequiresLineOfSight = p.work == "load" and 1.1 or 1.2, 9, false
		pr:SetAttribute("Part", p.id)
		pr:SetAttribute("HandWork", p.work or "fit")
		pr.Parent = at
		p.prompt = pr
		pr.Triggered:Connect(function(plr) fitted(p, plr) end)
		p.loose = m
		lay(p, m)
		m.Parent = cargo
	end
end
total = 0
for _ in pairs(need) do total += 1 end
if total == 0 then workspace:SetAttribute("Truck_Need", nil) stands:Destroy() return end
hmv:SetAttribute("Unbuilt", true)
publish()

-- a piece that is gone (the road was rebuilt, somebody left with it, it was thrown off the map) comes back
while next(need) do
	task.wait(4)
	for _, p in ipairs(PIECES) do
		if need[p.id] then
			local m = p.loose
			local r = m and m.Parent and m.PrimaryPart
			if not r or (not m:GetAttribute("CarriedBy") and (r.Position - ch.Position).Magnitude > 130) then
				if m then m:Destroy() end
				if p.meshes then shown(p, true) end
				m = loose(p)
				if p.meshes then shown(p, false) end
				if m then p.loose = m lay(p, m) m.Parent = cargo end
			end
		end
	end
end
