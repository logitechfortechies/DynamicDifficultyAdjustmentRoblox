--!nocheck
-- AircraftService (server, match places; Dec 11 2026, all helicopters Dec 26 2026)
-- Every part in Workspace.AircraftSpawns (attributes Vehicle, Nation) gets a helicopter of VehicleData.AIR.
--   * Seats through prompts. The pilot's machine flies it (network owner): AircraftClient works out the forces (Chassis.FlightForce, FlightRot).
--   * All guns are mounts (MountedGunService): rockets and missiles of the pilot, the cannon under the nose, the door guns.
--   * Health: ArmourService (WarHP). Crashes, rotor strikes and leaving the area hurt it. Shot down, it spins to the ground and blows up there.
--   * Rotor speed lives here: the engine needs time to spool up; without an engine the air on the way down keeps the rotor turning (autorotation).
--   * On its pad (or by an ammo box) it takes on fuel and rounds and is repaired.
--   * The pilot gone: with people aboard it holds its place in the air, empty it comes down by itself.
--   Attributes: WarHP, WarMaxHP, Fuel, FuelMax, Engine, RPM, AGL, Home, Pilot, Arming, OutOfBounds, Mod_Engine, Mod_Tail, Nation, Wreck
--   _G.TLN_AdminSpawnAircraft(pos, name, facePos, nation, once)
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local SS = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")
local PhysicsService = game:GetService("PhysicsService")
local Debris = game:GetService("Debris")

local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
if not require(Modules:WaitForChild("PlaceConfig")).isMatch() then return end
local T = require(Modules:WaitForChild("GunshipTune"))
local VData = require(Modules:WaitForChild("VehicleData"))
local OLD = { TLN_Raijin = "TLN_Blackhawk", TLN_Kestrel = "TLN_Blackhawk" } -- names from before
local Safety = require(SS:WaitForChild("VehicleSafety"))
local templates = HG:WaitForChild("Vehicles")
local spawns = workspace:FindFirstChild("AircraftSpawns") or Instance.new("Folder")
spawns.Name, spawns.Parent = "AircraftSpawns", workspace
local folder = workspace:FindFirstChild("Vehicles") or Instance.new("Folder")
folder.Name = "Vehicles"
folder.Parent = workspace

for _, g in ipairs({ "Vehicle", "Riders", "PlayerBody", "Aircraft", "MapEdge", "RagdollLimb", "DeadBody" }) do pcall(function() if not PhysicsService:IsCollisionGroupRegistered(g) then PhysicsService:RegisterCollisionGroup(g) end end) end
PhysicsService:CollisionGroupSetCollidable("Vehicle", "Riders", false)
-- the invisible walls round the map stop people and trucks. In the air there is no wall: the wind pushes you back (GunshipTune.BOUNDS)
for _, g in ipairs({ "Riders", "RagdollLimb", "DeadBody", "MapEdge" }) do PhysicsService:CollisionGroupSetCollidable("Aircraft", g, false) end
PhysicsService:CollisionGroupSetCollidable("Riders", "MapEdge", false)
for _, p in ipairs(require(Modules:WaitForChild("MountedGunData")).edges()) do p.CollisionGroup = "MapEdge" end
PhysicsService:CollisionGroupSetCollidable("Riders", "Riders", false)

local Remotes = HG:WaitForChild("Remotes")
local control = Remotes:FindFirstChild("GunshipControl") or Instance.new("RemoteEvent")
control.Name = "GunshipControl"
control.Parent = Remotes
local fx = Remotes:FindFirstChild("GunshipFx") or Instance.new("RemoteEvent")
fx.Name = "GunshipFx"
fx.Parent = Remotes
local boardRemote = Remotes:FindFirstChild("VehicleBoard") or Instance.new("RemoteEvent") -- getting in and out is drawn by VehicleBoarding
boardRemote.Name, boardRemote.Parent = "VehicleBoard", Remotes
local function seatOffset(seat, r)
	local w = seat:FindFirstChild("SeatWeld")
	if w and w:IsA("Weld") then return w.C0 * w.C1:Inverse() end
	return seat.CFrame:ToObjectSpace(r.CFrame)
end

local function now() return workspace:GetServerTimeNow() end
local live = {} -- model -> state

local function setGroup(char, group)
	if group == "Default" and Players:GetPlayerFromCharacter(char) then group = "PlayerBody" end -- (ragdoll 1)
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") then d.CollisionGroup = group end
	end
end

local function canEnter(p)
	local char = p.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return p:GetAttribute("InGame") == true and hum and hum.Health > 0 and not hum.SeatPart
		and char:GetAttribute("Downed") ~= true and p:GetAttribute("Extracting") == nil and p:GetAttribute("CarryingCargo") == nil, hum
end

local function frameOf(m)
	local ch = m:FindFirstChild("Chassis")
	local t = ch and ch:GetAttribute("ChToVeh")
	if typeof(t) == "CFrame" then return ch.CFrame * t end
	return m:GetPivot()
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local function groundBelow(m, pos)
	local ex = { m, workspace:FindFirstChild("Enemies"), workspace:FindFirstChild("Allies"), workspace:FindFirstChild("GunshipFX"), workspace:FindFirstChild("VehicleFX") }
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(ex, p.Character) end end
	rayParams.FilterDescendantsInstances = ex
	local hit = workspace:Raycast(pos, Vector3.new(0, -600, 0), rayParams)
	return hit and hit.Position.Y or (pos.Y - 600)
end

---------------------------------------------------------------------------- build
local function build(sp)
	local name = sp:GetAttribute("Vehicle") or "TLN_Blackhawk"
	name = OLD[name] or name
	local D = VData.AIR[name]
	local t = D and templates:FindFirstChild(name)
	if not t then warn("[AircraftService] no template " .. tostring(name)) return end
	local m = t:Clone()
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	m:SetAttribute("Spawn", sp.Name)
	m:SetAttribute("CamDist", D.cam.dist) m:SetAttribute("CamHeight", D.cam.height) m:SetAttribute("CamPitch", D.cam.pitch)
	local ch = m:WaitForChild("Chassis")
	ch.RootPriority = 10
	ch.Massless = false
	ch.CollisionGroup = "Aircraft"
	local cols = m:FindFirstChild("Colliders")
	local function weld(a, b)
		local w = Instance.new("WeldConstraint")
		w.Part0 = a
		w.Part1 = b
		w.Parent = b
	end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d ~= ch then
			local pm = d.Parent
			local moving = pm:IsA("Model") and pm ~= m and pm:GetAttribute("Kind")
			local isCol = pm == cols
			d.Anchored = false
			d.Massless = (not isCol) or d.Name == "RotorDisc"
			if isCol then
				d.CanCollide = true
				d.CanTouch = true
				d.CollisionGroup = "Aircraft"
			else
				d.CanCollide = false
				d.CanTouch = false
			end
			if moving and d == pm.PrimaryPart then
				local p0 = ch
				local pp = pm:GetAttribute("ParentPart")
				local pmm = pp and m:FindFirstChild(pp)
				if pmm and pmm.PrimaryPart then p0 = pmm.PrimaryPart end
				local mo = Instance.new("Motor6D")
				mo.Name = "Motor_" .. pm.Name
				mo.Part0 = p0
				mo.Part1 = d
				mo.C0 = p0.CFrame:ToObjectSpace(d.CFrame)
				mo.Parent = ch
			elseif moving then
				weld(pm.PrimaryPart, d)
			else
				weld(ch, d)
			end
		end
	end
	for _, s in ipairs(m.Seats:GetChildren()) do
		s.Disabled = false
		s.CanTouch = false
	end
	local chToVeh = ch.CFrame:Inverse() -- template: vehicle space = world
	for _, q in ipairs(D.prompts) do
		local pd = { name = q[1], text = q[2], pos = q[3], seats = q[4] }
		local at = Instance.new("Attachment")
		at.Name = "Prompt_" .. pd.name
		at.CFrame = chToVeh * CFrame.new(pd.pos)
		at.Parent = ch
		local pr = Instance.new("ProximityPrompt")
		pr.Name = "VehiclePrompt"
		pr.ActionText = pd.text
		pr.ObjectText = D.name
		pr.HoldDuration = 0.3
		pr.MaxActivationDistance = 10
		pr.RequiresLineOfSight = false
		pr.KeyboardKeyCode = Enum.KeyCode.F -- (E works too: VehicleDoor)
		pr:SetAttribute("Seats", table.concat(pd.seats, ","))
		pr.Parent = at
	end
	m:SetAttribute("Fuel", D.fly.fuel)
	m:SetAttribute("FuelMax", D.fly.fuel)
	m:SetAttribute("RPM", 0)
	m:SetAttribute("Engine", false)
	m:SetAttribute("Home", sp.Position)
	m:SetAttribute("Nation", sp:GetAttribute("Nation") or D.nation)
	task.spawn(function() -- VehicleService may still be starting
		for _ = 1, 100 do if _G.TLN_PaintVehicle then break end task.wait(0.1) end
		if _G.TLN_PaintVehicle and m.Parent then _G.TLN_PaintVehicle(m, m:GetAttribute("Nation")) end
	end)
	m:PivotTo(sp.CFrame)
	ch:SetAttribute("ChToVeh", ch.CFrame:ToObjectSpace(m.PrimaryPart.CFrame))
	ch.Anchored = true
	m.Parent = folder
	return m
end

---------------------------------------------------------------------------- damage / destruction
local function riders(m)
	local list = {}
	for _, s in ipairs(m.Seats:GetChildren()) do
		if s.Occupant then table.insert(list, s.Occupant) end
	end
	return list
end

local function damage(st, amount, why)
	local m = st.model
	if st.dead or amount <= 0 or not m:GetAttribute("WarHP") then return end
	m:SetAttribute("LastDamage", why)
	if _G.TLN_VehicleHurt then _G.TLN_VehicleHurt(m, amount, nil, "crash") end
end
-- shot down (ArmourService set Wreck and threw the crew out): it turns round itself, falls, and goes up where it lands
local function down(st)
	if st.dead then return end
	st.dead = true
	local m = st.model
	m:SetAttribute("Destroyed", true)
	m:SetAttribute("Engine", false)
	m:SetAttribute("Pilot", nil)
	local ch = m:FindFirstChild("Chassis")
	if not ch then return end
	for _, n in ipairs({ "FlightForce", "FlightRot" }) do local c = ch:FindFirstChild(n) if c then c.Enabled = false end end
	ch.Anchored = false
	pcall(function() ch:SetNetworkOwner(nil) end)
	local high = (m:GetAttribute("AGL") or 0) > 8
	if high then
		local f = Instance.new("VectorForce") -- it does not drop like a stone: the rotor still brakes a little
		f.Attachment0, f.RelativeTo, f.ApplyAtCenterOfMass, f.Force, f.Parent = ch:FindFirstChild("FlightAtt"), Enum.ActuatorRelativeTo.World, true, Vector3.new(0, ch.AssemblyMass * workspace.Gravity * 0.72, 0), ch
		ch.AssemblyAngularVelocity = Vector3.new(math.random(-10, 10) / 20, 3.4, math.random(-10, 10) / 20)
		task.spawn(function()
			local t0 = os.clock()
			while m.Parent and os.clock() - t0 < 14 do
				local v = ch.AssemblyLinearVelocity.Y
				task.wait(0.05)
				if os.clock() - t0 > 0.5 and (ch.AssemblyLinearVelocity.Y - v > 16 or groundBelow(m, ch.Position) > ch.Position.Y - 6) then break end
			end
			f:Destroy()
			if m.Parent and _G.TLN_Explode then pcall(_G.TLN_Explode, ch.Position, { radius = 22, damage = 300, building = 700, hurtPlayers = 70, kind = "missile", noise = 400 }) end
			task.delay(4, function() if ch.Parent then ch.Anchored = true end end)
		end)
	end
end

---------------------------------------------------------------------------- seats
local function exitPoint(st, seat, char)
	local m = st.model
	local frame = frameOf(m)
	local side = (seat.Position - frame.Position):Dot(frame.RightVector) > 0 and "R" or "L"
	if (m:GetAttribute("AGL") or 0) > 6 then
		-- bailing out: just outside the door, wherever it is
		local p = frame * Vector3.new(side == "R" and 8 or -8, 4, -12)
		return CFrame.new(p)
	end
	local h = st.data.half
	return (Safety.exitCFrame(m, frame, seat, char, { L = Vector3.new(-h.X - 3.4, 0, seat.Position.Y > -1e9 and frame:PointToObjectSpace(seat.Position).Z or -10), R = Vector3.new(h.X + 3.4, 0, frame:PointToObjectSpace(seat.Position).Z), Front = Vector3.new(0, 0, -h.Z - 13), Rear = Vector3.new(7, 0, 9) }, side))
end

local function setPilot(st, p)
	local m = st.model
	local ch = m.Chassis
	st.pilot = p
	m:SetAttribute("Pilot", p and p.UserId or nil)
	m:SetAttribute("Engine", p ~= nil and (m:GetAttribute("Fuel") or 0) > 0 and not st.dead)
	local vel, rot = ch:FindFirstChild("FlightForce"), ch:FindFirstChild("FlightRot")
	m:SetAttribute("Driver", p and p.UserId or nil)
	if p then
		st.autopilot = nil
		ch.Anchored = false
		if vel then vel.Enabled = false end
		if rot then rot.Enabled = false end
		pcall(function() ch:SetNetworkOwner(p) end)
	else
		-- nobody flying: the server takes over and settles it on the ground
		if not ch.Anchored then
			pcall(function() ch:SetNetworkOwner(nil) end)
			if (m:GetAttribute("AGL") or 0) > 3 and not st.dead then
				local look = ch.CFrame.LookVector
				m:SetAttribute("Engine", (m:GetAttribute("Fuel") or 0) > 0 and (m:GetAttribute("Mod_Engine") or 1) > 0) -- it runs on while it holds its place
				st.coll = 0.6
				st.autopilot = { since = os.clock(), alt = ch.Position.Y, pos = ch.Position + ch.AssemblyLinearVelocity * 0.8, yaw = math.atan2(-look.X, -look.Z) }
			end
		end
		st.idleSince = os.clock()
	end
end

local function setup(m, sp)
	local st = { model = m, spawn = sp, data = VData.air(m), lastV = Vector3.zero, idleSince = os.clock(), noiseAcc = 0, rearmAcc = 0, coll = 0 }
	live[m] = st
	local ch = m.Chassis
	m:GetAttributeChangedSignal("Wreck"):Connect(function() if m:GetAttribute("Wreck") then down(st) end end)
	-- the missiles you see are the missiles it has
	local rails = require(Modules.MountedGunData).RAILS
	local function missiles()
		local n = tonumber(tostring(m:GetAttribute("Stock_Wings") or ""):match(";(%d+)"))
		if not n then return end
		for i, idx in ipairs(rails) do
			local mm = m:FindFirstChild("Missile" .. idx)
			if mm then for _, d in ipairs(mm:GetChildren()) do if d:IsA("MeshPart") then d.Transparency = i <= 8 - n and 1 or 0 end end end
		end
	end
	m:GetAttributeChangedSignal("Stock_Wings"):Connect(missiles)
	for _, seat in ipairs(m.Seats:GetChildren()) do
		local last
		seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			local hum = seat.Occupant
			if hum then
				last = hum
				setGroup(hum.Parent, "Riders")
				hum.Parent:SetAttribute("InVehicle", true)
				local root = hum.Parent:FindFirstChild("HumanoidRootPart")
				local from = st.from and st.from[hum]
				if st.from then st.from[hum] = nil end
				st.off = st.off or {}
				if root then st.off[seat] = seatOffset(seat, root) end
				if root and from then boardRemote:FireAllClients(hum.Parent, m, seat.Name, "in", from, st.off[seat], now()) end
				if seat.Name == "Pilot" then
					local p = Players:GetPlayerFromCharacter(hum.Parent)
					if p then task.delay(from and 1.1 or 0, function() if seat.Occupant == hum and m.Parent then setPilot(st, p) end end) end -- first in the seat, then the engine
				end
			else
				local char = last and last.Parent
				last = nil
				if char and char.Parent then
					char:SetAttribute("InVehicle", nil)
					if not st.dead then
						task.defer(function()
							if char.Parent and m.Parent and st.swap ~= char then
								Safety.place(char, exitPoint(st, seat, char))
								local r, h = char:FindFirstChild("HumanoidRootPart"), char:FindFirstChildOfClass("Humanoid")
								if r and h and h.Health > 0 and st.off and st.off[seat] and (st.agl or 0) < 3 and ch.AssemblyLinearVelocity.Magnitude < 10 then
									r.Anchored = true
									boardRemote:FireAllClients(char, m, seat.Name, "out", frameOf(m):ToObjectSpace(r.CFrame), st.off[seat], now())
									task.delay(0.75, function() if r.Parent then r.Anchored = false end end)
								end
							end
							task.delay(0.35, function() local h = char:FindFirstChildOfClass("Humanoid") if char.Parent and not (h and h.SeatPart) then setGroup(char, "Default") end end)
						end)
					end
				end
				if seat.Name == "Pilot" then setPilot(st, nil) end
			end
		end)
	end
	for _, pr in ipairs(ch:GetDescendants()) do
		if pr:IsA("ProximityPrompt") and pr.Name == "VehiclePrompt" then
			pr.Triggered:Connect(function(p)
				if st.dead then return end
				if _G.TLN_War and m:GetAttribute("WarSide") and m:GetAttribute("WarSide") ~= p:GetAttribute("WarSide") then return end -- not yours
				local ok, hum = canEnter(p)
				if not ok then return end
				for _, sn in ipairs(string.split(pr:GetAttribute("Seats"), ",")) do
					local seat = m.Seats:FindFirstChild(sn)
					if seat and not seat.Occupant then
						local root = hum.Parent:FindFirstChild("HumanoidRootPart")
						st.from = st.from or {}
						st.from[hum] = root and frameOf(m):ToObjectSpace(root.CFrame) or nil
						seat:Sit(hum)
						return
					end
				end
			end)
		end
	end
	-- rotor strikes: the disc touching something solid
	st.disc = m.Colliders:FindFirstChild("RotorDisc")
end

-- rotor strikes: something solid inside the disc (most walls of the town do not fire Touched: we look ourselves)
local discParams = OverlapParams.new()
discParams.FilterType, discParams.MaxParts = Enum.RaycastFilterType.Exclude, 12
local function strikes(st, m, nrpm)
	if not st.disc or nrpm < 0.4 or (st.agl or 0) < 1.2 or os.clock() - (st.strikeAt or 0) < 0.25 then return end
	st.strikeAt = os.clock()
	local ex = { m, workspace:FindFirstChild("Enemies"), workspace:FindFirstChild("Allies"), workspace:FindFirstChild("VehicleFX"), workspace:FindFirstChild("DestructionFX") }
	for _, p in ipairs(Players:GetPlayers()) do ex[#ex + 1] = p.Character end
	discParams.FilterDescendantsInstances = ex
	for _, o in ipairs(workspace:GetPartsInPart(st.disc, discParams)) do
		if o.CanCollide and o.CollisionGroup ~= "MapEdge" and o.Name ~= "RotorDisc" then
			damage(st, T.ROTOR_STRIKE * nrpm, "rotor strike")
			local mid, half = o.Position, o.Size / 2
			local l = o.CFrame:PointToObjectSpace(st.disc.Position)
			mid = o.CFrame * Vector3.new(math.clamp(l.X, -half.X, half.X), math.clamp(l.Y, -half.Y, half.Y), math.clamp(l.Z, -half.Z, half.Z))
			fx:FireAllClients({ kind = "strike", pos = mid, m = m })
			return
		end
	end
end

local function spawnAt(sp)
	local m = build(sp)
	if m then setup(m, sp) end
	return m
end
_G.TLN_AdminSpawnAircraft = function(pos, name, facePos, nation, once)
	name = OLD[name] or name
	if typeof(pos) ~= "Vector3" or not VData.AIR[name or ""] then return nil end
	local h = workspace:Raycast(pos + Vector3.new(0, 20, 0), Vector3.new(0, -80, 0), rayParams)
	local p = h and h.Position or pos
	local look = typeof(facePos) == "Vector3" and Vector3.new(facePos.X - pos.X, 0, facePos.Z - pos.Z) or Vector3.new(0, 0, -1)
	if look.Magnitude < 1 then look = Vector3.new(0, 0, -1) end
	local sp = Instance.new("Part")
	sp.Name, sp.Anchored, sp.Transparency, sp.CanCollide, sp.CanQuery, sp.CanTouch, sp.Size = "AdminSummon_" .. name, true, 1, false, false, false, Vector3.new(2, 1, 2)
	sp:SetAttribute("Vehicle", name) sp:SetAttribute("Nation", nation) sp:SetAttribute("Once", once)
	sp.CFrame, sp.Parent = CFrame.lookAt(p + Vector3.new(0, 0.1, 0), p + Vector3.new(0, 0.1, 0) + look), spawns
	return spawnAt(sp)
end

for _, sp in ipairs(spawns:GetChildren()) do
	if sp:IsA("BasePart") then
		sp.Transparency = 1
		sp.CanCollide = false
		sp.CanQuery = false
		sp.CanTouch = false
		if sp.Name:sub(1, 5) ~= "Test_" or RunService:IsStudio() then spawnAt(sp) end -- the test machines stand there in Studio only
	end
end

---------------------------------------------------------------------------- what the crew asks for
control.OnServerEvent:Connect(function(p, kind, a)
	for m, st in pairs(live) do
		if st.pilot == p and m.Parent then
			if kind == "hit" and type(a) == "number" and a == a then -- the pilot's machine feels the bump first
				local dv = math.min(a, (st.fast or 0) + 25)
				if dv > 24 and not st.dead and not m.Chassis.Anchored and os.clock() - (st.crashAt or 0) > 0.25 then st.crashAt = os.clock() damage(st, (dv - 24) * 17, "crash") end
			elseif kind == "coll" and type(a) == "number" and a == a then st.coll = math.clamp(a, 0, 1.2) m:SetAttribute("Lever", math.floor(st.coll * 20 + 0.5) / 20) end
			return
		end
	end
end)
local ask = Remotes:WaitForChild("VehicleInput", 60)
if ask then ask.OnServerEvent:Connect(function(p, what)
	local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local m = seat and seat.Parent and seat.Parent.Parent
	local st = m and live[m]
	if not st or st.dead then return end
	if what == "seat" then -- the next free seat: crew first
		if os.clock() - (st.swapAt or 0) < 0.6 then return end
		local list, at = st.data.seats, 1
		for i, e in ipairs(list) do if e[1] == seat.Name then at = i end end
		local crew = {} -- the crew's places first: somebody has to fly it. The benches only when those are taken
		for k = 1, #list - 1 do local e = list[(at + k - 1) % #list + 1] local to = m.Seats:FindFirstChild(e[1]) if to and not to.Occupant and e[2] ~= "ride" then crew[#crew + 1] = e end end
		if #crew == 0 then for k = 1, #list - 1 do crew[k] = list[(at + k - 1) % #list + 1] end end
		if not st.pilot then table.insert(crew, 1, list[1]) end
		for _, e in ipairs(crew) do
			local to = m.Seats:FindFirstChild(e[1])
			if to and not to.Occupant and to ~= seat then
				st.swapAt, st.swap = os.clock(), p.Character
				hum.Sit = false
				local w = seat:FindFirstChild("SeatWeld")
				if w then w:Destroy() end
				task.wait()
				task.wait()
				if hum.Parent and not to.Occupant then to:Sit(hum) end
				task.delay(0.3, function() st.swap = nil end)
				return
			end
		end
	end
end) end

---------------------------------------------------------------------------- upkeep
local B = T.BOUNDS
RunService.Heartbeat:Connect(function(dt)
	for m, st in pairs(live) do
		local ch = m:FindFirstChild("Chassis")
		if not m.Parent or not ch then
			live[m] = nil
			if st.spawn:GetAttribute("Once") then st.spawn:Destroy() elseif st.spawn.Parent then task.delay(st.dead and T.RESPAWN or 20, function() if st.spawn.Parent then spawnAt(st.spawn) end end) end
		elseif not st.dead then
			local pos = ch.Position
			local v = ch.AssemblyLinearVelocity
			-- rotor rpm
			local engine = m:GetAttribute("Engine") == true
			-- the real value lives here; the attribute is a rounded copy (re-reading it lost the small steps)
			local FL = st.data.fly
			if (m:GetAttribute("Mod_Engine") or 1) <= 0 and engine then engine = false m:SetAttribute("Engine", false) end
			local rate
			if engine then rate = 1 / FL.spool
			elseif (st.agl or 0) > 2 then -- no engine: the collective takes the turns out of the rotor, the air from below puts them back
				rate = 0.15 * math.clamp(-v.Y / 26, 0, 1.4) - 0.03 - 0.16 * (st.coll or 0) ^ 2
			else rate = -1 / (FL.spool * 1.4) end
			local nrpm = math.clamp((st.rpm or 0) + rate * dt, 0, 1)
			st.rpm = nrpm
			local shown = math.floor(nrpm * 50 + 0.5) / 50
			if shown ~= m:GetAttribute("RPM") then m:SetAttribute("RPM", shown) end
			-- height above the ground (for everyone: HUD, exits, servicing)
			st.aglAcc = (st.aglAcc or 0) + dt
			if st.aglAcc > 0.2 then
				st.aglAcc = 0
				local agl = math.max(0, pos.Y - groundBelow(m, pos) - st.data.chassis[5])
				m:SetAttribute("AGL", math.floor(agl + 0.5))
				st.agl = agl
			end
			local agl = st.agl or 0
			if not ch.Anchored then strikes(st, m, nrpm) end
			-- crashes: a sudden stop
			local dv = (v - st.lastV).Magnitude
			st.fast = math.max(v.Magnitude, (st.fast or 0) - 60 * dt) -- how fast it was a moment ago
			if not ch.Anchored and dv > 24 and dt < 0.1 and os.clock() - (st.crashAt or 0) > 0.25 then st.crashAt = os.clock() damage(st, (dv - 24) * 17, "crash") end
			st.lastV = v
			-- fuel
			if engine and nrpm > 0.9 and agl > 3 then
				local fuel = math.max(0, (m:GetAttribute("Fuel") or 0) - dt * (0.55 + 0.7 * (st.coll or 0.6)))
				st.fuelAcc = (st.fuelAcc or 0) + dt
				if st.fuelAcc > 0.5 or fuel <= 0 then st.fuelAcc = 0 m:SetAttribute("Fuel", math.floor(fuel * 10) / 10) end
				if fuel <= 0 then m:SetAttribute("Engine", false) end
			end
			-- restricted airspace
			local outX = math.max(B.minX - pos.X, pos.X - B.maxX, 0)
			local outZ = math.max(B.minZ - pos.Z, pos.Z - B.maxZ, 0)
			local out = math.max(outX, outZ)
			m:SetAttribute("OutOfBounds", out > 0 or nil)
			if out > T.HARD then damage(st, T.OUT_OF_BOUNDS * dt, "restricted airspace") end
			if pos.Y < -120 then damage(st, 1e6, "lost") end
			-- noise
			st.noiseAcc += dt
			if st.noiseAcc > 1.5 then
				st.noiseAcc = 0
				if nrpm > 0.3 and _G.ReportEnemyNoise then pcall(_G.ReportEnemyNoise, pos, T.NOISE * nrpm) end
			end
			-- servicing on the pad: landed and still, near home
			local home = m:GetAttribute("Home")
			local onPad = typeof(home) == "Vector3" and agl < 2.5 and v.Magnitude < 3 and (Vector3.new(pos.X, 0, pos.Z) - Vector3.new(home.X, 0, home.Z)).Magnitude < T.REARM_RADIUS
			local max, hp = m:GetAttribute("WarMaxHP") or 1, m:GetAttribute("WarHP") or 0
			local fuelMax = m:GetAttribute("FuelMax") or 1
			st.rearmAcc += dt
			if st.rearmAcc >= 1.5 then
				st.rearmAcc = 0
				if not onPad and agl < 2.5 and v.Magnitude < 3 then
					local wf = workspace:FindFirstChild("WarFx")
					for _, b in ipairs(wf and wf:GetChildren() or {}) do if b.Name == "WarBox" and (b:GetPivot().Position - pos).Magnitude < 40 then onPad = true break end end
				end
				local took = false
				if onPad then
					took = _G.TLN_VehicleRearm ~= nil and _G.TLN_VehicleRearm(m, 0.1) == true
					if (m:GetAttribute("Fuel") or 0) < fuelMax then took = true m:SetAttribute("Fuel", math.min(fuelMax, (m:GetAttribute("Fuel") or 0) + fuelMax * 0.12)) end
					if hp < max then took = true m:SetAttribute("WarHP", math.min(max, hp + math.floor(max * 0.05))) end
					for _, n in ipairs({ "Engine", "Tail" }) do local q = m:GetAttribute("Mod_" .. n) if q then took = true q += 0.12 m:SetAttribute("Mod_" .. n, q < 1 and q or nil) end end
					if engine == false and st.pilot and (m:GetAttribute("Fuel") or 0) > 0 and (m:GetAttribute("Mod_Engine") or 1) > 0.3 then m:SetAttribute("Engine", true) end
				end
				m:SetAttribute("Arming", took or nil)
			end
			-- autopilot (no pilot in the air): hold a moment, then come straight down gently
			local ap = st.autopilot
			local vel, rot = ch:FindFirstChild("FlightForce"), ch:FindFirstChild("FlightRot")
			if ap and not st.pilot and vel and rot then
				local mass = ch.AssemblyMass
				local aboard = false
				for _, x in ipairs(m.Seats:GetChildren()) do if x.Occupant then aboard = true break end end
				if aboard then ap.since = os.clock() end
				if not aboard and os.clock() - ap.since > 2 then ap.alt -= 11 * dt end -- nobody left: down it goes, gently
				local lift = math.clamp((nrpm - 0.5) * 2, 0, 1)
				local e = ap.pos - pos
				local a = Vector3.new(math.clamp(e.X * 0.35, -12, 12) - v.X * 0.9, math.clamp((ap.alt - pos.Y) * 1.2, -14, 14) - v.Y * 1.5, math.clamp(e.Z * 0.35, -12, 12) - v.Z * 0.9)
				vel.Force = (a + Vector3.new(0, workspace.Gravity, 0)) * mass * lift
				rot.MaxTorque = mass * 4000
				rot.CFrame = CFrame.Angles(0, ap.yaw, 0) * CFrame.Angles(math.clamp(-CFrame.Angles(0, ap.yaw, 0):VectorToObjectSpace(a).Z * -0.006, -0.12, 0.12), 0, math.clamp(-CFrame.Angles(0, ap.yaw, 0):VectorToObjectSpace(a).X * 0.006, -0.12, 0.12))
				vel.Enabled, rot.Enabled = true, true
				if agl < 0.8 then
					st.autopilot = nil
					m:SetAttribute("Engine", false)
					vel.Enabled = false
					rot.Enabled = false
				end
			end
			-- parked: anchor once it has settled with nobody flying
			if not st.pilot and not st.autopilot and not ch.Anchored then
				if v.Magnitude < 1 and agl < 2 and os.clock() - st.idleSince > 3 then
					ch.Anchored = true
					if vel then vel.Enabled = false end
					if rot then rot.Enabled = false end
				elseif v.Magnitude >= 1 then
					st.idleSince = os.clock()
				end
			end
		end
	end
end)

print("[AircraftService] Active - " .. #spawns:GetChildren() .. " pad(s)")
