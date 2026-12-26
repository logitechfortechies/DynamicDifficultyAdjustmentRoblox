--!nocheck
-- ArmourService (ServerScriptService, match places, Dec 26 2026): what happens to a vehicle that gets hit.
--   _G.TLN_VehicleHurt(model, damage, attacker, kind, from)   kind: bullet | hmg | cannon | shell | missile | blast (VehicleData armour)
--     -> true when it did something. Tanks take less from the front and more from behind; your own side cannot hurt you in a war.
--   _G.TLN_ArmVehicle(model)   gives it its health (attributes WarHP / WarMaxHP: the engineer's repair tool uses the same ones)
-- At zero it burns out: whoever sits in it is thrown out hurt, a T-80 loses its turret, and the black hull stands there as cover for a while.
local Players, RS, SS = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local Debris = game:GetService("Debris")
local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
if not require(Modules:WaitForChild("PlaceConfig")).isMatch() then return end
local Data = require(Modules:WaitForChild("VehicleData"))
local War = Modules:FindFirstChild("WarConfig") and require(Modules.WarConfig)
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
	for _, a in ipairs({ "Mod_Tail", "Mod_Engine", "Mod_TrackL", "Mod_TrackR", "Mod_Turret", "Mod_Gun", "Fire", "RepairFrom", "RepairAt" }) do m:SetAttribute(a, nil) end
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
		end
		last = hp
	end)
end

function _G.TLN_VehicleHurt(m, damage, attacker, kind, from, pos, part)
	local hp = tonumber(m:GetAttribute("WarHP"))
	if not hp or (damage or 0) <= 0 then return false end
	if _G.TLN_War and attacker then
		local mine, side = attacker:GetAttribute("WarSide"), m:GetAttribute("WarSide")
		if side ~= nil and side == mine then return false end
	end
	local d = Data.of(m)
	local air = not d and Data.air(m) or nil
	local f = (d or air) and (d or air).armour[kind or "blast"] or ({ bullet = 0.12, hmg = 0.5, cannon = 1, shell = 1.4, missile = 1.4, blast = 1 })[kind or "blast"] or 1
	if d and typeof(from) == "Vector3" then
		local l = frameOf(m):PointToObjectSpace(from)
		local side = math.abs(l.X) / d.half.X > math.abs(l.Z) / d.half.Z
		f *= side and d.facing.side or l.Z < 0 and d.facing.front or d.facing.rear
	end
	if f <= 0 then return false end
	if m:GetAttribute("GodHull") then return true end -- the truck of the Highway: nothing breaks it
	hp -= damage * f
	if d and typeof(pos) == "Vector3" and hp > 0 then hurtPart(m, d, damage * f, kind, attacker, pos, part) end
	if air and part and hp > 0 then -- the engines on top, the tail rotor at the end of the boom
		local n = part.Name == "Engine" and "Engine" or (part.Name == "Boom" or part.Name == "Fin") and "Tail"
		if n then
			local v = math.clamp((m:GetAttribute("Mod_" .. n) or 1) - damage * f / (air.hp * 0.3), 0, 1)
			m:SetAttribute("Mod_" .. n, v < 0.02 and 0 or v)
		end
	end
	m:SetAttribute("WarHP", math.max(0, math.floor(hp)))
	m:SetAttribute("LastHurt", workspace:GetServerTimeNow())
	if hp <= 0 then
		local driver = m:GetAttribute("Driver")
		wreck(m, attacker)
		if _G.TLN_War and _G.TLN_War.vehicleKill then pcall(_G.TLN_War.vehicleKill, attacker, m, driver) end
	end
	return true
end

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
