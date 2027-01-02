--!nocheck
-- MountedGunService (server, match place) - Dec 11 2026, rebuilt Dec 26 2026
-- Every gun on a vehicle: the Humvee's roof gun, the gunship's door guns, and now turrets with several weapons, a roof gun that rides on a
-- turret, cannons, shells and missiles.
-- Any model in workspace.Vehicles with a Mounts folder is served:
--   * The gunner's client sends where the gun points ("aim", yaw, pitch in degrees; vehicle space, or the turret's space for a gun that sits
--     on a turret), the trigger ("fire", true / false) and which weapon ("pick", n) on remote MountedGun. Only the one who holds the gun is
--     listened to: whoever sits in the mount's Seat, or in AltSeat (the driver) while Seat is empty. Angles are clamped to the gun's arc.
--   * The server fires. A round is a server raycast from the muzzle, worked out from the vehicle frame and the mount's pivots (the
--     server never trusts a client position). Anomalies and soldiers hit take damage credited to the gunner (LastHitBy), vehicles take it
--     through ArmourService, buildings and barrels through GameHooks.WorldShot / Explode like everything else.
--   * Clients draw it: model attributes Aim_<mount> (Vector2 yaw, pitch), Heat_<mount>, Pick_<mount>, Ready_<mount> (server time the next round
--     is loaded), Rounds_<mount>, plus remote MountedGunFx batches for tracers, flashes and sound (MountedGunClient).
--   * NPC gunners (allies, crews): _G.TLN_MountedGun.aim(model, mount, yaw, pitch) / .fire(model, mount, on) / .pick / .aimAt / .mounts(model)
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local SS = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")

local HG = RS:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
if not require(Modules:WaitForChild("PlaceConfig")).isMatch() then return end
local Data = require(Modules:WaitForChild("MountedGunData"))

local Remotes = HG:WaitForChild("Remotes")
local function remoteEvent(name)
	local r = Remotes:FindFirstChild(name) or Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = Remotes
	return r
end
local remote = remoteEvent("MountedGun")
local fx = remoteEvent("MountedGunFx")
local hooks = SS:WaitForChild("GameHooks")
local function worldShotHook()
	return hooks:FindFirstChild("WorldShot")
end

local vehicles = workspace:WaitForChild("Vehicles", 30)
if not vehicles then warn("[MountedGunService] no Workspace.Vehicles") return end

local function now() return workspace:GetServerTimeNow() end
local R = math.rad
local VData = require(Modules:WaitForChild("VehicleData"))

local states = {} -- [model] = { [mountName] = state }
local function real(p) return typeof(p) == "Instance" and p or nil end -- (a soldier stands in for a player: NpcAs)

local function vehFrame(m)
	local ch = m:FindFirstChild("Chassis")
	if ch then
		local t = ch:GetAttribute("ChToVeh")
		if typeof(t) == "CFrame" then return ch.CFrame * t end
		return ch.CFrame
	end
	return m:GetPivot()
end

-- the mount's geometry in vehicle space, from the joints VehicleService built (rest pose)
local function geometry(m, cfg, guns)
	local ch = m:FindFirstChild("Chassis")
	local toVeh = ch and ch:GetAttribute("ChToVeh")
	if not ch or typeof(toVeh) ~= "CFrame" then return nil end
	local vehFromCh = toVeh:Inverse()
	local yawMotor = ch:FindFirstChild("Motor_" .. cfg:GetAttribute("Yaw"))
	if not yawMotor or not yawMotor.Part1 then return nil end
	local g = {}
	local yawModel = yawMotor.Part1.Parent
	g.on = yawModel:GetAttribute("ParentPart") -- it rides on another mount's turret
	g.yawPivot = g.on and yawMotor.C0.Position or (vehFromCh * yawMotor.C0).Position
	local pitchName = cfg:GetAttribute("Pitch") or cfg:GetAttribute("Yaw")
	g.pitchOff = Vector3.zero
	local gunPart = yawMotor.Part1
	if pitchName ~= cfg:GetAttribute("Yaw") then
		local pm = ch:FindFirstChild("Motor_" .. pitchName)
		if not pm then return nil end
		g.pitchOff = pm.C0.Position
		gunPart = pm.Part1
		g.split = true
	end
	if not gunPart then return nil end
	g.muzzle = {}
	for _, id in ipairs(guns) do
		local name = Data[id].muzzle or "Muzzle"
		local a = gunPart:FindFirstChild(name)
		local fixed = not a and yawMotor.Part1:FindFirstChild(name)
		if a and Data[id].muzzles then -- pods left and right take turns
			g.muzzle[id] = { cf = a.CFrame, turn = {} }
			for k, n in ipairs(Data[id].muzzles) do local q = gunPart:FindFirstChild(n) if q then g.muzzle[id].turn[k] = q.CFrame end end
		elseif a then g.muzzle[id] = { cf = a.CFrame } elseif fixed then g.muzzle[id] = { cf = fixed.CFrame, onYaw = true } else return nil end
	end
	g.gunPart = gunPart
	return g
end

-- the frame a mount turns in: the vehicle, or the turret it sits on
local function baseFrame(st)
	local f = vehFrame(st.model)
	local p = st.geo.on and st.parent
	if p then f = f * CFrame.new(p.geo.yawPivot) * CFrame.Angles(0, R(p.yaw + p.centre), 0) end
	return f
end
-- muzzle CFrame in the world for a yaw / pitch (radians, yaw already includes the arc centre)
local function muzzleCFrame(st, id, yaw, pitch)
	local g = st.geo
	local mz = g.muzzle[id]
	local cf = baseFrame(st) * CFrame.new(g.yawPivot) * CFrame.Angles(0, yaw, 0)
	if mz.onYaw then return cf * CFrame.new(mz.cf.Position) * CFrame.Angles(pitch, 0, 0) end
	if g.split then cf = cf * CFrame.new(g.pitchOff) end
	return cf * CFrame.Angles(pitch, 0, 0) * (mz.turn and mz.turn[(st.shots or 0) % #mz.turn + 1] or mz.cf)
end

local function clampAim(st, yawDeg, pitchDeg)
	pitchDeg = math.clamp(pitchDeg, st.low, st.high)
	if st.data.yawLimit then
		yawDeg = math.clamp(yawDeg, -st.data.yawLimit, st.data.yawLimit)
	else
		yawDeg = (yawDeg + 180) % 360 - 180
	end
	return yawDeg, pitchDeg
end

-- who has the gun now
local function holder(st)
	local s = st.seat
	-- (Dec 26) a crew has its jobs: the driver drives, the gunner shoots. Only a driver who is all alone may do both.
	if not s.Occupant and st.alt then
		local alone = true
		for _, o in ipairs(st.crew) do if o ~= st.alt and o.Occupant then alone = false end end
		if alone then s = st.alt end
	end
	local hum = s.Occupant
	return hum and Players:GetPlayerFromCharacter(hum.Parent) or nil, hum
end
-- rounds left of the kind that is chosen (nil = it never runs dry)
local function left(st) return st.w.left and st.w.left[st.w.load] end
local function spend(st) if st.w.left and st.gunner then st.w.left[st.w.load] = math.max(0, st.w.left[st.w.load] - 1) end end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local function refreshFilter(model, player)
	local ex = { model }
	for _, n in ipairs({ "Allies", "GunshipFX", "DestructionFX", "VehicleFX", "Items", "DroppedBags", "SpellFx", "WarGhost" }) do
		local f = workspace:FindFirstChild(n)
		if f then table.insert(ex, f) end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		-- in a war the other side's people are targets
		if p.Character and not (_G.TLN_War and player and p ~= player and p:GetAttribute("WarSide") ~= player:GetAttribute("WarSide") and p.Character:GetAttribute("InVehicle") == nil) then table.insert(ex, p.Character) end
	end
	for _, p in ipairs(Data.edges()) do ex[#ex + 1] = p end
	rayParams.FilterDescendantsInstances = ex
end

local function childOf(part, folder)
	if not folder or not part:IsDescendantOf(folder) then return nil end
	local m = part
	while m.Parent ~= folder do m = m.Parent end
	return m
end
local function bodyOf(part)
	local e = childOf(part, workspace:FindFirstChild("Enemies"))
	if e then return e end
	if _G.TLN_War then
		for _, p in ipairs(Players:GetPlayers()) do if p.Character and part:IsDescendantOf(p.Character) then return p.Character end end
	end
	return nil
end

-- one hit: what the round does to whatever it met. Returns 0 nothing, 1 world, 2 body, 3 vehicle
local function strike(st, d, player, part, pos, normal, dir, from)
	local v = childOf(part, vehicles)
	if v then
		if _G.TLN_VehicleHurt then _G.TLN_VehicleHurt(v, d.vehicle or d.damage, player, d.hurt or "bullet", from, pos, part, { pen = d.pen, heat = d.heat, normal = normal, dir = dir }) end -- (ArmourData: in, blocked, bounced)
		return 3, v
	end
	local em = bodyOf(part)
	if em then
		local h = em:FindFirstChildOfClass("Humanoid")
		if h and h.Health > 0 and not (_G.TLN_War and player and not _G.TLN_War.canHurt(player, em)) then
			local head = part.Name == "Head"
			local dmg = d.damage * (head and d.headMult or 1)
			if player and _G.TLN_RoleMult then dmg *= _G.TLN_RoleMult(player, "gun") end
			if player then
				em:SetAttribute("LastHitBy", player.UserId)
				if _G.TLN_War then em:SetAttribute("LastHitStamp", os.clock()) end
			end
			em:SetAttribute("LastHitZone", head and "Head" or "Torso")
			em:SetAttribute("LastHitKind", "mounted")
			em:SetAttribute("LastHitDirX", dir.X)
			em:SetAttribute("LastHitDirY", math.max(dir.Y, 0.15))
			em:SetAttribute("LastHitDirZ", dir.Z)
			em:SetAttribute("LastShotRagdollForce", d.kind and 110 or 70)
			h:TakeDamage(dmg)
			return 2
		end
		return 0
	end
	if not d.splash then
		local ws = worldShotHook()
		if ws then pcall(function() ws:Fire(real(player), part, pos, normal, d.damage * (d.building or 1)) end) end
	end
	return 1
end
local function burst(st, d, player, pos, hitVehicle, normal)
	local s = d.splash
	if not s then return end
	local big = d.kind ~= "cannon"
	if d.rocket and _G.TLN_Explode then
		_G.TLN_BlastSkip = { hitVehicle or false, st.model }
		_G.TLN_Explode(pos, { radius = s.r, damage = s.dmg, building = s.building, hurtPlayers = s.players, kind = "rocket", player = player, normal = normal, noise = 170 })
		_G.TLN_BlastSkip = nil
		return
	end
	if _G.TLN_Explode then
		_G.TLN_BlastSkip = big and { hitVehicle or false, st.model } or true -- what the round itself already hurt (ClassActions reads it)
		_G.TLN_Explode(pos, { radius = s.r, damage = s.dmg, building = s.building, hurtPlayers = s.players, kind = big and (d.kind == "shell" and "shell" or "missile") or "cannon", player = player, normal = normal, noise = big and 260 or 120, silent = not big })
		_G.TLN_BlastSkip = nil
	end
end

local function aimDir(st, d, id)
	local cf = muzzleCFrame(st, id, R(st.yaw + st.centre), R(st.pitch))
	-- spread: a random direction inside the cone (a gun that took a hit shoots badly)
	local a = math.random() * math.pi * 2
	local s = R((d.spread or 0) * (st.model:GetAttribute("Mod_Gun") == 0 and 5 or 1) + (st.model:GetAttribute("Mod_Gun") == 0 and 0.5 or 0)) * math.sqrt(math.random())
	return cf, (cf * CFrame.Angles(math.sin(a) * s, math.cos(a) * s, 0)).LookVector
end

local heatUp
local function shoot(st, player)
	local d = st.data
	local cf, dir = aimDir(st, d, st.gun)
	refreshFilter(st.model, player)
	local hit = workspace:Raycast(cf.Position, dir * d.range, rayParams)
	local pos = hit and hit.Position or cf.Position + dir * d.range
	local kind = 0
	if hit then
		local v
		kind, v = strike(st, d, player, hit.Instance, hit.Position, hit.Normal, dir, cf.Position)
		if d.splash then burst(st, d, player, pos + hit.Normal * 0.4, v) end
	end
	table.insert(st.hits, pos)
	table.insert(st.kinds, kind)
	spend(st)
	heatUp(st, d)
end
heatUp = function(st, d)
	if d.heatPerShot then
		st.w.heat = math.min(1, st.w.heat + d.heatPerShot)
		if st.w.heat >= 1 then
			st.w.lockUntil = now() + d.overheatLock
			st.firing = false
		end
	end
end

-- a round that really flies (cannon and big gun): it takes a moment, it falls on the way, and what moves can get away from it
local function shell(st, player)
	local d = st.data
	if d.muzzles then st.shots = (st.shots or 0) + 1 end
	local cf, dir = aimDir(st, d, st.gun)
	refreshFilter(st.model, player)
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, rayParams.FilterDescendantsInstances
	local from, pos, v = cf.Position, cf.Position, dir * d.speed
	fx:FireAllClients({ v = st.model, m = st.name, g = st.gun, fly = v, from = from, l = st.w.load })
	local flown, con = 0, nil
	local function step(dt)
		local nv = v - Vector3.new(0, Data.DROP * dt, 0)
		local go = (v + nv) / 2 * dt
		if d.rocket and _G.TLN_Intercept and flown > 30 and _G.TLN_Intercept(pos, go, from, player) then if con then con:Disconnect() end return true end -- the APS got it
		local hit = workspace:Raycast(pos, go, params)
		if hit then
			if con then con:Disconnect() end
			local way = go.Unit
			local kind, veh = strike(st, d, player, hit.Instance, hit.Position, hit.Normal, way, from)
			fx:FireAllClients({ v = st.model, m = st.name, g = st.gun, land = hit.Position, n = hit.Normal, k = kind, l = st.w.load })
			burst(st, d, player, hit.Position + hit.Normal * 0.6, veh, hit.Normal)
			return true
		end
		pos, v = pos + go, nv
		flown += go.Magnitude
		if flown > d.range or pos.Y < -120 then if con then con:Disconnect() end return true end
	end
	spend(st)
	if step(1 / 60) or step(1 / 60) then return end
	con = RunService.Heartbeat:Connect(function(dt) for _ = 1, 2 do if step(math.min(dt, 0.1) / 2) then return end end end)
end

-- rockets in an arc: the tubes turn to the place the gunner chose from above (st.lob) and every rocket comes down somewhere near it
local LOBG = 70
local function arc(from, to, pace)
	local T = 1.5 + (to - from).Magnitude / pace
	return (to - from + Vector3.new(0, LOBG * T * T / 2, 0)) / T, T
end
local function lay(st, dt) -- the box comes round and up
	local d, m = st.data, st.model
	local wy, wp, state = 0, 0, nil
	if st.lob then
		local from = muzzleCFrame(st, st.gun, R(st.yaw + st.centre), R(st.pitch)).Position
		local far = Vector3.new(st.lob.X - from.X, 0, st.lob.Z - from.Z).Magnitude
		if far < d.min then state = "TOO CLOSE" elseif far > d.max then state = "TOO FAR"
		elseif m.Chassis.AssemblyLinearVelocity.Magnitude > 3 then state = "STAND STILL"
		else
			local l = baseFrame(st):VectorToObjectSpace((arc(from, st.lob, d.pace)).Unit)
			wy, wp = math.deg(math.atan2(-l.X, -l.Z)), math.clamp(math.deg(math.asin(math.clamp(l.Y, -1, 1))), st.low, st.high)
			state = "TURNING"
		end
	end
	local tv, el = (st.cfg:GetAttribute("Traverse") or 30) * dt * (m:GetAttribute("Mod_Turret") == 0 and 0.25 or 1), (st.cfg:GetAttribute("Elevate") or 16) * dt
	local dy = (wy - st.yaw + 180) % 360 - 180
	st.yaw = (st.yaw + math.clamp(dy, -tv, tv) + 180) % 360 - 180
	st.pitch += math.clamp(wp - st.pitch, -el, el)
	st.laid = state == "TURNING" and math.abs(dy) < 1.5 and math.abs(wp - st.pitch) < 1.5
	if st.laid then state = "READY" end
	if m:GetAttribute("Lob_" .. st.name) ~= state then m:SetAttribute("Lob_" .. st.name, state) end
	local t = os.clock()
	if t - st.lastAimRep > 0.08 then
		st.lastAimRep = t
		local v = Vector2.new(math.floor(st.yaw * 10) / 10, math.floor(st.pitch * 10) / 10)
		if m:GetAttribute("Aim_" .. st.name) ~= v then m:SetAttribute("Aim_" .. st.name, v) end
	end
end
local function lob(st, player)
	local d = st.data
	local cf = muzzleCFrame(st, st.gun, R(st.yaw + st.centre), R(st.pitch)) * CFrame.new(math.random(-18, 18) / 10, math.random(-9, 9) / 10, 0)
	local from = cf.Position
	local a, q = math.random() * math.pi * 2, math.sqrt(math.random()) * d.near * (0.5 + (st.lob - from).Magnitude / 800)
	local to = st.lob + Vector3.new(math.cos(a) * q, 0, math.sin(a) * q)
	local v, T = arc(from, to, d.pace)
	refreshFilter(st.model, player)
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, rayParams.FilterDescendantsInstances
	fx:FireAllClients({ v = st.model, m = st.name, g = st.gun, fly = v, from = from, l = 1, drop = LOBG, life = T + 1 })
	spend(st)
	local pos, t0, con = from, 0, nil
	con = RunService.Heartbeat:Connect(function(dt)
		dt = math.min(dt, 0.1)
		t0 += dt
		local nv = v - Vector3.new(0, LOBG * dt, 0)
		local go = (v + nv) / 2 * dt
		local hit = workspace:Raycast(pos, go, params)
		if hit then
			con:Disconnect()
			local kind, veh = strike(st, d, player, hit.Instance, hit.Position, hit.Normal, go.Unit, from)
			fx:FireAllClients({ v = st.model, m = st.name, g = st.gun, land = hit.Position, n = hit.Normal, k = kind, l = 1 })
			burst(st, d, player, hit.Position + hit.Normal * 0.6, veh, hit.Normal)
			return
		end
		pos, v = pos + go, nv
		if t0 > T + 3 or pos.Y < -150 then con:Disconnect() end
	end)
end

-- a missile goes where the gunner looks until it meets something
local function missile(st, player)
	local d = st.data
	if d.muzzles then st.shots = (st.shots or 0) + 1 end
	local cf, dir = aimDir(st, d, st.gun)
	local rail = d.rails and st.w.left and st.model:FindFirstChild("Missile" .. (Data.RAILS[9 - math.clamp(left(st) or 8, 1, 8)] or 1))
	if rail and rail.PrimaryPart then -- it leaves its own rail, straight ahead, and turns to where you look on the way
		dir = vehFrame(st.model).LookVector
		cf = CFrame.lookAt(rail.PrimaryPart.Position, rail.PrimaryPart.Position + dir)
	else rail = nil end
	spend(st)
	local f = workspace:FindFirstChild("VehicleFX") or Instance.new("Folder")
	f.Name, f.Parent = "VehicleFX", workspace
	local tpl = HG:FindFirstChild("Vehicles") and HG.Vehicles:FindFirstChild("TLN_ESSS")
	local mesh = rail and rail:FindFirstChildWhichIsA("MeshPart") or tpl and tpl:FindFirstChild("Missile1") and tpl.Missile1:FindFirstChildWhichIsA("MeshPart")
	local p = mesh and mesh:Clone() or Instance.new("Part")
	if not mesh then p.Size, p.Transparency = Vector3.new(0.4, 0.4, 3), 1 end
	p.Name = "TOW"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless, p.CastShadow = false, false, false, false, false, false
	for _, x in ipairs(p:GetChildren()) do if not x:IsA("SurfaceAppearance") then x:Destroy() end end
	local rel = rail and mesh and vehFrame(st.model).Rotation:ToObjectSpace(mesh.CFrame.Rotation) or mesh and mesh.CFrame.Rotation or CFrame.identity
	p.Transparency = mesh and 0 or 1
	p.CFrame = CFrame.lookAt(cf.Position, cf.Position + dir) * rel
	local att = Instance.new("Attachment")
	att.Parent = p
	local vf = Instance.new("VectorForce")
	vf.Attachment0, vf.RelativeTo, vf.ApplyAtCenterOfMass, vf.Force, vf.Parent = att, Enum.ActuatorRelativeTo.World, true, Vector3.yAxis * p:GetMass() * workspace.Gravity, p
	for _, k in ipairs({ { "fire_main", Color3.fromRGB(255, 206, 140), 1.1, 0.12, 0.7 }, { "smoke_main", Color3.fromRGB(190, 188, 182), 1.4, 1.1, 0 } }) do
		local e = Instance.new("ParticleEmitter")
		e.Texture, e.Color, e.LightEmission, e.LightInfluence = "rbxasset://textures/particles/" .. k[1] .. ".dds", ColorSequence.new(k[2]), k[5], 1 - k[5]
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, k[3]), NumberSequenceKeypoint.new(1, k[3] * 2.4) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime, e.Rate, e.Speed = NumberRange.new(k[4] * 0.7, k[4]), 90, NumberRange.new(0, 2)
		e.Parent = att
	end
	p.Parent = f
	pcall(function() p:SetNetworkOwner(nil) end)
	p.AssemblyLinearVelocity = dir * d.speed * 0.6
	Debris:AddItem(p, 8)
	fx:FireAllClients({ v = st.model, m = st.name, g = st.gun, launch = p, t = now(), dir = dir, from = rail and cf.Position or nil })
	local pos, v, flown, t0 = cf.Position, d.speed * 0.6, 0, os.clock()
	local con
	con = RunService.Heartbeat:Connect(function(dt)
		if not p.Parent then con:Disconnect() return end
		v = math.min(d.speed, v + 260 * dt)
		if st.model.Parent and not st.model:GetAttribute("Wreck") and (st.gunner == player or st.npc ~= nil and real(player) == nil) then -- on the wire
			local mz = muzzleCFrame(st, st.gun, R(st.yaw + st.centre), R(st.pitch))
			local want = (mz.Position + mz.LookVector * math.max((pos - mz.Position):Dot(mz.LookVector) + 45, 60) - pos).Unit
			if want:Dot(dir) > 0.2 then dir = dir:Lerp(want, math.min(1, dt * 4.5)).Unit end
		end
		refreshFilter(st.model, player)
		local step = dir * v * dt
		if flown > 30 and _G.TLN_Intercept and _G.TLN_Intercept(pos, step, cf.Position, player) then -- shot down by an APS
			con:Disconnect()
			p.Anchored, p.Transparency = true, 1
			for _, e in ipairs(p:GetDescendants()) do if e:IsA("ParticleEmitter") then e.Enabled = false end end
			Debris:AddItem(p, 1.5)
			return
		end
		local hit = workspace:Raycast(pos, step * 1.15, rayParams)
		flown += step.Magnitude
		if hit or flown > d.range or os.clock() - t0 > 7 then
			con:Disconnect()
			local at = hit and hit.Position or pos
			local _, veh
			if hit then _, veh = strike(st, d, player, hit.Instance, at, hit.Normal, dir, cf.Position) end
			if hit then fx:FireAllClients({ v = st.model, m = st.name, g = st.gun, land = at, n = hit.Normal, k = 1 }) end
			p.Anchored, p.Transparency = true, 1
			for _, e in ipairs(p:GetDescendants()) do if e:IsA("ParticleEmitter") then e.Enabled = false end end
			Debris:AddItem(p, 1.5)
			burst(st, d, player, at + (hit and hit.Normal * 0.6 or Vector3.zero), veh, hit and hit.Normal)
			return
		end
		pos += step
		p.CFrame = CFrame.lookAt(pos, pos + dir) * rel
		p.AssemblyLinearVelocity = dir * v
	end)
end

local function publish(st)
	local m, w, d = st.model, st.w, st.data
	m:SetAttribute("Pick_" .. st.name, st.pick)
	m:SetAttribute("Heat_" .. st.name, math.floor(w.heat * 100 + 0.5) / 100)
	m:SetAttribute("Overheat_" .. st.name, now() < w.lockUntil or nil)
	m:SetAttribute("Rounds_" .. st.name, d.mag and w.rounds or nil)
	m:SetAttribute("Ready_" .. st.name, d.mag and w.readyAt or nil)
	m:SetAttribute("Load_" .. st.name, w.load)
	m:SetAttribute("Left_" .. st.name, w.left and table.concat(w.left, ",") or nil)
	if #st.ws > 1 then local all = {} for i, x in ipairs(st.ws) do all[i] = x.left and table.concat(x.left, ",") or "" end m:SetAttribute("Stock_" .. st.name, table.concat(all, ";")) end
end
-- another kind of round: what is in the barrel has to come out first
local function load(st, n)
	local w, base = st.w, Data[st.gun]
	if not base.ammo or not base.ammo[n] or n == w.load then return end
	w.load = n
	st.data = Data.round(st.gun, n)
	st.firing = false
	st.model:SetAttribute("Firing_" .. st.name, nil)
	if base.mag then w.readyAt = math.max(w.readyAt, now() + base.reload * 0.7) else w.lockUntil = math.max(w.lockUntil, now() + 1.1) end
	publish(st)
end
local function pick(st, n)
	if not st.guns[n] or n == st.pick then return end
	st.pick, st.gun, st.w = n, st.guns[n], st.ws[n]
	st.data = Data.round(st.gun, st.w.load)
	st.low, st.high = st.cfg:GetAttribute("Low") or st.data.pitchMin or st.low, st.cfg:GetAttribute("High") or st.data.pitchMax or st.high
	st.firing, st.acc, st.spin = false, 0, 0
	st.model:SetAttribute("Firing_" .. st.name, nil)
	publish(st)
end

local function stopMount(st)
	st.firing = false
	st.spin = 0
	st.acc = 0
	st.model:SetAttribute("Firing_" .. st.name, nil)
end

local function setup(m, tries)
	if states[m] or not m.Parent then return end
	local mounts = m:FindFirstChild("Mounts")
	local seats = m:FindFirstChild("Seats")
	if not mounts or not seats then return end
	-- VehicleService may still be rigging it (joints, ChToVeh): look again shortly
	local ch = m:FindFirstChild("Chassis")
	if not ch or typeof(ch:GetAttribute("ChToVeh")) ~= "CFrame" then
		if (tries or 0) < 20 then task.delay(0.5, setup, m, (tries or 0) + 1) end
		return
	end
	local list = {}
	for _, cfg in ipairs(mounts:GetChildren()) do
		local guns = {}
		for _, id in ipairs(string.split(cfg:GetAttribute("Guns") or cfg:GetAttribute("Gun") or "", ",")) do if Data[id] then table.insert(guns, id) end end
		local d = Data[guns[1] or ""]
		local seat = seats:FindFirstChild(cfg:GetAttribute("Seat") or "")
		local geo = d and seat and geometry(m, cfg, guns)
		if geo then
			local crew = {}
			local vd = VData.of(m)
			for _, e in ipairs(vd and vd.seats or {}) do if e[2] ~= "ride" and seats:FindFirstChild(e[1]) then crew[#crew + 1] = seats[e[1]] end end
			local st = { model = m, name = cfg.Name, cfg = cfg, data = Data.round(guns[1], 1), crew = crew, gun = guns[1], guns = guns, pick = 1, ws = {}, seat = seat, alt = seats:FindFirstChild(cfg:GetAttribute("AltSeat") or ""), geo = geo, gunPart = geo.gunPart,
				centre = cfg:GetAttribute("YawCentre") or d.yawCentre or 0, -- the arc's middle (door guns: +90 left, -90 right)
				low = cfg:GetAttribute("Low") or d.pitchMin or -10, high = cfg:GetAttribute("High") or d.pitchMax or 30,
				yaw = 0, pitch = 0, firing = false, acc = 0, spin = 0, hits = {}, kinds = {}, lastAimRep = 0, lastHeatRep = 0, lastNoise = 0 }
			for i, id in ipairs(guns) do
				local q = Data[id]
				local l = q.total and { q.total } or nil
				if q.ammo then l = {} for k, a in ipairs(q.ammo) do l[k] = a.n end end
				st.ws[i] = { heat = 0, lockUntil = 0, rounds = q.mag, readyAt = 0, nextAt = 0, load = 1, left = l }
			end
			st.w = st.ws[1]
			list[cfg.Name] = st
			m:SetAttribute("Aim_" .. cfg.Name, Vector2.new(0, 0))
			publish(st)
			local crew_ = st.crew
			local function crew()
				local p, hum = holder(st)
				if p == st.gunner and (hum and hum.Parent or nil) == st.body then return end
				stopMount(st)
				st.gunner, st.body = p, hum and hum.Parent or nil
				st.since = now()
				st.npc = (hum and not p) and hum.Parent or nil
				if not hum and not st.alt then -- a gun nobody holds swings back; a turret stays where it looks
					st.yaw, st.pitch = 0, 0
					m:SetAttribute("Aim_" .. st.name, Vector2.new(0, 0))
				end
			end
			seat:GetPropertyChangedSignal("Occupant"):Connect(crew)
			for _, o in ipairs(crew_) do if o ~= seat then o:GetPropertyChangedSignal("Occupant"):Connect(crew) end end
			if st.alt and not table.find(crew_, st.alt) then st.alt:GetPropertyChangedSignal("Occupant"):Connect(crew) end
			crew()
		end
	end
	for _, st in pairs(list) do
		if st.geo.on then for _, o in pairs(list) do if o.cfg:GetAttribute("Yaw") == st.geo.on then st.parent = o end end end
	end
	if next(list) then
		states[m] = list
	elseif (tries or 0) < 20 then
		task.delay(0.5, setup, m, (tries or 0) + 1)
	end
end

for _, m in ipairs(vehicles:GetChildren()) do task.defer(setup, m) end
vehicles.ChildAdded:Connect(function(m) task.delay(0.5, setup, m) end)
vehicles.ChildRemoved:Connect(function(m) states[m] = nil end)

local function stateFor(p, model, mountName)
	if typeof(model) ~= "Instance" or model.Parent ~= vehicles or type(mountName) ~= "string" then return nil end
	local list = states[model]
	local st = list and list[mountName]
	if not st or model:GetAttribute("Wreck") then return nil end
	if holder(st) ~= p then return nil end
	return st
end

remote.OnServerEvent:Connect(function(p, model, mountName, kind, x, y)
	local st = stateFor(p, model, mountName)
	if not st then return end
	if kind == "aim" then
		if type(x) ~= "number" or type(y) ~= "number" or x ~= x or y ~= y or st.data.kind == "lob" then return end
		st.yaw, st.pitch = clampAim(st, x, y)
		local t = os.clock()
		if t - st.lastAimRep > 0.08 then
			st.lastAimRep = t
			model:SetAttribute("Aim_" .. st.name, Vector2.new(st.yaw, st.pitch))
		end
	elseif kind == "fire" then
		local on = x == true
		if on and (now() < st.w.lockUntil or left(st) == 0 or now() - (st.since or 0) < 0.7) then on = false end
		st.firing = on
		model:SetAttribute("Firing_" .. st.name, on or nil)
		if not on then st.spin = 0 end
	elseif kind == "pick" then
		if type(x) == "number" then pick(st, x) end
	elseif kind == "load" then
		if type(x) == "number" then load(st, x) end
	elseif kind == "lob" then -- a place on the ground, or nothing: the tubes go back to rest
		if st.data.kind ~= "lob" then return end
		st.lob = typeof(x) == "Vector3" and x == x and x.Magnitude < 5000 and x or nil
	end
end)

-- more rounds: the part of a full load that comes aboard (VehicleService: where it was parked, next to an ammo box)
_G.TLN_VehicleRearm = function(model, part)
	local took = false
	for _, st in pairs(states[model] or {}) do
		for i, w in ipairs(st.ws) do
			local q = Data[st.guns[i]]
			for k, n in ipairs(w.left or {}) do
				local full = q.ammo and q.ammo[k].n or q.total
				if n < full then w.left[k] = math.min(full, n + math.max(1, math.ceil(full * part))) took = true end
			end
		end
		publish(st)
	end
	if _G.TLN_VehicleRefit and _G.TLN_VehicleRefit(model) then took = true end -- tiles and APS charges too (ArmourService)
	return took
end

-- server API for NPC gunners (AllyService, crews) and QA
local function npcState(model, mountName)
	local list = states[model]
	local st = list and list[mountName]
	if not st or not st.npc then return nil end
	local _, hum = holder(st)
	if not hum or hum.Parent ~= st.npc then return nil end
	return st
end
_G.TLN_MountedGun = {
	mounts = function(model)
		local out = {}
		for name, st in pairs(states[model] or {}) do
			out[name] = { seat = st.seat, alt = st.alt, gun = st.gun, guns = st.guns, data = st.data, manned = st.seat.Occupant ~= nil }
		end
		return out
	end,
	aim = function(model, mountName, yawDeg, pitchDeg)
		local st = npcState(model, mountName)
		if not st or type(yawDeg) ~= "number" or type(pitchDeg) ~= "number" then return false end
		st.yaw, st.pitch = clampAim(st, yawDeg, pitchDeg)
		local t = os.clock()
		if t - st.lastAimRep > 0.08 then
			st.lastAimRep = t
			model:SetAttribute("Aim_" .. st.name, Vector2.new(st.yaw, st.pitch))
		end
		return true
	end,
	fire = function(model, mountName, on)
		local st = npcState(model, mountName)
		if not st then return false end
		on = on == true and now() >= st.w.lockUntil
		st.firing = on
		model:SetAttribute("Firing_" .. st.name, on or nil)
		return on
	end,
	pick = function(model, mountName, n) local st = npcState(model, mountName) if st then pick(st, n) return true end return false end,
	load = function(model, mountName, n) local st = npcState(model, mountName) if st then load(st, n) return true end return false end,
	lob = function(model, mountName, pos) local st = npcState(model, mountName) if st and st.data.kind == "lob" then st.lob = pos return true end return false end,
	ready = function(model, mountName) local st = states[model] and states[model][mountName] return st ~= nil and now() >= math.max(st.w.readyAt, st.w.lockUntil) end,
	-- where it points now
	now = function(model, mountName) local st = states[model] and states[model][mountName] if st then return st.yaw, st.pitch end end,
	-- the yaw / pitch (deg, the space the mount turns in) that puts the bore on a world point
	aimAt = function(model, mountName, worldPos)
		local st = states[model] and states[model][mountName]
		if not st then return nil end
		local frame = baseFrame(st)
		local origin = frame * (st.geo.yawPivot + CFrame.Angles(0, R(st.yaw + st.centre), 0):VectorToWorldSpace(st.geo.pitchOff))
		local v = frame:VectorToObjectSpace(worldPos - origin)
		local yaw = math.deg(math.atan2(-v.X, -v.Z)) - st.centre
		local pitch = math.deg(math.atan2(v.Y, math.sqrt(v.X * v.X + v.Z * v.Z)))
		return clampAim(st, (yaw + 180) % 360 - 180, pitch)
	end,
}

-- Studio QA: the command bar has its own _G, so the API is also reachable through a BindableFunction
if RunService:IsStudio() then
	local qa = SS:FindFirstChild("QA_MountedGun") or Instance.new("BindableFunction")
	qa.Name = "QA_MountedGun"
	qa.OnInvoke = function(fn, ...)
		local f = _G.TLN_MountedGun[fn]
		if f then return f(...) end -- (not `f and f(...)`: that keeps only the first result)
	end
	qa.Parent = SS
end

-- the gun loop: rounds, heat, loading, replication
local flushAcc = 0
RunService.Heartbeat:Connect(function(dt)
	flushAcc += dt
	local flush = flushAcc >= 1 / 12
	if flush then flushAcc = 0 end
	local t = now()
	for m, list in pairs(states) do
		if not m.Parent then
			states[m] = nil
		else
			for _, st in pairs(list) do
				local d, w = st.data, st.w
				local p, occ = holder(st)
				local ok = occ ~= nil and not m:GetAttribute("Wreck") and ((p ~= nil and st.gunner == p) or (p == nil and st.npc ~= nil and occ.Parent == st.npc))
				if st.firing and w.left and st.gunner and left(st) <= 0 then stopMount(st) end
				if p == nil and st.npc and ok and st.firing then p = require(SS:WaitForChild("VehicleBot")).who(st.npc) end
				if d.kind == "lob" then if not ok then st.lob = nil end lay(st, dt) end
				if st.firing and ok and t >= w.lockUntil then
					if d.mag then -- it has to be loaded
						if t >= w.readyAt and t >= w.nextAt and (d.kind ~= "lob" or st.laid) then
							w.rounds -= 1
							w.nextAt = t + (d.gap or 1)
							if w.rounds <= 0 then w.readyAt, w.rounds = t + d.reload * (m:GetAttribute("Mod_Gun") == 0 and 1.8 or 1), d.mag end
							if d.kind == "missile" then missile(st, p) elseif d.kind == "lob" then lob(st, p) else shell(st, p) end
							publish(st)
							if _G.ReportEnemyNoise then pcall(_G.ReportEnemyNoise, vehFrame(m).Position, d.noise) end
						end
					else
						st.spin += dt
						if st.spin >= (d.spinUp or 0) then
							st.acc += dt * d.rate
							local n = 0
							while st.acc >= 1 and n < 6 and st.firing do
								st.acc -= 1
								n += 1
								if d.kind == "cannon" then shell(st, p) heatUp(st, d) if not st.firing then break end else shoot(st, p) end
								if w.left and st.gunner and left(st) <= 0 then st.firing = false end
							end
							if not st.firing then m:SetAttribute("Firing_" .. st.name, nil) end
						end
						if t - st.lastNoise > 0.6 and _G.ReportEnemyNoise then
							st.lastNoise = t
							pcall(_G.ReportEnemyNoise, vehFrame(m).Position, d.noise)
						end
					end
				else
					if st.firing and not ok then stopMount(st) end
					st.acc = d.rate and math.min(st.acc + dt * d.rate, 0.999) or 0 -- a slow gun is ready again after its own pause
					if not st.firing then st.spin = math.max(0, st.spin - dt * 2) end
				end
				for i, x in ipairs(st.ws) do
					local q = Data[st.guns[i]]
					if q.cool and not (st.firing and x == w and ok and t >= w.lockUntil) then x.heat = math.max(0, x.heat - q.cool * dt) end
				end
				if t - st.lastHeatRep > 0.15 then
					st.lastHeatRep = t
					publish(st)
				end
				if flush and #st.hits > 0 then
					fx:FireAllClients({ v = m, m = st.name, g = st.gun, h = st.hits, k = st.kinds, t = t })
					st.hits, st.kinds = {}, {}
				end
			end
		end
	end
end)

print("[MountedGunService] Active")
