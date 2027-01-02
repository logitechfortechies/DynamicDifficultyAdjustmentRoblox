-- VehicleService (server, Nov 20 2026)
--
-- 3rd Platoon's abandoned HMVs, driveable. Each part in Workspace.VehicleSpawns (attribute
-- Vehicle = "TLN_HMV") gets a working copy of ReplicatedStorage.HorrorGame.Vehicles.TLN_HMV:
--   * Chassis is the physics root; colliders give it mass; every visual part is massless and
--     welded; wheels and doors hang on Motor6Ds that VehicleClient animates.
--   * Get in through the prompts: Drive (right front door - Japan drives on the left),
--     Ride (left / right rear), Ride in the back (benches), Man the hatch (roof gunner).
--     Seats never grab you by touch. Passengers keep their guns: shoot from the windows
--     and the hatch. Jump to get out; you're put down beside the vehicle.
--   * The driver's machine simulates the car (network owner). Left alone it parks (anchored).
--   * Hitting anomalies fast knocks them down (credited to the driver); the engine is loud
--     and pulls the horde in. A flipped vehicle rights itself; a lost one respawns.

-- (Dec 26 2026) tanks and fighting vehicles: whatever VehicleData knows brings its own prompts, exits, seats and crew. The attribute
-- Nation of a spawn part (or of the call) paints it and puts the flag on. ArmourService keeps their health.

local RS = game:GetService("ReplicatedStorage")
local HG = RS:WaitForChild("HorrorGame")
if not require(HG:WaitForChild("Modules"):WaitForChild("PlaceConfig")).isMatch() then return end

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local Tune = require(HG.Modules:WaitForChild("VehicleTune"))
local VData = require(HG.Modules:WaitForChild("VehicleData"))
local templates = HG:WaitForChild("Vehicles")
local spawns = workspace:WaitForChild("VehicleSpawns", 20)
if not spawns then warn("[VehicleService] no Workspace.VehicleSpawns") return end

local EnemyBrain
pcall(function() EnemyBrain = require(HG.Modules:WaitForChild("EnemyBrain")) end)

for _, g in ipairs({ "Vehicle", "Riders", "RagdollLimb", "DeadBody", "PlayerBody" }) do
	pcall(function() if not PhysicsService:IsCollisionGroupRegistered(g) then PhysicsService:RegisterCollisionGroup(g) end end)
end
for _, g in ipairs({ "RagdollLimb", "DeadBody" }) do PhysicsService:CollisionGroupSetCollidable("Vehicle", g, false) end -- a body under the wheels does not lift a truck
PhysicsService:CollisionGroupSetCollidable("Vehicle", "Riders", false)
PhysicsService:CollisionGroupSetCollidable("Riders", "Riders", false)

local folder = workspace:FindFirstChild("Vehicles")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "Vehicles"
	folder.Parent = workspace
end

local ENGINE_SOUND = "rbxassetid://1493012080"
local START_SOUND = "rbxassetid://1724601063"
local function now() return workspace:GetServerTimeNow() end

-- prompts (vehicle space: right = +X, front = -Z) -> seats they fill, in order
local PROMPTS = {
	{ name = "Drive", text = "Drive", pos = Vector3.new(5.3, 4.4, -0.6), seats = { "DriveSeat" } },
	{ name = "RideL", text = "Get in", pos = Vector3.new(-5.3, 4.4, 0.6), seats = { "Passenger", "RearL", "RearR" } },
	{ name = "RideR", text = "Get in", pos = Vector3.new(5.3, 4.4, 3.0), seats = { "RearR", "RearL", "Passenger" } },
	{ name = "RideBack", text = "Get in the back", pos = Vector3.new(1.6, 4.2, 10.8), seats = { "BenchL1", "BenchR1", "BenchL2", "BenchR2" } },
	{ name = "Hatch", text = "Roof gun", pos = Vector3.new(-1.8, 4.2, 10.8), seats = { "Gunner" } },
}
local EXITS = { L = Vector3.new(-7.2, 0, 0.8), R = Vector3.new(7.2, 0, 0.8), Rear = Vector3.new(0, 0, 13.4), Front = Vector3.new(0, 0, -12.8) }
local exitsOf = {}
local function exitsFor(m)
	local d = VData.of(m)
	if not d then return EXITS end
	exitsOf[d] = exitsOf[d] or VData.exits(d)
	return exitsOf[d]
end
-- the paint, the flag and the number on the side
local Emblems
pcall(function() Emblems = require(HG.Modules:WaitForChild("Emblems", 5)) end)
local function paint(m, nation)
	local col = VData.PAINT[nation]
	if not col then return end
	m:SetAttribute("Nation", nation)
	local number = tostring(math.random(1, 4)) .. tostring(math.random(1, 3)) .. tostring(math.random(1, 9))
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then
			if p:GetAttribute("Paint") then p.Color = col
			elseif p:GetAttribute("Patch") == "flag" and Emblems and Emblems.ID[nation] then
				local d = p:FindFirstChild("Flag") or Instance.new("Decal")
				d.Name, d.Texture, d.Face, d.Parent = "Flag", Emblems.ID[nation], Enum.NormalId.Back, p
			elseif p:GetAttribute("Patch") == "number" then
				local g = p:FindFirstChild("Number") or Instance.new("SurfaceGui")
				g.Name, g.Face, g.SizingMode, g.PixelsPerStud, g.LightInfluence, g.MaxDistance = "Number", Enum.NormalId.Back, Enum.SurfaceGuiSizingMode.PixelsPerStud, 60, 1, 260
				g:ClearAllChildren()
				local t = Instance.new("TextLabel")
				t.BackgroundTransparency, t.Size = 1, UDim2.fromScale(1, 1)
				t.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
				t.TextScaled, t.Text = true, number
				t.TextColor3, t.TextTransparency = Color3.fromRGB(226, 224, 214), 0.12
				t.Parent, g.Parent = g, p
			end
		end
	end
end
_G.TLN_PaintVehicle = paint
local Safety = require(game:GetService("ServerStorage"):WaitForChild("VehicleSafety"))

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

local live = {} -- model -> state

-- (Dec 22 2026) getting in and out is drawn by VehicleBoarding on every client; this tells them who, where from
-- and which seat. The seat itself is taken at once; the engine waits until the door is shut.
local boardRemote = HG:WaitForChild("Remotes"):FindFirstChild("VehicleBoard")
if not boardRemote then
	boardRemote = Instance.new("RemoteEvent")
	boardRemote.Name = "VehicleBoard"
	boardRemote.Parent = HG.Remotes
end
local BOARD_TIME, LEAVE_TIME = 1.15, 0.85
-- (Dec 22) the driver's switches: handbrake (for everyone's brake lights and locked wheels), lights, horn; and crashes
local Drive = require(HG.Modules:WaitForChild("VehicleDrive"))
local HORN_SOUND = "rbxassetid://9114075901" -- Pro Sound Effects, Diesel Truck Horn
local inputRemote = HG.Remotes:FindFirstChild("VehicleInput")
if not inputRemote then
	inputRemote = Instance.new("RemoteEvent")
	inputRemote.Name = "VehicleInput"
	inputRemote.Parent = HG.Remotes
end
local crewInput -- below: what everybody aboard can ask for
inputRemote.OnServerEvent:Connect(function(p, what, on)
	local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local m = seat and seat.Parent and seat.Parent.Parent
	local st = m and live[m]
	if not st then return end
	if crewInput(p, hum, seat, m, st, what, on) then return end
	if seat.Name ~= "DriveSeat" then return end
	if what == "hand" then
		m:SetAttribute("Handbrake", on == true or nil)
	elseif what == "lights" then
		if os.clock() - (st.lightsAt or 0) < 0.2 then return end
		st.lightsAt = os.clock()
		m:SetAttribute("LightsOn", m:GetAttribute("LightsOn") == false)
	elseif what == "horn" then
		if os.clock() - (st.hornAt or 0) < 1.6 then return end
		st.hornAt = os.clock()
		local ch = m:FindFirstChild("Chassis")
		if not ch then return end
		local s = Instance.new("Sound")
		s.SoundId = HORN_SOUND
		s.Volume = 1
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = 30
		s.RollOffMaxDistance = 600
		s.Parent = ch
		s:Play()
		task.delay(1.3, function() if s.Parent then game:GetService("TweenService"):Create(s, TweenInfo.new(0.2), { Volume = 0 }):Play() end end)
		game:GetService("Debris"):AddItem(s, 1.6)
		if _G.ReportEnemyNoise then pcall(_G.ReportEnemyNoise, ch.Position, 190) end -- they hear it
	end
end)
-- nobody at the wheel: it rolls to a stop on its own springs, handbrake on (it used to drop onto its belly)
game:GetService("RunService").PreSimulation:Connect(function(dt)
	for m in pairs(live) do
		local ch = m:FindFirstChild("Chassis")
		if ch and not ch.Anchored and m:GetAttribute("Driver") == nil then
			local c = Drive.info(m)
			local b = _G.TLN_VehicleBot and _G.TLN_VehicleBot[m] -- (VehicleBot) a soldier drives
			if c then if b then Drive.step(c, math.min(dt, 1 / 30), b.thr, b.steer, b.hand) else Drive.step(c, math.min(dt, 1 / 30), 0, 0, true) end end
		end
	end
end)
local function vehFrame(m) return m.Chassis.CFrame * m.Chassis:GetAttribute("ChToVeh") end
-- where the root sits, relative to its seat
local function seatOffset(seat, r)
	local w = seat:FindFirstChild("SeatWeld")
	if w and w:IsA("Weld") then return w.C0 * w.C1:Inverse() end
	return seat.CFrame:ToObjectSpace(r.CFrame)
end

-- an anomaly hit by a moving HMV: fast = dead (bosses and brutes take a big hit and go down),
-- slow = knocked down. Credited to the driver.
local KILL_SPEED = 28
local function hitEnemy(m, state, em, speed)
	local h = em:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 then return end
	local t = os.clock()
	if (state.hits[em] or 0) > t then return end
	state.hits[em] = t + 0.8
	if _G.TLN_War and em:GetAttribute("Side") ~= nil then -- a soldier: nobody runs over his own side
		if em:GetAttribute("Side") == m:GetAttribute("WarSide") then return end
	end
	local heavy = em:GetAttribute("Boss") or em:GetAttribute("IsBoss") or (em:FindFirstChild("Type") and em.Type.Value == "Tank")
	local dmg
	if speed >= (m:GetAttribute("Tracked") and 11 or KILL_SPEED) then
		dmg = heavy and h.MaxHealth * (({ 0.45, 0.55, 1.05 })[(tonumber(m:GetAttribute("PlowTier")) or 0) + 1] or 0.45) or h.Health + 50
	else
		dmg = math.clamp((speed - 8) * 2, 12, 40)
	end
	local driverId = m:GetAttribute("Driver")
	local driver = driverId and Players:GetPlayerByUserId(driverId)
	if not driver and em:GetAttribute("Side") ~= nil and _G.TLN_VehicleBot and _G.TLN_VehicleBot[m] then -- a soldier at the wheel ran him over
		local w = m.Seats:FindFirstChild("DriveSeat")
		if w and w.Occupant then require(game:GetService("ServerStorage"):WaitForChild("VehicleBot")).who(w.Occupant.Parent):credit(em) end
	end
	local brain = EnemyBrain and EnemyBrain.getByModel and EnemyBrain.getByModel(em)
	local ok = false
	if brain and driver then ok = pcall(function() brain:knockDown(driver, dmg, 1.5 + speed / 30) end) end
	if not ok then h:TakeDamage(dmg) end
	if VData.CARS[m.Name] and (workspace:GetAttribute("MatchMode") == "Endless" or game.PlaceId == 85800212472359) then
		local hk = game:GetService("ServerStorage"):FindFirstChild("GameHooks")
		local api = hk and hk:FindFirstChild("ConvoyServiceAPI")
		if api then pcall(function() api:Invoke("DamageHull", heavy and 65 or 24, true) end) end
	end
	-- throw the body off the bonnet
	local r = em:FindFirstChild("HumanoidRootPart")
	local ch = m:FindFirstChild("Chassis")
	if r and ch then
		local v = ch.AssemblyLinearVelocity
		pcall(function() r.AssemblyLinearVelocity = v * 0.9 + Vector3.new(0, 18 + speed * 0.25, 0) end)
	end
end

-- place the spawn on the real ground surface: raycast down (and up, in case the
-- spawn part sits buried, e.g. after a map rescale) so the HMV never spawns
-- stuck inside the ground. Falls back to the spawn part's own CFrame when no
-- solid surface is near it.
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
local function placeCFrame(sp)
	groundParams.FilterDescendantsInstances = { spawns, folder }
	local pos = sp.CFrame.Position
	local down = workspace:Raycast(pos + Vector3.new(0, 15, 0), Vector3.new(0, -45, 0), groundParams)
	local up = workspace:Raycast(pos + Vector3.new(0, 0.1, 0), Vector3.new(0, 8, 0), groundParams)
	local best
	for _, h in ipairs({ down, up }) do
		if h and math.abs(h.Position.Y - pos.Y) <= 6
			and (not best or math.abs(h.Position.Y - pos.Y) < math.abs(best.Position.Y - pos.Y)) then
			best = h
		end
	end
	if not best then return sp.CFrame end
	local cf = sp.CFrame
	return CFrame.new(cf.Position.X, best.Position.Y, cf.Position.Z) * (cf - cf.Position)
end

local function build(spawnPart)
	local name = spawnPart:GetAttribute("Vehicle") or "TLN_HMV"
	local d_, car = VData.get(name), VData.CARS[name]
	local t = templates:FindFirstChild(name)
	if not t then warn("[VehicleService] no template " .. name) return end
	local m = t:Clone()
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- everybody has all of it, or nothing: half a vehicle has a dead gun
	m.Name = name
	m:SetAttribute("Spawn", spawnPart.Name)
	local ch = m:WaitForChild("Chassis")
	local root = m.PrimaryPart
	-- seat weld + mass setup in template space, then move
	ch.RootPriority = 10
	ch.Massless = false
	ch.CollisionGroup = "Vehicle"
	-- feet: balls under the axles hold it up when parked / ownerless
	local cols = m:FindFirstChild("Colliders")
	if d_ and d_.feet then -- under the corners of the tracks
		for _, x in ipairs({ -1, 1 }) do for _, z in ipairs({ -1, 1 }) do
			local foot = Instance.new("Part")
			foot.Name, foot.Shape, foot.Size, foot.Transparency, foot.CanQuery = "Foot", Enum.PartType.Ball, Vector3.new(2.2, 2.2, 2.2), 1, false
			foot.CFrame = CFrame.new(x * d_.feet[1], 1.16, z * d_.feet[2])
			foot.CustomPhysicalProperties = PhysicalProperties.new(0.3, 0, 0, 100, 1)
			foot.Parent = cols
		end end
	end
	for _, w in ipairs(m:GetChildren()) do
		if w:IsA("Model") and w:GetAttribute("Kind") == "wheel" then
			local pv = w.PrimaryPart
			local foot = Instance.new("Part")
			foot.Name = "Foot"
			foot.Shape = Enum.PartType.Ball
			foot.Size = Vector3.new(2.4, 2.4, 2.4) -- clear of the road at rest: only a parked / ownerless car sits on them
			foot.CFrame = CFrame.new(pv.Position)
			foot.Transparency = 1
			foot.CanQuery = false
			foot.CustomPhysicalProperties = PhysicalProperties.new(0.3, 0, 0, 100, 1)
			foot.Parent = cols
		end
	end
	local function weld(a, b)
		local w = Instance.new("WeldConstraint")
		w.Part0 = a
		w.Part1 = b
		w.Parent = b
	end
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") and d ~= ch then
			local parentModel = d.Parent
			local moving = parentModel:IsA("Model") and parentModel ~= m and parentModel:GetAttribute("Kind")
			if moving == "track" then moving = nil end -- a track is drawn by swapping its three meshes
			local isCol = parentModel == cols
			d.Anchored = false
			d.Massless = not isCol
			if isCol then
				d.CanCollide = true
				d.CanTouch = true
				d.CollisionGroup = "Vehicle"
			else
				d.CanCollide = false
				d.CanTouch = false
			end
			local weldTo = d:GetAttribute("WeldTo") -- a seat riding on a moving part (the turret gunner, Dec 11)
			local weldModel = weldTo and m:FindFirstChild(weldTo)
			if weldModel and weldModel.PrimaryPart then
				weld(weldModel.PrimaryPart, d)
			elseif moving and d == parentModel.PrimaryPart then
				-- a part that moves inside another (TurretGun inside TurretYaw: attribute ParentPart)
				local p0 = ch
				local pp = parentModel:GetAttribute("ParentPart")
				local pm = pp and m:FindFirstChild(pp)
				if pm and pm.PrimaryPart then p0 = pm.PrimaryPart end
				local mo = Instance.new("Motor6D")
				mo.Name = "Motor_" .. parentModel.Name
				mo.Part0 = p0
				mo.Part1 = d
				mo.C0 = p0.CFrame:ToObjectSpace(d.CFrame)
				mo.C1 = CFrame.new()
				mo.Parent = ch
			elseif moving then
				weld(parentModel.PrimaryPart, d)
			else
				weld(ch, d)
			end
		end
	end
	local seats = m:FindFirstChild("Seats")
	for _, s in ipairs(seats:GetChildren()) do
		s.Disabled = false
		s.CanTouch = false
	end
	-- prompts
	local chToVeh = ch.CFrame:Inverse() -- template: vehicle space = world
	local list = PROMPTS
	if d_ or car and car.prompts then
		list = {}
		for _, q in ipairs((d_ or car).prompts) do table.insert(list, { name = q[1], text = q[2], pos = q[3], seats = q[4] }) end
	end
	for _, pd in ipairs(list) do
		local at = Instance.new("Attachment")
		at.Name = "Prompt_" .. pd.name
		at.CFrame = chToVeh * CFrame.new(pd.pos)
		at.Parent = ch
		local pr = Instance.new("ProximityPrompt")
		pr.Name = "VehiclePrompt"
		pr.ActionText = pd.text
		pr.ObjectText = d_ and d_.name or car and car.name or "Truck"
		pr.HoldDuration = 0.25
		pr.MaxActivationDistance = d_ and 9 or 8
		pr.RequiresLineOfSight = false
		pr.KeyboardKeyCode = Enum.KeyCode.F -- (E works too: VehicleDoor)
		pr:SetAttribute("Seats", table.concat(pd.seats, ","))
		pr.Parent = at
	end
	-- engine sound
	local snd = Instance.new("Sound")
	snd.Name = "Engine"
	snd.SoundId = d_ and d_.engine.id or ENGINE_SOUND
	snd.Looped = true
	snd.Volume = 0.9
	snd.RollOffMode = Enum.RollOffMode.InverseTapered
	snd.RollOffMinDistance = 18
	snd.RollOffMaxDistance = 300
	snd.Parent = ch

	if d_ then paint(m, spawnPart:GetAttribute("Nation") or VData.DEFAULT[d_.side])
	elseif car then paint(m, spawnPart:GetAttribute("Nation") or car.nation) end
	m:PivotTo(placeCFrame(spawnPart))
	ch.Anchored = true
	m.Parent = folder
	return m
end

-- Dec 11: the exit used to be one fixed spot per seat, so a vehicle parked against a wall
-- (or in a horde) put you inside the wall / the crowd and you were stuck. VehicleSafety
-- picks a clear, standable spot: your side first, then the others, then the roof.
local function exitPoint(m, seat, char)
	local ch = m.Chassis
	local frame = ch.CFrame * ch:GetAttribute("ChToVeh")
	local d = VData.of(m)
	if d then return (Safety.exitCFrame(m, frame, seat, char, exitsFor(m), seat:GetAttribute("Exit") or "L")) end
	local side = seat.Name == "DriveSeat" and "R" or (seat.Name:match("Bench") or seat.Name == "Gunner") and "Rear"
		or (seat.CFrame.Position - frame.Position):Dot(frame.RightVector) > 0 and "R" or "L"
	return (Safety.exitCFrame(m, frame, seat, char, EXITS, side))
end

---------------------------------------------------------------------------- the crew (Dec 26 2026)
local gameHint = HG.Remotes:FindFirstChild("GameHint")
local friendsOf = {} -- "a_b" -> true / false
local function mayBoard(p, m)
	local lock, owner = m:GetAttribute("Lock") or "EVERYONE", m:GetAttribute("Owner")
	if lock == "EVERYONE" or owner == nil or owner == p.UserId then return true end
	if lock == "LOCKED" then return false end
	local key = p.UserId .. "_" .. owner
	if friendsOf[key] == nil then local ok, yes = pcall(function() return p:IsFriendsWith(owner) end) friendsOf[key] = ok and yes == true end
	return friendsOf[key]
end
-- the seat with the hatch: the body goes up through it, or down again
local function hatch(m, seat, hum, up)
	local e = VData.seat(VData.of(m), seat.Name)
	local w = seat:FindFirstChild("SeatWeld")
	if not e or not e.hatch or not VData.HATCH[seat.Name] or not w then return end
	if (seat:GetAttribute("Out") == true) == up then return end
	local lift = CFrame.new(e.hatch - e[3] + Vector3.new(0, -0.35, 0))
	w.C0 = up and lift * w.C0 or lift:Inverse() * w.C0
	seat:SetAttribute("Out", up or nil)
	local ff = hum.Parent:FindFirstChild("ArmourShield")
	if up then if ff then ff:Destroy() end
	elseif not ff then ff = Instance.new("ForceField") ff.Name, ff.Visible, ff.Parent = "ArmourShield", false, hum.Parent end
end
local function takeSeat(m, st, hum, from, to)
	st.moving = st.moving or setmetatable({}, { __mode = "k" })
	st.moving[hum] = true
	hum.Parent:SetAttribute("SeatAt", now())
	hum.Sit = false
	task.spawn(function()
		for _ = 1, 12 do if hum.SeatPart == nil and from.Occupant == nil then break end task.wait() end
		if m.Parent and to.Parent and not to.Occupant and hum.Health > 0 and not m:GetAttribute("Wreck") then to:Sit(hum)
		elseif m.Parent and from.Parent and not from.Occupant and hum.Health > 0 then from:Sit(hum) end
		task.wait(0.1)
		st.moving[hum] = nil
		if hum.SeatPart == nil and hum.Parent then setGroup(hum.Parent, "Default") hum.Parent:SetAttribute("InVehicle", nil) end
	end)
end
local fxRemote = HG.Remotes:FindFirstChild("MountedGunFx") or Instance.new("RemoteEvent")
fxRemote.Name, fxRemote.Parent = "MountedGunFx", HG.Remotes
local SMOKE_TIME, SMOKE_LOAD = 14, 40
local function smokeScreen(m, st)
	local d = VData.of(m)
	if not d or now() < (m:GetAttribute("SmokeReady") or 0) then return end
	m:SetAttribute("SmokeReady", now() + SMOKE_LOAD)
	local a = m:GetAttribute("Aim_Main")
	local f = vehFrame(m) * CFrame.Angles(0, math.rad(typeof(a) == "Vector2" and a.X or 0), 0)
	local rp = RaycastParams.new()
	rp.FilterDescendantsInstances = { m, folder }
	local at = {}
	for i = -3, 3 do
		local p = f * CFrame.Angles(0, math.rad(-i * 21), 0) * Vector3.new(0, 14, -(d.half.Z + 24))
		local h = workspace:Raycast(p, Vector3.new(0, -40, 0), rp)
		at[#at + 1] = h and h.Position or p - Vector3.new(0, 13, 0)
	end
	fxRemote:FireAllClients({ v = m, smoke = at, time = SMOKE_TIME })
	task.spawn(function() -- nobody sees who stands behind it (EnemyBrain and SoldierBrain read SmokeUntil)
		for _ = 1, SMOKE_TIME * 2 do
			task.wait(0.5)
			local who = {}
			for _, p in ipairs(Players:GetPlayers()) do who[#who + 1] = p.Character end
			for _, n in ipairs({ "Enemies", "Allies" }) do local g = workspace:FindFirstChild(n) for _, x in ipairs(g and g:GetChildren() or {}) do if x:IsA("Model") then who[#who + 1] = x end end end
			for _, c in ipairs(who) do
				local r = c:FindFirstChild("HumanoidRootPart")
				if r then for _, q in ipairs(at) do if (r.Position - q).Magnitude < 13 then c:SetAttribute("SmokeUntil", now() + 0.9) break end end end
			end
			if m.Parent then for _, s in ipairs(m.Seats:GetChildren()) do local h = s:IsA("Seat") and s.Occupant or s:IsA("VehicleSeat") and s.Occupant if h and (vehFrame(m).Position - at[4]).Magnitude < 60 then h.Parent:SetAttribute("SmokeUntil", now() + 0.9) end end end
		end
	end)
end
crewInput = function(p, hum, seat, m, st, what, on)
	local d = VData.of(m)
	if not d and what == "seat" then d = VData.car(m) end -- a truck: change seats, nothing else
	if not d then return false end
	local crew = VData.isCrew(d, seat.Name)
	if what == "seat" then
		if os.clock() - (st.seatAt and st.seatAt[p] or 0) < 0.6 or hum:GetState() == Enum.HumanoidStateType.Dead then return true end
		st.seatAt = st.seatAt or setmetatable({}, { __mode = "k" })
		st.seatAt[p] = os.clock()
		local list, me = {}, nil
		for _, e in ipairs(d.seats) do list[#list + 1] = e[1] if e[1] == seat.Name then me = #list end end
		local to
		if type(on) == "string" then to = m.Seats:FindFirstChild(on)
		else
			for i = 1, #list - 1 do
				local s = m.Seats:FindFirstChild(list[(me - 1 + i) % #list + 1])
				-- from a crew seat to the next crew seat; from the back of the vehicle to the crew first
				if s and not s.Occupant and (VData.isCrew(d, s.Name) or not crew) then to = s break end
			end
		end
		if to and not to.Occupant and to ~= seat then takeSeat(m, st, hum, seat, to)
		elseif gameHint then gameHint:FireClient(p, "Every seat is taken.", "locked") end
		return true
	elseif what == "lock" then
		if seat.Name ~= "DriveSeat" and m:GetAttribute("Owner") ~= p.UserId then return true end
		local i = table.find(VData.LOCKS, m:GetAttribute("Lock") or "EVERYONE") or 1
		m:SetAttribute("Lock", VData.LOCKS[i % #VData.LOCKS + 1])
		m:SetAttribute("Owner", p.UserId)
		return true
	elseif what == "hatch" then
		if VData.HATCH[seat.Name] then hatch(m, seat, hum, seat:GetAttribute("Out") ~= true) end
		return true
	elseif what == "smoke" then
		if crew then smokeScreen(m, st) end
		return true
	elseif what == "aps" then
		if crew and _G.TLN_APS then _G.TLN_APS(m) end
		return true
	elseif what == "repair" then
		if crew and _G.TLN_CrewRepair then
			local ok, why = _G.TLN_CrewRepair(m, p, on == true)
			if on and not ok and why and gameHint then gameHint:FireClient(p, why == "STOP FIRST" and "Stop first, then repair." or "Nothing to repair.", "info") end
		end
		return true
	elseif what == "spot" then -- the commander points at something: his side sees it for a while
		if crew and typeof(on) == "Instance" and on:IsA("Model") and on:IsDescendantOf(workspace) and os.clock() - (st.spotAt or 0) > 1.5 then
			st.spotAt = os.clock()
			for _, q in ipairs(Players:GetPlayers()) do
				if not _G.TLN_War or q:GetAttribute("WarSide") == p:GetAttribute("WarSide") then fxRemote:FireClient(q, { v = m, spot = on, time = 9 }) end
			end
		end
		return true
	end
	return false
end

local function setup(m, spawnPart)
	local ch = m.Chassis
	local state = { model = m, spawn = spawnPart, idleSince = 0, flippedSince = nil, hits = {} }
	live[m] = state
	-- vehicle frame (ground point) relative to the chassis, for exits and the client
	ch:SetAttribute("ChToVeh", ch.CFrame:ToObjectSpace(m.PrimaryPart.CFrame))
	local driveSeat = m.Seats.DriveSeat
	for _, seat in ipairs(m.Seats:GetChildren()) do
		local last
		seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			local hum = seat.Occupant
			local door = seat:GetAttribute("Door")
			if door and seat.Name ~= "Gunner" then m:SetAttribute("Door_" .. door, now()) end
			if hum then
				last = hum
				local root = hum.Parent:FindFirstChild("HumanoidRootPart")
				local from = state.from and state.from[hum]
				if root then
					state.off = state.off or {}
					state.off[seat] = seatOffset(seat, root)
					if from then boardRemote:FireAllClients(hum.Parent, m, seat.Name, "in", from, state.off[seat], now()) end
				end
				if state.from then state.from[hum] = nil end
				setGroup(hum.Parent, "Riders")
				hum.Parent:SetAttribute("InVehicle", true) -- anomalies can claw riders but not drag them out
				local who = Players:GetPlayerFromCharacter(hum.Parent)
				if who and m:GetAttribute("Owner") == nil and VData.isCrew(VData.of(m), seat.Name) then m:SetAttribute("Owner", who.UserId) end
				if seat:GetAttribute("Closed") and not hum.Parent:FindFirstChild("ArmourShield") then -- behind steel: nothing gets at you until the vehicle is gone
					local ff = Instance.new("ForceField")
					ff.Name, ff.Visible, ff.Parent = "ArmourShield", false, hum.Parent
				end
				if seat == driveSeat then
					local p = Players:GetPlayerFromCharacter(hum.Parent)
					if p then m:SetAttribute("Driver", p.UserId) end
					-- the wheels stay still until the driver is really in the seat
					task.delay(from and (VData.of(m) and VData.boardTime(VData.of(m), seat.Name) + 0.35 or BOARD_TIME) or 0, function()
						if seat.Occupant ~= hum or not m.Parent then return end
						ch.Anchored = false
						if p then pcall(function() ch:SetNetworkOwner(p) end) end
					end)
					local st = Instance.new("Sound")
					local eng = ch:FindFirstChild("Engine")
					st.SoundId = not (eng and eng.IsPlaying) and START_SOUND or ""
					st.Volume = 0.8
					st.Parent = ch
					st:Play()
					game:GetService("Debris"):AddItem(st, 4)
					if eng then eng:Play() end
				end
			elseif state.moving and state.moving[last] then -- only to another seat in here
				last = nil
				if seat == driveSeat then
					m:SetAttribute("Driver", nil)
					if not ch.Anchored then pcall(function() ch:SetNetworkOwner(nil) end) end
					state.idleSince = os.clock()
					m:SetAttribute("Handbrake", nil)
				end
				seat:SetAttribute("Out", nil)
			else
				seat:SetAttribute("Out", nil)
				local char = last and last.Parent
				last = nil
				if char and char.Parent then
					char:SetAttribute("InVehicle", nil)
					local ff = char:FindFirstChild("ArmourShield")
					if ff then game:GetService("Debris"):AddItem(ff, 1.2) end
					local r = char:FindFirstChild("HumanoidRootPart")
					if r and m.Parent then
						-- stay non-colliding with the vehicle until standing clear of it
						task.defer(function()
							local h = char:FindFirstChildOfClass("Humanoid")
							local alive = h and h.Health > 0
							if r.Parent and m.Parent then
								Safety.place(char, exitPoint(m, seat, char))
								-- hold them where they will stand while the way out is drawn (not from a moving truck)
								if alive and state.off and state.off[seat] and ch.AssemblyLinearVelocity.Magnitude < 14 then
									r.Anchored = true
									boardRemote:FireAllClients(char, m, seat.Name, "out", vehFrame(m):ToObjectSpace(r.CFrame), state.off[seat], now())
									task.delay((VData.of(m) and 1.5 or LEAVE_TIME) - 0.1, function() if r.Parent then r.Anchored = false end end)
								end
							end
							task.delay((VData.of(m) and 1.5 or LEAVE_TIME) + 0.2, function() if char.Parent and h and not h.SeatPart then setGroup(char, "Default") end end)
						end)
					else
						setGroup(char, "Default")
					end
				end
				if seat == driveSeat then
					m:SetAttribute("Driver", nil)
					if not ch.Anchored then pcall(function() ch:SetNetworkOwner(nil) end) end
					if ch:FindFirstChild("Engine") then ch.Engine:Stop() end
					state.idleSince = os.clock()
					m:SetAttribute("Handbrake", nil)
					if ch.AssemblyLinearVelocity.Magnitude < 2 then ch.Anchored = true end -- parked: it stays exactly as it stands
				end
			end
		end)
	end
	-- prompts
	for _, pr in ipairs(ch:GetDescendants()) do
		if pr:IsA("ProximityPrompt") and pr.Name == "VehiclePrompt" then
			pr.Triggered:Connect(function(p)
				local ok, hum = canEnter(p)
				if not ok or m:GetAttribute("Unbuilt") or m:GetAttribute("Wreck") then return end
				if VData.of(m) and not mayBoard(p, m) then if gameHint then gameHint:FireClient(p, "The crew keeps it shut.", "locked") end return end
				if _G.TLN_War and m:GetAttribute("WarSide") and m:GetAttribute("WarSide") ~= p:GetAttribute("WarSide") then return end -- not yours
				local order = string.split(pr:GetAttribute("Seats"), ",")
				-- on the Highway the truck is the whole game: whoever gets in first gets the wheel, whichever door they used
				if workspace:GetAttribute("PlaceMode") == "Endless" and order[1] ~= "Gunner" and not VData.of(m) then table.insert(order, 1, "DriveSeat") end
				for _, sn in ipairs(order) do
					local seat = m.Seats:FindFirstChild(sn)
					if seat and not seat.Occupant then
						local root = hum.Parent:FindFirstChild("HumanoidRootPart")
						state.from = state.from or {}
						state.from[hum] = root and vehFrame(m):ToObjectSpace(root.CFrame) or nil
						seat:Sit(hum)
						return
					end
				end
			end)
		end
	end
	-- running over anomalies: a touch on the colliders (the sweep below catches the rest)
	for _, col in ipairs(m.Colliders:GetChildren()) do
		col.Touched:Connect(function(other)
			local enemies = workspace:FindFirstChild("Enemies")
			if not enemies or not other:IsDescendantOf(enemies) then return end
			local em = other
			while em.Parent ~= enemies do em = em.Parent end
			local speed = ch.AssemblyLinearVelocity.Magnitude
			if speed >= (m:GetAttribute("Tracked") and 5 or 12) then hitEnemy(m, state, em, speed) end
		end)
	end
end

local function spawnAt(sp)
	local m = build(sp)
	if m then setup(m, sp) end
	if m and _G.TLN_ArmVehicle then _G.TLN_ArmVehicle(m) end
	return m
end

for _, sp in ipairs(spawns:GetChildren()) do
	if sp:IsA("BasePart") then
		sp.Transparency = 1
		sp.CanCollide = false
		sp.CanQuery = false
		sp.CanTouch = false
		if sp.Name:sub(1, 5) ~= "Test_" or game:GetService("RunService"):IsStudio() then spawnAt(sp) end -- the test machines stand there in Studio only
	end
end

-- admin summon (ChatCommands ;humvee / ;convoy): a working HMV on solid ground anywhere
-- in the ward. A hidden spawn part is added to VehicleSpawns so the vehicle even
-- respawns at its summon point if it's ever lost, exactly like the map's own HMVs.
_G.TLN_AdminSpawnVehicle = function(pos, name, facePos, nation, once)
	if typeof(pos) ~= "Vector3" then return nil end
	name = name or "TLN_HMV"
	if not templates:FindFirstChild(name) then return nil end
	local look = Vector3.new(0, 0, -1)
	if typeof(facePos) == "Vector3" then
		local d = Vector3.new(facePos.X - pos.X, 0, facePos.Z - pos.Z)
		if d.Magnitude > 1 then look = d.Unit end
	end
	local sp = Instance.new("Part")
	sp.Name = "AdminSummon_" .. name
	sp.Anchored = true
	sp.Transparency = 1
	sp.CanCollide = false
	sp.CanQuery = false
	sp.CanTouch = false
	sp.Size = Vector3.new(2, 1, 2)
	sp:SetAttribute("Vehicle", name)
	sp:SetAttribute("Nation", nation)
	sp:SetAttribute("Once", once) -- called in, not parked here: it does not come back
	sp.CFrame = CFrame.lookAt(pos, pos + look) -- placeCFrame drops it onto the real ground
	sp.Parent = spawns
	return spawnAt(sp)
end

-- sweep the box the HMV is driving into (10 times a second): anything in it gets hit
local sweepParams = OverlapParams.new()
sweepParams.FilterType = Enum.RaycastFilterType.Include
task.spawn(function()
	while true do
		task.wait(0.1)
		local enemies = workspace:FindFirstChild("Enemies")
		if enemies then
			sweepParams.FilterDescendantsInstances = { enemies }
			for m, st in pairs(live) do
				local ch = m:FindFirstChild("Chassis")
				if ch and (m:GetAttribute("Driver") or _G.TLN_VehicleBot and _G.TLN_VehicleBot[m]) and not ch.Anchored then
					local v = ch.AssemblyLinearVelocity
					local speed = v.Magnitude
					-- (Dec 22) no brake stops it this fast: it hit something solid
					local lost = (st.lastSpeed or 0) - speed
					if lost > 20 and os.clock() - (st.crashAt or 0) > 0.6 then
						st.crashAt = os.clock()
						local power = math.clamp((lost - 20) / 50, 0.1, 1)
						inputRemote:FireAllClients("crash", m, power)
						local hk = game:GetService("ServerStorage"):FindFirstChild("GameHooks")
						local api = m.Name == "TLN_HMV" and hk and hk:FindFirstChild("ConvoyServiceAPI")
						if api then pcall(function() api:Invoke("DamageHull", math.floor(30 + power * 150), true) end) end
						if _G.ReportEnemyNoise then pcall(_G.ReportEnemyNoise, ch.Position, 160) end
					end
					st.lastSpeed = speed
					if speed >= (m:GetAttribute("Tracked") and 6 or 12) then
						local frame = ch.CFrame * ch:GetAttribute("ChToVeh")
						local fwd = frame.LookVector:Dot(v) >= 0 and 1 or -1
						local reach = speed * 0.12 + 2
						local dd = VData.of(m)
						local box = frame * CFrame.new(0, 4.5, fwd * (-(dd and dd.half.Z or 10) - reach / 2))
						local seen = {}
						for _, part in ipairs(workspace:GetPartBoundsInBox(box, Vector3.new(dd and dd.half.X * 2 + 0.6 or 9.5, 7, reach + 3), sweepParams)) do
							local em = part
							while em and em.Parent ~= enemies do em = em.Parent end
							if em and not seen[em] then
								seen[em] = true
								hitEnemy(m, st, em, speed)
							end
						end
					end
				end
			end
		end
	end
end)

-- Dec 11 watchdog: nobody stays stuck. A character marked InVehicle (or still in the Riders
-- collision group) without a seat is cleaned up; one standing inside a vehicle's colliders
-- after getting out is moved to a clear spot beside it.
local colParams = OverlapParams.new()
colParams.FilterType = Enum.RaycastFilterType.Include
local function watchdog()
	local cols = {}
	for m in pairs(live) do
		local c = m:FindFirstChild("Colliders")
		if c then table.insert(cols, c) end
	end
	colParams.FilterDescendantsInstances = cols
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local r = char and char:FindFirstChild("HumanoidRootPart")
		if hum and r and not hum.SeatPart then
			if char:GetAttribute("InVehicle") then char:SetAttribute("InVehicle", nil) end
			if r.CollisionGroup == "Riders" and not r.Anchored then setGroup(char, "Default") end
			if #cols > 0 then
				local inside = workspace:GetPartBoundsInBox(r.CFrame, Vector3.new(1.6, 4.4, 1.6), colParams)
				local hit = inside[1]
				local m = hit and hit:FindFirstAncestorOfClass("Model")
				while m and m.Parent ~= folder do m = m:FindFirstAncestorOfClass("Model") end
				if m and m:FindFirstChild("Chassis") then
					local ch = m.Chassis
					local frame = ch.CFrame * ch:GetAttribute("ChToVeh")
					local side = (r.Position - frame.Position):Dot(frame.RightVector) > 0 and "R" or "L"
					Safety.place(char, (Safety.exitCFrame(m, frame, m.Seats.DriveSeat, char, exitsFor(m), side)))
				end
			end
		end
	end
end

-- upkeep: park, right, respawn, engine noise / pitch
local accNoise = 0
local accWatch = 0
while true do
	local dt = task.wait(0.25)
	accNoise += dt
	accWatch += dt
	if accWatch >= 1 then
		accWatch = 0
		pcall(watchdog)
	end
	for m, st in pairs(live) do
		local ch = m:FindFirstChild("Chassis")
		if not m.Parent or not ch then
			live[m] = nil
			if st.spawn:GetAttribute("Once") then st.spawn:Destroy()
			elseif st.spawn.Parent then task.delay(20, function() if st.spawn.Parent then spawnAt(st.spawn) end end) end
		else
			local pos = ch.Position
			local speed = ch.AssemblyLinearVelocity.Magnitude
			local driver = m:GetAttribute("Driver")
			if m:GetAttribute("Wreck") then continue end
			if pos.Y < -80 then
				m:Destroy()
			elseif not driver and not ch.Anchored and not (_G.TLN_VehicleBot and _G.TLN_VehicleBot[m]) then
				if speed < 1.5 and os.clock() - st.idleSince > 2 then
					ch.Anchored = true
				elseif speed >= 1.5 then
					st.idleSince = os.clock()
				end
			end
			-- (Dec 26) nobody aboard: it is anybody's again; standing where it came from, or by an ammo box, it takes on rounds
			local vd = VData.of(m)
			if vd then
				local any = false
				for _, x in ipairs(m.Seats:GetChildren()) do if x.Occupant then any = true break end end
				if not any then m:SetAttribute("Owner", nil) m:SetAttribute("Lock", nil) end
				if os.clock() - (st.armAt or 0) > 2.5 then
					st.armAt = os.clock()
					local near = false
					if speed < 3 and _G.TLN_VehicleRearm then
						near = st.spawn.Parent ~= nil and not st.spawn:GetAttribute("Once") and (st.spawn.Position - pos).Magnitude < 40
						local wf = workspace:FindFirstChild("WarFx")
						for _, b in ipairs(not near and wf and wf:GetChildren() or {}) do if b.Name == "WarBox" and (b:GetPivot().Position - pos).Magnitude < 34 then near = true break end end
						for _, b in ipairs(not near and game:GetService("CollectionService"):GetTagged("VehicleSupply") or {}) do if ((b:IsA("Model") and b:GetPivot().Position or b.Position) - pos).Magnitude < 45 then near = true break end end
					end
					m:SetAttribute("Arming", near and _G.TLN_VehicleRearm(m, 0.09) or nil)
				end
			end
			-- flipped: right it once it's slow
			if ch.CFrame.UpVector.Y < 0.35 and speed < 4 then
				st.flippedSince = st.flippedSince or os.clock()
				if os.clock() - st.flippedSince > 3 then
					st.flippedSince = nil
					local look = ch.CFrame.LookVector
					local flat = Vector3.new(look.X, 0, look.Z)
					if flat.Magnitude < 0.1 then flat = Vector3.new(0, 0, -1) end
					local ground = m.PrimaryPart.Position
					m:PivotTo(CFrame.lookAt(ground + Vector3.new(0, 4, 0), ground + Vector3.new(0, 4, 0) + flat.Unit))
					ch.AssemblyLinearVelocity = Vector3.zero
					ch.AssemblyAngularVelocity = Vector3.zero
				end
			else
				st.flippedSince = nil
			end
			if driver or not ch.Anchored and _G.TLN_VehicleBot and _G.TLN_VehicleBot[m] then
				if accNoise >= 1.5 and _G.ReportEnemyNoise then
					pcall(_G.ReportEnemyNoise, pos, Tune.NOISE_BASE * (m:GetAttribute("Tracked") and 2 or 1) + speed)
				end
			end
		end
	end
	if accNoise >= 1.5 then accNoise = 0 end
end

-- (steady 1) Jan 2 2027
