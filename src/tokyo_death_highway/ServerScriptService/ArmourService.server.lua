--!nocheck
-- ArmourService (ServerScriptService, match places, Dec 26 2026): what happens to a vehicle that gets hit.
--   _G.TLN_VehicleHurt(model, damage, attacker, kind, from)   kind: bullet | hmg | cannon | shell | missile | blast (VehicleData armour)
--     -> true when it did something. Tanks take less from the front and more from behind; your own side cannot hurt you in a war.
--   _G.TLN_ArmVehicle(model)   gives it its health (attributes WarHP / WarMaxHP: the engineer's repair tool uses the same ones)
-- (Jan 1 2027, DIRECTIVE ZERO) penetration: a round that says what it can do (info = { pen | heat, normal, dir }) is measured against the plate it
--   meets (ArmourData). In: it breaks what lies on its way and hurts who sits there (nobody dies of it). Blocked or bounced: next to nothing.
--   Armour kit: Kit_HF, Kit_HL ... true while the tiles on that side are whole. APS: how many missiles it can still shoot down, APSOn = awake until, APSNext = when the
--   next charge is ready. _G.TLN_Intercept(pos, step, from, by) -> true: the APS of a vehicle got it. _G.TLN_VehicleRefit(model): all of it new.
--   The shooter reads the result under his crosshair (remote MountedGunFx, { word, good }), the crew too ({ crew, word }).
-- At zero it burns out: whoever sits in it is thrown out hurt, a T-80 loses its turret, and the black hull stands there as cover for a while.
local Players, RS, SS = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local Debris = game:GetService("Debris")
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
if not require(Modules:WaitForChild("PlaceConfig")).isMatch() then return end
local Data = require(Modules:WaitForChild("VehicleData"))
local War = Modules:FindFirstChild("WarConfig") and require(Modules.WarConfig)
local A = require(Modules:WaitForChild("ArmourData"))
local function gunFx() return HG:WaitForChild("Remotes"):FindFirstChild("MountedGunFx") end
local function tell(p, t) local r = gunFx() if r and typeof(p) == "Instance" and p:IsA("Player") then r:FireClient(p, t) end end
local function tellCrew(m, word, bad)
	for _, s in ipairs(m:FindFirstChild("Seats") and m.Seats:GetChildren() or {}) do
		local o = (s:IsA("Seat") or s:IsA("VehicleSeat")) and s.Occupant
		local p = o and Players:GetPlayerFromCharacter(o.Parent)
		if p then tell(p, { crew = true, word = word, good = not bad }) end
	end
end
local vehicles = workspace:WaitForChild("Vehicles", 60)
if not vehicles then return end
local WRECK = 45 -- seconds a burnt hull stays

local watch
local function frameOf(m) local ch = m:FindFirstChild("Chassis") local t = ch and ch:GetAttribute("ChToVeh") return typeof(t) == "CFrame" and ch.CFrame * t or m:GetPivot() end

local function arm(m)
	if m:GetAttribute("WarHP") or m:GetAttribute("Wreck") then return end
	local d = Data.of(m)
	local hp = d and d.hp
	if not hp then local a = Data.air(m) hp = a and a.hp end
	if not hp and War and War.on() then hp = Data.CARS[m.Name] and Data.CARS[m.Name].hp or War.VEHICLE_HP[m.Name] end -- the Humvee of the Highway has its own hull
	if not hp then return end
	m:SetAttribute("WarHP", hp)
	m:SetAttribute("WarMaxHP", hp)
	if A.has(m) then
		if A.guard(m) then m:SetAttribute("APS", A.APS.charges) end
		for _, k in ipairs(A.SECTORS) do m:SetAttribute("Kit_" .. k, true) end
	end
	watch(m)
end
_G.TLN_ArmVehicle = arm
task.defer(function() for _, m in ipairs(vehicles:GetChildren()) do arm(m) end end)
vehicles.ChildAdded:Connect(function(m) task.delay(0.4, function() if m.Parent then arm(m) end end) end)

local function emitter(at, kind, scale)
	local e = Instance.new("ParticleEmitter")
	e.Name = kind
	if kind == "Fire" then
		e.Texture = "rbxasset://textures/particles/fire_main.dds"
		e.Color = ColorSequence.new(Color3.fromRGB(255, 214, 150), Color3.fromRGB(214, 78, 24))
		e.LightEmission, e.LightInfluence = 0.7, 0
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.4 * scale), NumberSequenceKeypoint.new(1, 0.6 * scale) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime, e.Rate, e.Speed = NumberRange.new(0.5, 1), 26, NumberRange.new(3, 7)
	else
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(Color3.fromRGB(34, 32, 30))
		e.LightInfluence = 1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3 * scale), NumberSequenceKeypoint.new(1, 13 * scale) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(0.6, 0.7), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime, e.Rate, e.Speed = NumberRange.new(4, 6), 9, NumberRange.new(5, 9)
		e.Acceleration = Vector3.new(1.5, 2, 0)
	end
	e.SpreadAngle, e.Rotation, e.RotSpeed = Vector2.new(14, 14), NumberRange.new(0, 360), NumberRange.new(-30, 30)
	e.Parent = at
	return e
end

local function wreck(m, attacker)
	if m:GetAttribute("Wreck") then return end
	m:SetAttribute("Wreck", true)
	m:SetAttribute("WarHP", nil)
	m:SetAttribute("Driver", nil)
	for _, a in ipairs({ "Mod_Tail", "Mod_Engine", "Mod_TrackL", "Mod_TrackR", "Mod_Turret", "Mod_Gun", "Fire", "RepairFrom", "RepairAt", "APS", "APSOn", "APSNext", "Kit_HF", "Kit_HL", "Kit_HR", "Kit_TF", "Kit_TL", "Kit_TR" }) do m:SetAttribute(a, nil) end
	local ch = m:FindFirstChild("Chassis")
	local old = ch and ch:FindFirstChild("ModSmoke")
	if old then old:Destroy() end
	local d = Data.of(m)
	if not ch then m:Destroy() return end
	local frame = frameOf(m)
	for _, s in ipairs(m:GetDescendants()) do
		if s:IsA("ProximityPrompt") then s:Destroy()
		elseif (s:IsA("Seat") or s:IsA("VehicleSeat")) then
			local h = s.Occupant
			s.Disabled = true
			if h then
				local char = h.Parent
				local ff = char and char:FindFirstChild("ArmourShield")
				if ff then ff:Destroy() end
				s:Sit(nil)
				h.Sit = false
				if attacker and char then
					char:SetAttribute("LastHitBy", attacker.UserId)
					char:SetAttribute("LastHitStamp", os.clock())
					if attacker.credit then attacker:credit(char) end
				end
				task.delay(0.1, function() if h.Parent then h:TakeDamage(s:GetAttribute("Closed") and 80 or 45) end end)
			end
		end
	end
	local e = ch:FindFirstChild("Engine")
	if e then e:Stop() end
	pcall(function() ch:SetNetworkOwner(nil) end)
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("Light") then p.Enabled = false
		elseif p:GetAttribute("Patch") then p:ClearAllChildren()
		elseif p:IsA("MeshPart") then p.Color = Color3.fromRGB(26, 24, 22) end
	end
	-- the turret of a T-80 sits on its own ammunition
	local turret = d and d.tosses and m:FindFirstChild("TurretYaw")
	local motor = ch:FindFirstChild("Motor_TurretYaw")
	if turret and motor and math.random() < 0.75 then
		motor:Destroy()
		for _, c in ipairs(m.Colliders:GetChildren()) do if c:GetAttribute("WeldTo") == "TurretYaw" then c.CollisionGroup = "Default" end end
		local p = turret.PrimaryPart
		task.defer(function()
			pcall(function() p:SetNetworkOwner(nil) end)
			p.AssemblyLinearVelocity = frame.UpVector * math.random(95, 130) + Vector3.new(math.random(-18, 18), 0, math.random(-18, 18))
			p.AssemblyAngularVelocity = Vector3.new(math.random(-4, 4), math.random(-3, 3), math.random(-4, 4))
		end)
	end
	local at = Instance.new("Attachment")
	at.Name, at.Parent = "Burn", ch
	at.WorldPosition = frame * Vector3.new(0, 6, 1.5)
	local fire = emitter(at, "Fire", d and 1.5 or 1)
	local smoke = emitter(at, "Smoke", d and 1.4 or 1)
	if _G.TLN_Explode then task.defer(_G.TLN_Explode, frame.Position + Vector3.new(0, 4, 0), { radius = d and 20 or 15, damage = 130, building = 260, hurtPlayers = 60, kind = "barrel", player = attacker, noise = 280 }) end
	task.delay(1.5, function() if ch.Parent and ch.AssemblyLinearVelocity.Magnitude < 6 then ch.Anchored = true end end)
	task.delay(WRECK * 0.55, function() if fire.Parent then fire.Enabled = false end end)
	task.delay(WRECK - 5, function() if smoke.Parent then smoke.Enabled = false end end)
	Debris:AddItem(m, WRECK)
end
_G.TLN_WreckVehicle = wreck

-- (Dec 26) what breaks before the hull does. Attributes on the model: Mod_Engine, Mod_TrackL, Mod_TrackR, Mod_Turret, Mod_Gun (1 = whole,
-- 0 = does not work), Fire = true. A crew that stands still can put it right itself: _G.TLN_CrewRepair(model, player, on).
--   VehicleDrive: no track = it stays where it is, no engine = it limps     MountedGun: a stiff turret, a gun that shoots badly and loads slowly
local SHARE = { Engine = 0.26, TrackL = 0.13, TrackR = 0.13, Turret = 0.26, Gun = 0.24 } -- of the whole health, on that spot
local MODS = { "Engine", "TrackL", "TrackR", "Turret", "Gun" }
local burning, fixing = {}, {}
local function engineAt(d) return d.engineFront and -1 or 1 end
local function smokeOf(m, d, on, fire)
	local ch = m:FindFirstChild("Chassis")
	local at = ch and ch:FindFirstChild("ModSmoke")
	if on and ch and not at then
		at = Instance.new("Attachment")
		at.Name, at.Parent = "ModSmoke", ch
		at.WorldPosition = frameOf(m) * Vector3.new(0, 5.6, d.half.Z * 0.62 * engineAt(d))
		local s = emitter(at, "Smoke", 0.8)
		s.Rate = 7
	end
	if at then
		for _, e in ipairs(at:GetChildren()) do if e.Name == "Smoke" then e.Enabled = on == true end end
		local f = at:FindFirstChild("Fire")
		if fire and not f then f = emitter(at, "Fire", 1) elseif f then f.Enabled = fire == true end
	end
end
local function setMod(m, d, name, v)
	v = math.clamp(v, 0, 1)
	if v < 0.02 then v = 0 end
	m:SetAttribute("Mod_" .. name, v < 1 and v or nil)
	if name == "Engine" then smokeOf(m, d, v == 0, m:GetAttribute("Fire")) end
end
local function setFire(m, d, on, by)
	m:SetAttribute("Fire", on or nil)
	burning[m] = on and { t = os.clock(), by = by } or nil
	smokeOf(m, d, on or m:GetAttribute("Mod_Engine") == 0, on)
end
local function hurtPart(m, d, dealt, kind, attacker, pos, part)
	local max = m:GetAttribute("WarMaxHP") or d.hp
	local l = frameOf(m):PointToObjectSpace(pos)
	local on = part and part:GetAttribute("WeldTo")
	local name
	if on == "TurretYaw" then name = math.random() < 0.5 and "Turret" or "Gun"
	elseif l.Y < 4 and math.abs(l.X) > d.half.X * 0.5 then name = l.X < 0 and "TrackL" or "TrackR"
	elseif l.Z * engineAt(d) > d.half.Z * 0.4 then name = "Engine" end
	if not name then return end
	local was = m:GetAttribute("Mod_" .. name) or 1
	if was <= 0 then return end
	local v = was - dealt / (max * SHARE[name])
	setMod(m, d, name, v)
	if v <= 0.02 then
		m:SetAttribute("BrokeAt", workspace:GetServerTimeNow())
		if name == "Engine" and kind ~= "blast" and kind ~= "hmg" and math.random() < 0.5 then setFire(m, d, true, attacker) end
	end
end
-- a crew at work: fire out first, then what is broken, then a little of the hull. It has to stand still.
function _G.TLN_CrewRepair(m, p, on)
	local d = Data.of(m)
	if not d or not on then if fixing[m] and fixing[m].p == p then fixing[m] = nil m:SetAttribute("RepairFrom", nil) m:SetAttribute("RepairAt", nil) end return false end
	if fixing[m] or m:GetAttribute("Wreck") then return false end
	local need = m:GetAttribute("Fire") == true
	for _, n in ipairs(MODS) do if (m:GetAttribute("Mod_" .. n) or 1) < 1 then need = true end end
	if A.has(m) then for _, k in ipairs(A.SECTORS) do if not m:GetAttribute("Kit_" .. k) then need = true end end end
	local hp, max = m:GetAttribute("WarHP") or 0, m:GetAttribute("WarMaxHP") or d.hp
	if not need and hp >= max * 0.5 then return false, "NOTHING TO REPAIR" end
	local ch = m:FindFirstChild("Chassis")
	if not ch or ch.AssemblyLinearVelocity.Magnitude > 4 then return false, "STOP FIRST" end
	local class = tostring(p:GetAttribute("WarClass") or "") .. tostring(p:GetAttribute("RoleClass") or "")
	local crewman = class:lower():find("crewman") ~= nil or class:lower():find("engineer") ~= nil
	local long = crewman and 5 or 8
	local t = workspace:GetServerTimeNow()
	fixing[m] = { p = p, at = os.clock() + long, out = os.clock() + math.min(2, long * 0.4) }
	m:SetAttribute("RepairFrom", t) m:SetAttribute("RepairAt", t + long)
	return true
end
task.spawn(function()
	while true do
		task.wait(0.25)
		for m, f in pairs(fixing) do
			local d, ch = Data.of(m), m:FindFirstChild("Chassis")
			local hum = f.p.Character and f.p.Character:FindFirstChildOfClass("Humanoid")
			local seat = hum and hum.SeatPart
			if not m.Parent or not ch or not seat or not seat:IsDescendantOf(m) or ch.AssemblyLinearVelocity.Magnitude > 4 or m:GetAttribute("Wreck") then
				fixing[m] = nil
				m:SetAttribute("RepairFrom", nil) m:SetAttribute("RepairAt", nil)
			else
				if os.clock() > f.out and m:GetAttribute("Fire") then setFire(m, d, false) end
				if os.clock() > f.at then
					fixing[m] = nil
					m:SetAttribute("RepairFrom", nil) m:SetAttribute("RepairAt", nil)
					for _, n in ipairs(MODS) do local v = m:GetAttribute("Mod_" .. n) if v then setMod(m, d, n, math.max(v, 0.65)) end end
					if A.has(m) then local k = 0 for _, n in ipairs(A.SECTORS) do if k < 2 and not m:GetAttribute("Kit_" .. n) then k += 1 m:SetAttribute("Kit_" .. n, true) end end end -- two sets of tiles out of the box on the back
					local hp, max = m:GetAttribute("WarHP"), m:GetAttribute("WarMaxHP")
					if hp and max and hp < max * 0.5 then m:SetAttribute("WarHP", math.min(math.floor(max * 0.5), hp + math.floor(max * 0.12))) end
				end
			end
		end
		for m, b in pairs(burning) do
			local hp, max = m:GetAttribute("WarHP"), m:GetAttribute("WarMaxHP")
			if not m.Parent or not hp or os.clock() - b.t > 26 then burning[m] = nil if m.Parent and Data.of(m) and not m:GetAttribute("Wreck") then setFire(m, Data.of(m), false) end
			else
				b.sum = (b.sum or 0) + max * 0.012 * 0.25
				if b.sum >= 8 then
					hp -= math.floor(b.sum)
					b.sum = 0
					m:SetAttribute("WarHP", math.max(0, hp))
					if hp <= 0 then local driver = m:GetAttribute("Driver") burning[m] = nil wreck(m, b.by) if _G.TLN_War and _G.TLN_War.vehicleKill then pcall(_G.TLN_War.vehicleKill, b.by, m, driver) end end
				end
			end
		end
	end
end)
-- an engineer with his tool (RosterService, ClassActions put the health up): the parts come back with the hull
watch = function(m)
	local last = m:GetAttribute("WarHP")
	m:GetAttributeChangedSignal("WarHP"):Connect(function()
		local hp, max, d = m:GetAttribute("WarHP"), m:GetAttribute("WarMaxHP"), Data.of(m)
		if d and hp and last and max and hp > last + max * 0.1 then
			for _, n in ipairs(MODS) do local v = m:GetAttribute("Mod_" .. n) if v then setMod(m, d, n, v + (hp - last) / max * 1.6) end end
			if m:GetAttribute("Fire") then setFire(m, d, false) end
			if A.has(m) then for _, n in ipairs(A.SECTORS) do if not m:GetAttribute("Kit_" .. n) then m:SetAttribute("Kit_" .. n, true) break end end end
		end
		last = hp
	end)
end

---------------------------------------------------------------------------- what lies behind the plate
local DEEP = { bullet = 2, hmg = 3, cannon = 6, shell = 12, missile = 11 }
local HARM = { bullet = 4, hmg = 7, cannon = 14, shell = 62, missile = 70 } -- to somebody who sits in the way
local function inside(m, d, pos, dir, kind, by)
	local hit = {}
	local frame = frameOf(m)
	local deep = DEEP[kind] or 6
	local ammo, r = A.store(m, d)
	ammo = ammo and ammo.Position
	for k = 1, deep do
		local q = pos + dir * k
		local l = frame:PointToObjectSpace(q)
		if l.Z * engineAt(d) > d.half.Z * 0.42 and l.Y < 7 then hit.engine = true end
		if ammo and (q - ammo).Magnitude < r then hit.ammo = true end
	end
	for _, s in ipairs(m.Seats:GetChildren()) do
		local o = (s:IsA("Seat") or s:IsA("VehicleSeat")) and s:GetAttribute("Closed") and s.Occupant
		if o and o.Health > 0 then
			local v = s.Position + Vector3.new(0, 1.4, 0) - pos
			local along = math.clamp(v:Dot(dir), 0, deep)
			if (v - dir * along).Magnitude < 2.5 then
				hit.crew = true
				hit.men = hit.men or {}
				hit.men[#hit.men + 1] = s.Name
				local harm = math.min((HARM[kind] or 10) * (0.8 + math.random() * 0.4), o.Health - 15) -- hurt, never dead: the vehicle is what has to be beaten
				if harm > 0 then
					local ff = o.Parent and o.Parent:FindFirstChild("ArmourShield")
					if ff then ff.Parent = nil end
					o:TakeDamage(harm)
					if ff then ff.Parent = o.Parent end
				end
			end
		end
	end
	return hit
end
local WORDS = { Engine = "ENGINE BROKEN", TrackL = "TRACK BROKEN", TrackR = "TRACK BROKEN", Turret = "TURRET BROKEN", Gun = "GUN BROKEN" }
local lastWord, lastView = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local function result(by, kind, t, m) -- a fast gun says it three times a second, not ten
	if typeof(by) ~= "Instance" then return end
	local n = os.clock()
	local w = lastWord[by]
	if (kind == "hmg" or kind == "cannon" or kind == "bullet") and w and w.word == t.word and n - w.at < 0.35 then return end
	lastWord[by] = { word = t.word, at = n }
	t.name = Data.any(m) and Data.any(m).name or nil
	tell(by, t)
end

function _G.TLN_VehicleHurt(m, damage, attacker, kind, from, pos, part, info)
	local hp = tonumber(m:GetAttribute("WarHP"))
	if not hp or (damage or 0) <= 0 then return false end
	if _G.TLN_War and attacker then
		local mine, side = attacker:GetAttribute("WarSide"), m:GetAttribute("WarSide")
		if side ~= nil and side == mine then return false end
	end
	local d = Data.of(m)
	local air = not d and Data.air(m) or nil
	local max = m:GetAttribute("WarMaxHP") or d and d.hp or 1
	local r = d and info and typeof(pos) == "Vector3" and A.look(m, part, pos, info.normal, info.dir, info) or nil
	local f, word, good
	local view -- the picture the gunner gets (HitView): where it came in, how far it went, what it met
	local before = r and { Engine = m:GetAttribute("Mod_Engine"), TrackL = m:GetAttribute("Mod_TrackL"), TrackR = m:GetAttribute("Mod_TrackR"), Turret = m:GetAttribute("Mod_Turret"), Gun = m:GetAttribute("Mod_Gun") }
	if r then
		if m:GetAttribute("GodHull") then return true end
		local key = r.sector and "Kit_" .. r.sector
		local tiles = key and m:GetAttribute(key) and (info.heat or info.pen or 0) >= A.KIT.from
		local v = A.force(info, m, r) * (1 - A.ROLL + math.random() * A.ROLL * 2)
		local through = not r.bounce and v > r.mm
		if tiles then -- the tiles on that side go off, once
			m:SetAttribute(key, nil)
			local fx = gunFx()
			if fx then fx:FireAllClients({ kit = pos, n = info.normal }) end
		end
		if through then
			f = (A.KIND[kind] or 1) * (A.ZONE[r.zone] or 1) * (tiles and A.KIT.harm or 1)
			word, good = tiles and "THROUGH THE ARMOUR KIT" or r.name and r.name .. " PENETRATED" or "PENETRATED", true
		else
			f = info.held or A.HELD[kind] or 0
			word = r.bounce and "BOUNCED OFF" or tiles and "ARMOUR KIT HELD" or "BLOCKED"
		end
		hp -= damage * f
		m:SetAttribute("LastHurt", workspace:GetServerTimeNow())
		if typeof(attacker) == "Instance" and attacker:IsA("Player") and kind ~= "bullet" then
			local ch = m:FindFirstChild("Chassis")
			if ch then view = { m = m, at = ch.CFrame:PointToObjectSpace(pos), dir = ch.CFrame:VectorToObjectSpace(info.dir), n = ch.CFrame:VectorToObjectSpace(info.normal), through = through, bounce = r.bounce == true, mm = math.floor(r.mm + 0.5), force = math.floor(v + 0.5), heat = info.heat ~= nil, kind = kind, place = r.name or r.zone, deep = DEEP[kind] or 6, kit = tiles or nil } end
		end
		if hp > 0 then
			if through then
				local hit = inside(m, d, pos, info.dir, kind, attacker)
				if view then view.engine, view.ammo, view.men = hit.engine, hit.ammo, hit.men end
				hurtPart(m, d, damage * f * 1.1, kind, attacker, pos, part)
				if hit.engine and (m:GetAttribute("Mod_Engine") or 1) > 0 then
					local q = (m:GetAttribute("Mod_Engine") or 1) - damage * f / (max * SHARE.Engine)
					setMod(m, d, "Engine", q)
					if q <= 0.02 and (kind == "shell" or kind == "missile" or kind == "cannon") and math.random() < 0.45 then setFire(m, d, true, attacker) end
				end
				if hit.ammo and math.random() < (kind == "cannon" and 0.03 or kind == "hmg" and 0 or 0.3) then
					word = "AMMUNITION HIT"
					hp -= max * 0.2
					setFire(m, d, true, attacker)
				elseif hit.crew and (kind == "shell" or kind == "missile") then word = "CREW HIT" end
			elseif kind == "shell" or kind == "missile" then hurtPart(m, d, damage * 0.3, kind, attacker, pos, part) end -- what sits outside does not like it: the tracks, the gun
			for n, w in pairs(WORDS) do if (m:GetAttribute("Mod_" .. n) or 1) <= 0 and (before[n] or 1) > 0 then word, good = w, true end end
		end
	else
		f = (d or air) and (d or air).armour[kind or "blast"] or ({ bullet = 0.12, hmg = 0.5, cannon = 1, shell = 1.4, missile = 1.4, blast = 1 })[kind or "blast"] or 1
		if d and typeof(from) == "Vector3" then
			local l = frameOf(m):PointToObjectSpace(from)
			local side = math.abs(l.X) / d.half.X > math.abs(l.Z) / d.half.Z
			f *= side and d.facing.side or l.Z < 0 and d.facing.front or d.facing.rear
		end
		if f <= 0 then return false end
		if m:GetAttribute("GodHull") then return true end -- the truck of the Highway: nothing breaks it
		hp -= damage * f
		if d and typeof(pos) == "Vector3" and hp > 0 then hurtPart(m, d, damage * f, kind, attacker, pos, part) end
		if info and (kind == "shell" or kind == "missile" or kind == "cannon") then word, good = "HIT", true end
		if air and part and hp > 0 then -- the engines on top, the tail rotor at the end of the boom
			local n = part.Name == "Engine" and "Engine" or (part.Name == "Boom" or part.Name == "Fin") and "Tail"
			if n then
				local v = math.clamp((m:GetAttribute("Mod_" .. n) or 1) - damage * f / (air.hp * 0.3), 0, 1)
				m:SetAttribute("Mod_" .. n, v < 0.02 and 0 or v)
			end
		end
	end
	m:SetAttribute("WarHP", math.max(0, math.floor(hp)))
	m:SetAttribute("LastHurt", workspace:GetServerTimeNow())
	if hp <= 0 then
		local driver = m:GetAttribute("Driver")
		wreck(m, attacker)
		if _G.TLN_War and _G.TLN_War.vehicleKill then pcall(_G.TLN_War.vehicleKill, attacker, m, driver) end
		word, good = "DESTROYED", true
	end
	if view then
		view.word, view.good, view.dead = word, good == true, hp <= 0 or nil
		local o = lastView[attacker]
		if not o or o.m ~= m or o.word ~= word or os.clock() - o.at > 0.14 or kind == "shell" or kind == "missile" then
			lastView[attacker] = { m = m, word = word, at = os.clock() }
			tell(attacker, { view = view })
		end
	end
	if word then
		result(attacker, kind, { word = word, good = good == true, v = nil }, m)
		if r and (kind == "shell" or kind == "missile") and hp > 0 then tellCrew(m, good and "WE ARE HIT" or "THE ARMOUR HELD", good) end
	end
	return f > 0, word
end

---------------------------------------------------------------------------- APS: a button. Awake for a few seconds it shoots the missile down before it arrives
-- APS = what is left in the launchers, APSOn = awake until then, APSNext = loaded again then (all server time)
local stamp = function() return workspace:GetServerTimeNow() end
local function crewed(m) for _, s in ipairs(m:FindFirstChild("Seats") and m.Seats:GetChildren() or {}) do if (s:IsA("Seat") or s:IsA("VehicleSeat")) and s.Occupant then return true end end return false end
local function human(m) for _, s in ipairs(m:FindFirstChild("Seats") and m.Seats:GetChildren() or {}) do local o = (s:IsA("Seat") or s:IsA("VehicleSeat")) and s.Occupant if o and Players:GetPlayerFromCharacter(o.Parent) then return true end end return false end
local function asleep(m, fired) -- back to loading
	m:SetAttribute("APSOn", nil)
	m:SetAttribute("APSNext", stamp() + (fired and A.APS.wait or A.APS.empty))
end
function _G.TLN_APS(m) -- the button (VehicleService), or the crew of soldiers
	if not A.guard(m) or m:GetAttribute("Wreck") or not m:GetAttribute("WarHP") or m:GetAttribute("APSOn") or m:GetAttribute("APSNext") or (m:GetAttribute("APS") or 0) < 1 then return false end
	local till = stamp() + A.APS.on
	m:SetAttribute("APSOn", till)
	local fx = gunFx()
	if fx then fx:FireAllClients({ apsOn = m, t = A.APS.on }) end
	task.delay(A.APS.on, function() if m.Parent and m:GetAttribute("APSOn") == till then asleep(m, (m:GetAttribute("APS") or 0) < A.APS.charges) end end)
	return true
end
local warned = setmetatable({}, { __mode = "k" }) -- vehicle -> who shot -> when
local function warn(m, by, far, speed)
	local w = warned[m]
	if not w then w = {} warned[m] = w end
	local key = by or "?"
	if os.clock() - (w[key] or -9) < 2.5 then return end
	w[key] = os.clock()
	for _, s in ipairs(m.Seats:GetChildren()) do
		local o = (s:IsA("Seat") or s:IsA("VehicleSeat")) and s.Occupant
		local p = o and Players:GetPlayerFromCharacter(o.Parent)
		if p then tell(p, { missile = m }) end
	end
	if A.guard(m) and not human(m) and crewed(m) and math.random() < 0.6 then -- soldiers need a moment, and do not always see it
		task.delay(0.35 + math.random() * 0.5, function() if m.Parent then _G.TLN_APS(m) end end)
	end
end
function _G.TLN_Intercept(pos, step, from, by)
	local way = step.Magnitude > 0.01 and step.Unit
	if not way then return false end
	for _, m in ipairs(vehicles:GetChildren()) do
		local ch = m:FindFirstChild("Chassis")
		local to = ch and m:GetAttribute("WarHP") and not m:GetAttribute("Wreck") and ch.Position - pos
		if to and to.Magnitude < A.APS.warn and to:Dot(way) > 0 then
			local side = m:GetAttribute("WarSide")
			local foe = by == nil or (side ~= nil and by:GetAttribute("WarSide") ~= side) or (side == nil and not by:IsA("Player"))
			if foe then
				local off = (to - way * to:Dot(way)).Magnitude
				if off < 20 then warn(m, by) end
				local n = m:GetAttribute("APS")
				if n and n > 0 and m:GetAttribute("APSOn") and to.Magnitude < 75 + step.Magnitude and (ch.Position - from).Magnitude > A.APS.blind + 12 then
					local d = Data.of(m)
					local cf = frameOf(m) * CFrame.new(0, 4.5, 0)
					local hx, hz = d and d.half.X or 7, d and d.half.Z or 14
					local len = step.Magnitude
					for k = 0, math.ceil(len / 6) do -- a fast one covers a lot of ground in one frame
						local q = pos + step * math.min(1, k * 6 / math.max(len, 0.01))
						local l = cf:PointToObjectSpace(q)
						local near = Vector3.new(math.clamp(l.X, -hx, hx), math.clamp(l.Y, -4.5, 4.5), math.clamp(l.Z, -hz, hz))
						if (l - near).Magnitude < A.APS.reach and crewed(m) then
							m:SetAttribute("APS", n - 1)
							if n <= 1 then asleep(m, true) end
							local fx = gunFx()
							if fx then fx:FireAllClients({ aps = q, on = m, dir = way }) end
							if by then tell(by, { word = "SHOT DOWN BY ITS APS", name = d and d.name }) end
							tellCrew(m, "APS STOPPED IT")
							return true, q
						end
					end
				end
			end
		end
	end
	return false
end
function _G.TLN_VehicleRefit(m)
	if not A.has(m) or m:GetAttribute("Wreck") or not m:GetAttribute("WarHP") then return false end
	local took = false
	for _, k in ipairs(A.SECTORS) do if not m:GetAttribute("Kit_" .. k) then m:SetAttribute("Kit_" .. k, true) took = true break end end -- one side at a time
	if A.guard(m) and (m:GetAttribute("APS") or 0) < A.APS.charges then m:SetAttribute("APS", A.APS.charges) m:SetAttribute("APSNext", nil) took = true end
	return took
end
task.spawn(function()
	while true do
		task.wait(0.5)
		local t = workspace:GetServerTimeNow()
		for _, m in ipairs(vehicles:GetChildren()) do
			local at = m:GetAttribute("APSNext")
			if at and t >= at then m:SetAttribute("APS", A.APS.charges) m:SetAttribute("APSNext", nil) end
		end
	end
end)

-- a blast near vehicles (DestructionService in the story, ClassActions in a war). skip = { model = true }-ish list of those the round already hurt
_G.TLN_BlastVehicles = function(pos, radius, damage, attacker, skip)
	if (damage or 0) <= 0 then return end
	for _, m in ipairs(vehicles:GetChildren()) do
		if m:GetAttribute("WarHP") and not (type(skip) == "table" and table.find(skip, m)) then
			local d = Data.of(m)
			local d = d or Data.air(m)
			local cf, size = frameOf(m) * CFrame.new(0, 4.5, 0), d and Vector3.new(d.half.X * 2, 9, d.half.Z * 2) or Vector3.new(9, 8, 20)
			local l = cf:PointToObjectSpace(pos)
			local near = Vector3.new(math.clamp(l.X, -size.X / 2, size.X / 2), math.clamp(l.Y, -size.Y / 2, size.Y / 2), math.clamp(l.Z, -size.Z / 2, size.Z / 2))
			local dist = (l - near).Magnitude
			if dist < radius then _G.TLN_VehicleHurt(m, damage * 1.6 * (1 - dist / radius * 0.6), attacker, "blast", pos, cf * near) end
		end
	end
end
print("[ArmourService] Active")
