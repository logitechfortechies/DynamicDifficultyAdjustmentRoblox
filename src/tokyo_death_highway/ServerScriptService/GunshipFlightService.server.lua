if workspace:GetAttribute("MatchMode") == "Endless" or workspace:GetAttribute("PlaceMode") == "Endless" or game.PlaceId == 85800212472359 then return end
--!nocheck
-- GunshipFlightService (server, match place) - Dec 11 2026
-- The flyable Raijin gunship: TLN_Raijin (VehicleKit.buildRaijin = the Kestrel gunship hull + the ESSS
-- missile wings) parked at each part in Workspace.AircraftSpawns (the JGSDF lines).
--   * Seats through prompts (GunshipTune.PROMPTS): Fly (pilot), co-pilot, two door guns (M134 mounts,
--     MountedGunService), four cabin seats (passengers keep their own guns; the doors are open).
--   * The pilot's machine flies it (network owner, GunshipFlightClient drives FlightVel / FlightRot).
--     Remote GunshipControl: ("missile", targetPos) fires the next Hellfire off the wings at the
--     crosshair; the server checks the pilot, cooldown, ammo and range, and blows it up through
--     DestructionService (_G.TLN_Explode, credited to the pilot). Visuals: GunshipFx "missile".
--   * Hull (crashes, rotor strikes, restricted airspace), fuel (seconds of flight), eight missiles.
--     Landed within REARM_RADIUS of its pad it refuels, repairs and rearms.
--   * Rotor noise pulls the horde. The pilot gone mid-air: the autopilot settles it on the ground.
--   * Hull at 0: it blows up (riders hurt and thrown out), the wreck burns, a new one comes later.
--   Attributes on the model: Hull, HullMax, Fuel, FuelMax, Missiles, Engine, RPM, AGL, Home, Pilot,
--   Rearming, OutOfBounds, Destroyed.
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
local Safety = require(SS:WaitForChild("VehicleSafety"))
local templates = HG:WaitForChild("Vehicles")
if not templates:FindFirstChild("TLN_Raijin") then warn("[GunshipFlight] no TLN_Raijin template") return end

local spawns = workspace:WaitForChild("AircraftSpawns", 20)
if not spawns then warn("[GunshipFlight] no Workspace.AircraftSpawns") return end
local folder = workspace:FindFirstChild("Vehicles") or Instance.new("Folder")
folder.Name = "Vehicles"
folder.Parent = workspace

for _, g in ipairs({ "Vehicle", "Riders" }) do pcall(function() PhysicsService:RegisterCollisionGroup(g) end) end
PhysicsService:CollisionGroupSetCollidable("Vehicle", "Riders", false)
PhysicsService:CollisionGroupSetCollidable("Riders", "Riders", false)

local Remotes = HG:WaitForChild("Remotes")
local control = Remotes:FindFirstChild("GunshipControl") or Instance.new("RemoteEvent")
control.Name = "GunshipControl"
control.Parent = Remotes
local fx = Remotes:FindFirstChild("GunshipFx") or Instance.new("RemoteEvent")
fx.Name = "GunshipFx"
fx.Parent = Remotes
local hint = Remotes:FindFirstChild("GameHint")

local function now() return workspace:GetServerTimeNow() end
local live = {} -- model -> state

local function setGroup(char, group)
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") then d.CollisionGroup = group end
	end
end

local function canEnter(p)
	local char = p.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return p:GetAttribute("InGame") == true and hum and hum.Health > 0 and not hum.SeatPart
		and char:GetAttribute("Downed") ~= true and p:GetAttribute("Extracting") == nil, hum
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
	local t = templates:FindFirstChild("TLN_Raijin")
	local m = t:Clone()
	m:SetAttribute("Spawn", sp.Name)
	local ch = m:WaitForChild("Chassis")
	ch.RootPriority = 10
	ch.Massless = false
	ch.CollisionGroup = "Vehicle"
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
				d.CollisionGroup = "Vehicle"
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
	for _, pd in ipairs(T.PROMPTS) do
		local at = Instance.new("Attachment")
		at.Name = "Prompt_" .. pd.name
		at.CFrame = chToVeh * CFrame.new(pd.pos)
		at.Parent = ch
		local pr = Instance.new("ProximityPrompt")
		pr.Name = "VehiclePrompt"
		pr.ActionText = pd.text
		pr.ObjectText = "RAIJIN 1-1"
		pr.HoldDuration = 0.3
		pr.MaxActivationDistance = 10
		pr.RequiresLineOfSight = false
		pr.KeyboardKeyCode = Enum.KeyCode.E
		pr:SetAttribute("Seats", table.concat(pd.seats, ","))
		pr.Parent = at
	end
	m:SetAttribute("Hull", T.HULL)
	m:SetAttribute("HullMax", T.HULL)
	m:SetAttribute("Fuel", T.FUEL)
	m:SetAttribute("FuelMax", T.FUEL)
	m:SetAttribute("Missiles", T.MISSILES)
	m:SetAttribute("RPM", 0)
	m:SetAttribute("Engine", false)
	m:SetAttribute("Home", sp.Position)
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

local destroy -- forward
local function damage(st, amount, why)
	if st.dead or amount <= 0 then return end
	local m = st.model
	local hull = math.max(0, (m:GetAttribute("Hull") or T.HULL) - amount)
	m:SetAttribute("Hull", math.floor(hull + 0.5))
	m:SetAttribute("LastDamage", why)
	if hull <= 0 then destroy(st) end
end

destroy = function(st)
	if st.dead then return end
	st.dead = true
	local m = st.model
	m:SetAttribute("Destroyed", true)
	m:SetAttribute("Engine", false)
	local ch = m:FindFirstChild("Chassis")
	local pos = ch and ch.Position or m:GetPivot().Position
	-- everyone out first (hurt by the blast like anyone near it)
	for _, hum in ipairs(riders(m)) do
		local char = hum.Parent
		hum.Sit = false
		local w = hum.SeatPart and hum.SeatPart:FindFirstChild("SeatWeld")
		if w then w:Destroy() end
		task.defer(function()
			if char.Parent then
				setGroup(char, "Default")
				char:SetAttribute("InVehicle", nil)
				Safety.place(char, CFrame.new(pos + Vector3.new(math.random(-12, 12), 3, math.random(-12, 12))))
			end
		end)
	end
	if _G.TLN_Explode then pcall(_G.TLN_Explode, pos, { radius = 24, damage = 420, building = 600, hurtPlayers = 55, kind = "missile", noise = 400 }) end
	if hint then
		for _, p in ipairs(Players:GetPlayers()) do
			if p:GetAttribute("InGame") == true then hint:FireClient(p, "RAIJIN 1-1 IS DOWN", "danger") end
		end
	end
	-- the wreck: dark, burning, stops flying
	if ch then
		for _, n in ipairs({ "FlightVel", "FlightRot" }) do local c = ch:FindFirstChild(n) if c then c.Enabled = false end end
		pcall(function() ch:SetNetworkOwner(nil) end)
		local fire = Instance.new("Fire")
		fire.Size = 18
		fire.Heat = 14
		fire.Parent = ch
		local smoke = Instance.new("Smoke")
		smoke.Size = 30
		smoke.RiseVelocity = 12
		smoke.Color = Color3.fromRGB(30, 28, 26)
		smoke.Parent = ch
	end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("ProximityPrompt") then d.Enabled = false end
		if d:IsA("SurfaceAppearance") then d:Destroy() elseif d:IsA("MeshPart") and d.Material ~= Enum.Material.Glass then d.Color = Color3.fromRGB(22, 20, 18) end
	end
	task.delay(14, function()
		if m.Parent then m:Destroy() end
	end)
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
	return (Safety.exitCFrame(m, frame, seat, char, T.EXITS, side))
end

local function setPilot(st, p)
	local m = st.model
	local ch = m.Chassis
	st.pilot = p
	m:SetAttribute("Pilot", p and p.UserId or nil)
	m:SetAttribute("Engine", p ~= nil and (m:GetAttribute("Fuel") or 0) > 0 and not st.dead)
	local vel, rot = ch:FindFirstChild("FlightVel"), ch:FindFirstChild("FlightRot")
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
				st.autopilot = { since = os.clock(), alt = ch.Position.Y }
			end
		end
		st.idleSince = os.clock()
	end
end

local function setup(m, sp)
	local st = { model = m, spawn = sp, lastMissile = 0, rail = 0, hits = {}, lastV = Vector3.zero, idleSince = os.clock(), noiseAcc = 0, rearmAcc = 0 }
	live[m] = st
	local ch = m.Chassis
	for _, seat in ipairs(m.Seats:GetChildren()) do
		local last
		seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			local hum = seat.Occupant
			if hum then
				last = hum
				setGroup(hum.Parent, "Riders")
				hum.Parent:SetAttribute("InVehicle", true)
				if seat.Name == "Pilot" then
					local p = Players:GetPlayerFromCharacter(hum.Parent)
					if p then setPilot(st, p) end
				end
			else
				local char = last and last.Parent
				last = nil
				if char and char.Parent then
					char:SetAttribute("InVehicle", nil)
					if not st.dead then
						task.defer(function()
							if char.Parent and m.Parent then Safety.place(char, exitPoint(st, seat, char)) end
							task.delay(0.35, function() if char.Parent then setGroup(char, "Default") end end)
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
				local ok, hum = canEnter(p)
				if not ok then return end
				for _, sn in ipairs(string.split(pr:GetAttribute("Seats"), ",")) do
					local seat = m.Seats:FindFirstChild(sn)
					if seat and not seat.Occupant then
						seat:Sit(hum)
						return
					end
				end
			end)
		end
	end
	-- rotor strikes: the disc touching something solid
	local disc = m.Colliders:FindFirstChild("RotorDisc")
	if disc then
		local lastStrike = 0
		disc.Touched:Connect(function(other)
			if st.dead or (m:GetAttribute("RPM") or 0) < 0.4 then return end
			if other:IsDescendantOf(m) or not other.CanCollide then return end
			for _, n in ipairs({ "Enemies", "Allies" }) do
				local f = workspace:FindFirstChild(n)
				if f and other:IsDescendantOf(f) then return end
			end
			if other.Parent and other.Parent:FindFirstChildOfClass("Humanoid") then return end
			local t = os.clock()
			if t - lastStrike < 0.25 then return end
			lastStrike = t
			damage(st, T.ROTOR_STRIKE, "rotor strike")
		end)
	end
end

local function spawnAt(sp)
	local m = build(sp)
	if m then setup(m, sp) end
	return m
end

for _, sp in ipairs(spawns:GetChildren()) do
	if sp:IsA("BasePart") then
		sp.Transparency = 1
		sp.CanCollide = false
		sp.CanQuery = false
		sp.CanTouch = false
		spawnAt(sp)
	end
end

---------------------------------------------------------------------------- missiles
local function nextRail(st)
	local m = st.model
	for _ = 1, 8 do
		st.rail = st.rail % 8 + 1
		local idx = T.FIRE_ORDER[st.rail]
		local mm = m:FindFirstChild("Missile" .. idx)
		if mm and not mm:GetAttribute("Fired") then return idx, mm end
	end
	return nil
end

local function setMissileShown(mm, shown)
	mm:SetAttribute("Fired", (not shown) or nil)
	for _, d in ipairs(mm:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "Pivot" then d.Transparency = shown and 0 or 1 end
	end
end

local function launch(st, p, target)
	local m = st.model
	local t = now()
	if st.dead or t - st.lastMissile < T.MISSILE_COOLDOWN then return end
	local left = m:GetAttribute("Missiles") or 0
	if left <= 0 then return end
	local idx, mm = nextRail(st)
	if not idx then return end
	local from = mm.PrimaryPart and mm.PrimaryPart.Position or m.Chassis.Position
	local dir = target - from
	if dir.Magnitude < 8 then return end
	local frame = frameOf(m)
	-- only ahead of the nose (the rails point forward), and in range
	if frame.LookVector:Dot(dir.Unit) < 0.15 then return end
	if dir.Magnitude > T.MISSILE_RANGE then target = from + dir.Unit * T.MISSILE_RANGE end
	st.lastMissile = t
	m:SetAttribute("Missiles", left - 1)
	setMissileShown(mm, false)
	local ex = { m, workspace:FindFirstChild("Allies"), workspace:FindFirstChild("GunshipFX"), workspace:FindFirstChild("VehicleFX") }
	for _, pl in ipairs(Players:GetPlayers()) do if pl.Character then table.insert(ex, pl.Character) end end
	rayParams.FilterDescendantsInstances = ex
	local hit = workspace:Raycast(from, (target - from) * 1.02, rayParams)
	local to = hit and hit.Position or target
	local dur = math.max(0.15, (to - from).Magnitude / T.MISSILE_SPEED)
	fx:FireAllClients({ kind = "missile", id = 0, rail = idx, from = from, to = to, t = t, dur = dur })
	if _G.ReportEnemyNoise then pcall(_G.ReportEnemyNoise, from, 260) end
	task.delay(dur, function()
		local opts = table.clone(T.MISSILE)
		opts.player = p
		if _G.TLN_Explode then pcall(_G.TLN_Explode, to, opts) end
	end)
end

control.OnServerEvent:Connect(function(p, kind, a)
	for m, st in pairs(live) do
		if st.pilot == p and m.Parent then
			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if not hum or hum.SeatPart ~= m.Seats.Pilot then return end
			if kind == "missile" and typeof(a) == "Vector3" and a.X == a.X then launch(st, p, a) end
			return
		end
	end
end)

---------------------------------------------------------------------------- upkeep
local B = T.BOUNDS
RunService.Heartbeat:Connect(function(dt)
	for m, st in pairs(live) do
		local ch = m:FindFirstChild("Chassis")
		if not m.Parent or not ch then
			live[m] = nil
			if st.spawn.Parent then task.delay(st.dead and T.RESPAWN or 20, function() spawnAt(st.spawn) end) end
		elseif not st.dead then
			local pos = ch.Position
			local v = ch.AssemblyLinearVelocity
			-- rotor rpm
			local engine = m:GetAttribute("Engine") == true
			-- the real value lives here; the attribute is a rounded copy (re-reading it lost the small steps)
			local nrpm = math.clamp((st.rpm or 0) + (engine and dt / T.SPOOL or -dt / (T.SPOOL * 1.6)), 0, 1)
			st.rpm = nrpm
			local shown = math.floor(nrpm * 50 + 0.5) / 50
			if shown ~= m:GetAttribute("RPM") then m:SetAttribute("RPM", shown) end
			-- height above the ground (for everyone: HUD, exits, servicing)
			st.aglAcc = (st.aglAcc or 0) + dt
			if st.aglAcc > 0.2 then
				st.aglAcc = 0
				local agl = math.max(0, pos.Y - groundBelow(m, pos) - T.REST_HEIGHT)
				m:SetAttribute("AGL", math.floor(agl + 0.5))
				st.agl = agl
			end
			local agl = st.agl or 0
			-- crashes: a sudden stop
			local dv = (v - st.lastV).Magnitude
			if not ch.Anchored and dv > T.CRASH_SPEED and dt < 0.1 then damage(st, (dv - T.CRASH_SPEED) * 9, "crash") end
			st.lastV = v
			-- fuel
			if engine and nrpm > 0.9 and agl > 3 then
				local fuel = math.max(0, (m:GetAttribute("Fuel") or 0) - dt)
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
			if pos.Y < -120 then destroy(st) end
			-- noise
			st.noiseAcc += dt
			if st.noiseAcc > 1.5 then
				st.noiseAcc = 0
				if nrpm > 0.3 and _G.ReportEnemyNoise then pcall(_G.ReportEnemyNoise, pos, T.NOISE * nrpm) end
			end
			-- servicing on the pad: landed and still, near home
			local home = m:GetAttribute("Home")
			local onPad = typeof(home) == "Vector3" and agl < 2.5 and v.Magnitude < 3 and (Vector3.new(pos.X, 0, pos.Z) - Vector3.new(home.X, 0, home.Z)).Magnitude < T.REARM_RADIUS
			local needs = (m:GetAttribute("Fuel") or 0) < T.FUEL or (m:GetAttribute("Hull") or 0) < T.HULL or (m:GetAttribute("Missiles") or 0) < T.MISSILES
			m:SetAttribute("Rearming", (onPad and needs) or nil)
			if onPad and needs then
				st.rearmAcc += dt
				st.missileAcc = (st.missileAcc or 0) + dt
				if st.rearmAcc >= T.REARM_EVERY then
					st.rearmAcc = 0
					m:SetAttribute("Fuel", math.min(T.FUEL, (m:GetAttribute("Fuel") or 0) + T.REFUEL))
					m:SetAttribute("Hull", math.min(T.HULL, (m:GetAttribute("Hull") or 0) + T.REPAIR))
					if engine == false and st.pilot and (m:GetAttribute("Fuel") or 0) > 0 then m:SetAttribute("Engine", true) end
				end
				if st.missileAcc >= T.REARM_MISSILE and (m:GetAttribute("Missiles") or 0) < T.MISSILES then
					st.missileAcc = 0
					for i = 1, 8 do
						local mm = m:FindFirstChild("Missile" .. T.FIRE_ORDER[i])
						if mm and mm:GetAttribute("Fired") then
							setMissileShown(mm, true)
							m:SetAttribute("Missiles", (m:GetAttribute("Missiles") or 0) + 1)
							break
						end
					end
				end
			else
				st.rearmAcc, st.missileAcc = 0, 0
			end
			-- autopilot (no pilot in the air): hold a moment, then come straight down gently
			local ap = st.autopilot
			local vel, rot = ch:FindFirstChild("FlightVel"), ch:FindFirstChild("FlightRot")
			if ap and not st.pilot and vel and rot then
				local mass = ch.AssemblyMass
				vel.MaxForce = mass * T.FORCE
				rot.MaxTorque = mass * 4000
				vel.Enabled = true
				rot.Enabled = true
				local look = ch.CFrame.LookVector
				local flat = Vector3.new(look.X, 0, look.Z)
				if flat.Magnitude < 0.1 then flat = Vector3.new(0, 0, -1) end
				rot.CFrame = CFrame.lookAt(Vector3.zero, flat.Unit)
				local wait = os.clock() - ap.since < 2
				vel.VectorVelocity = Vector3.new(0, wait and 0 or -10, 0)
				if agl < 1.2 then
					st.autopilot = nil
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

-- Studio QA (the command bar has its own _G)
if RunService:IsStudio() then
	local qa = SS:FindFirstChild("QA_Gunship") or Instance.new("BindableFunction")
	qa.Name = "QA_Gunship"
	qa.OnInvoke = function(cmd, m, a)
		local st = live[m]
		if not st then return "no gunship" end
		if cmd == "damage" then damage(st, a or 100, "qa") return m:GetAttribute("Hull") end
		if cmd == "missile" then launch(st, st.pilot, a) return m:GetAttribute("Missiles") end
		return nil
	end
	qa.Parent = SS
end

print("[GunshipFlight] Active - " .. #spawns:GetChildren() .. " pad(s)")
