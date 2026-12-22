--!nocheck
-- MountedGunService (server, match place) - Dec 11 2026
-- Vehicle-mounted guns: the HMV roof turret (M2) now, the gunship door guns (M134) next.
-- Any model in workspace.Vehicles with a Mounts folder (VehicleKit.mountTurret) is served:
--   * The gunner's client sends where the gun points ("aim", yaw, pitch in degrees, vehicle space)
--     and the trigger ("fire", true / false) on remote MountedGun. Only the player sitting in the
--     mount's seat is listened to; angles are clamped to the gun's arc.
--   * The server fires: rate, spread, heat and overheat come from MountedGunData. Each round is a
--     server raycast from the muzzle, worked out from the vehicle frame and the mount's pivots (the
--     server never trusts a client position). Anomalies hit take damage credited to the gunner
--     (LastHitBy), buildings and barrels take GameHooks.WorldShot like bullets do.
--   * Clients draw it: model attributes Aim_<mount> (Vector2 yaw, pitch) and Heat_<mount>, plus
--     remote MountedGunFx batches of hit points for tracers, flashes and sound (MountedGunClient).
--   * NPC gunners (allies): _G.TLN_MountedGun.aim(model, mount, yaw, pitch) / .fire(model, mount, on)
--     / .mounts(model) - server callers only; works while an NPC (not a player) sits in the seat.
--   * The gunner's hands go to the grips on every client (MountedGunClient aims the R6 shoulders;
--     IKControl can't bend a one-joint R6 arm without pulling it off the shoulder).
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local SS = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")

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

local states = {} -- [model] = { [mountName] = state }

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
local function geometry(m, cfg)
	local ch = m:FindFirstChild("Chassis")
	local toVeh = ch and ch:GetAttribute("ChToVeh")
	if not ch or typeof(toVeh) ~= "CFrame" then return nil end
	local vehFromCh = toVeh:Inverse()
	local yawMotor = ch:FindFirstChild("Motor_" .. cfg:GetAttribute("Yaw"))
	if not yawMotor then return nil end
	local yawPivot = (vehFromCh * yawMotor.C0).Position
	local pitchName = cfg:GetAttribute("Pitch") or cfg:GetAttribute("Yaw")
	local pitchOff = Vector3.zero
	local gunPart = yawMotor.Part1
	if pitchName ~= cfg:GetAttribute("Yaw") then
		local pm = ch:FindFirstChild("Motor_" .. pitchName)
		if not pm then return nil end
		pitchOff = pm.C0.Position
		gunPart = pm.Part1
	end
	local muzzle = gunPart and gunPart:FindFirstChild("Muzzle")
	if not muzzle then return nil end
	return { yawPivot = yawPivot, pitchOff = pitchOff, muzzle = muzzle.CFrame, split = pitchName ~= cfg:GetAttribute("Yaw") }
end

-- muzzle CFrame in the world for a yaw / pitch (radians, yaw already includes the arc centre)
local function muzzleCFrame(st, yaw, pitch)
	local g = st.geo
	local cf = vehFrame(st.model) * CFrame.new(g.yawPivot) * CFrame.Angles(0, yaw, 0)
	if g.split then cf = cf * CFrame.new(g.pitchOff) end
	return cf * CFrame.Angles(pitch, 0, 0) * g.muzzle
end

local function clampAim(d, yawDeg, pitchDeg)
	pitchDeg = math.clamp(pitchDeg, d.pitchMin, d.pitchMax)
	if d.yawLimit then
		yawDeg = math.clamp(yawDeg, -d.yawLimit, d.yawLimit)
	else
		yawDeg = (yawDeg + 180) % 360 - 180
	end
	return yawDeg, pitchDeg
end

local function occupantPlayer(seat)
	local hum = seat and seat.Occupant
	return hum and Players:GetPlayerFromCharacter(hum.Parent), hum
end

-- (hands on the grips are drawn by MountedGunClient; this only clears IK left from older builds)
local function setIK(st, char)
	for _, k in ipairs(st.ik or {}) do k:Destroy() end
	st.ik = {}
	if true then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local gun = st.gunPart
	if not hum or not gun then return end
	for side, grip in pairs({ Right = "GripR", Left = "GripL" }) do
		local arm = char:FindFirstChild(side .. " Arm")
		local eff = arm and arm:FindFirstChild(side .. "GripAttachment")
		local target = gun:FindFirstChild(grip)
		if eff and target then
			local ik = Instance.new("IKControl")
			ik.Name = "MountGrip" .. side
			ik.Type = Enum.IKControlType.Position
			ik.ChainRoot = arm
			ik.EndEffector = eff
			ik.Target = target
			ik.SmoothTime = 0.04
			ik.Weight = 1
			ik.Priority = 10
			ik.Parent = hum
			table.insert(st.ik, ik)
		end
	end
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local function refreshFilter(model)
	local ex = { model }
	for _, n in ipairs({ "Allies", "GunshipFX", "DestructionFX", "Items", "DroppedBags" }) do
		local f = workspace:FindFirstChild(n)
		if f then table.insert(ex, f) end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(ex, p.Character) end
	end
	rayParams.FilterDescendantsInstances = ex
end

local function enemyOf(part)
	local f = workspace:FindFirstChild("Enemies")
	if not f or not part:IsDescendantOf(f) then return nil end
	local m = part
	while m.Parent ~= f do m = m.Parent end
	return m
end

local function shoot(st, player)
	local d = st.data
	local cf = muzzleCFrame(st, R(st.yaw + st.centre), R(st.pitch))
	-- spread: a random direction inside the cone
	local a = math.random() * math.pi * 2
	local s = R(d.spread) * math.sqrt(math.random())
	local dir = (cf * CFrame.Angles(math.sin(a) * s, math.cos(a) * s, 0)).LookVector
	refreshFilter(st.model)
	local hit = workspace:Raycast(cf.Position, dir * d.range, rayParams)
	local pos = hit and hit.Position or cf.Position + dir * d.range
	local kind = 0 -- 0 nothing, 1 world, 2 anomaly
	if hit then
		local em = enemyOf(hit.Instance)
		if em then
			local h = em:FindFirstChildOfClass("Humanoid")
			if h and h.Health > 0 then
				kind = 2
				local head = hit.Instance.Name == "Head"
				local dmg = d.damage * (head and d.headMult or 1)
				if player and _G.TLN_RoleMult then dmg *= _G.TLN_RoleMult(player, "gun") end
				if player then em:SetAttribute("LastHitBy", player.UserId) end
				em:SetAttribute("LastHitZone", head and "Head" or "Torso")
				em:SetAttribute("LastHitKind", "mounted")
				em:SetAttribute("LastHitDirX", dir.X)
				em:SetAttribute("LastHitDirY", math.max(dir.Y, 0.15))
				em:SetAttribute("LastHitDirZ", dir.Z)
				em:SetAttribute("LastShotRagdollForce", 70)
				h:TakeDamage(dmg)
			end
		else
			kind = 1
			local ws = worldShotHook()
			if ws then pcall(function() ws:Fire(player, hit.Instance, hit.Position, hit.Normal, d.damage * (d.building or 1)) end) end
		end
	end
	table.insert(st.hits, pos)
	table.insert(st.kinds, kind)
	st.heat = math.min(1, st.heat + d.heatPerShot)
	if st.heat >= 1 then
		st.lockUntil = now() + d.overheatLock
		st.firing = false
	end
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
		local d = Data[cfg:GetAttribute("Gun")]
		local seat = seats:FindFirstChild(cfg:GetAttribute("Seat") or "")
		local geo = d and seat and geometry(m, cfg)
		if geo then
			local ch = m.Chassis
			local pitchName = cfg:GetAttribute("Pitch") or cfg:GetAttribute("Yaw")
			local motor = ch:FindFirstChild("Motor_" .. pitchName)
			local st = { model = m, name = cfg.Name, cfg = cfg, data = d, seat = seat, geo = geo, gunPart = motor and motor.Part1,
				centre = cfg:GetAttribute("YawCentre") or d.yawCentre or 0, -- the arc's middle (door guns: +90 left, -90 right)
				yaw = 0, pitch = 0, firing = false, heat = 0, lockUntil = 0, acc = 0, spin = 0, hits = {}, kinds = {},
				lastAimRep = 0, lastHeatRep = 0, lastNoise = 0, ik = {} }
			list[cfg.Name] = st
			m:SetAttribute("Aim_" .. cfg.Name, Vector2.new(0, 0))
			m:SetAttribute("Heat_" .. cfg.Name, 0)
			seat:GetPropertyChangedSignal("Occupant"):Connect(function()
				local p, hum = occupantPlayer(seat)
				stopMount(st)
				st.gunner = p
				st.npc = (hum and not p) and hum.Parent or nil
				if hum then
					setIK(st, hum.Parent)
				else
					setIK(st, nil)
					st.yaw, st.pitch = 0, 0
					m:SetAttribute("Aim_" .. st.name, Vector2.new(0, 0))
				end
			end)
		end
	end
	if next(list) then
		states[m] = list
	elseif (tries or 0) < 20 then
		task.delay(0.5, setup, m, (tries or 0) + 1)
	end
end

for _, m in ipairs(vehicles:GetChildren()) do task.defer(setup, m) end
vehicles.ChildAdded:Connect(function(m) task.delay(0.5, setup, m) end)
vehicles.ChildRemoved:Connect(function(m)
	local list = states[m]
	if list then for _, st in pairs(list) do setIK(st, nil) end end
	states[m] = nil
end)

local function stateFor(p, model, mountName)
	if typeof(model) ~= "Instance" or model.Parent ~= vehicles or type(mountName) ~= "string" then return nil end
	local list = states[model]
	local st = list and list[mountName]
	if not st then return nil end
	local occ = occupantPlayer(st.seat)
	if occ ~= p then return nil end
	return st
end

remote.OnServerEvent:Connect(function(p, model, mountName, kind, x, y)
	local st = stateFor(p, model, mountName)
	if not st then return end
	if kind == "aim" then
		if type(x) ~= "number" or type(y) ~= "number" or x ~= x or y ~= y then return end
		st.yaw, st.pitch = clampAim(st.data, x, y)
		local t = os.clock()
		if t - st.lastAimRep > 0.08 then
			st.lastAimRep = t
			model:SetAttribute("Aim_" .. st.name, Vector2.new(st.yaw, st.pitch))
		end
	elseif kind == "fire" then
		local on = x == true
		if on and now() < st.lockUntil then on = false end
		st.firing = on
		model:SetAttribute("Firing_" .. st.name, on or nil)
		if not on then st.spin = 0 end
	end
end)

-- server API for NPC gunners (AllyService) and QA
local function npcState(model, mountName)
	local list = states[model]
	local st = list and list[mountName]
	if not st or not st.npc or not st.seat.Occupant or st.seat.Occupant.Parent ~= st.npc then return nil end
	return st
end
_G.TLN_MountedGun = {
	mounts = function(model)
		local out = {}
		for name, st in pairs(states[model] or {}) do
			out[name] = { seat = st.seat, gun = st.cfg:GetAttribute("Gun"), data = st.data, manned = st.seat.Occupant ~= nil }
		end
		return out
	end,
	aim = function(model, mountName, yawDeg, pitchDeg)
		local st = npcState(model, mountName)
		if not st or type(yawDeg) ~= "number" or type(pitchDeg) ~= "number" then return false end
		st.yaw, st.pitch = clampAim(st.data, yawDeg, pitchDeg)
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
		on = on == true and now() >= st.lockUntil
		st.firing = on
		model:SetAttribute("Firing_" .. st.name, on or nil)
		return on
	end,
	-- the yaw / pitch (deg, vehicle space) that puts the bore on a world point
	aimAt = function(model, mountName, worldPos)
		local st = states[model] and states[model][mountName]
		if not st then return nil end
		local frame = vehFrame(model)
		local origin = frame * (st.geo.yawPivot + CFrame.Angles(0, R(st.yaw + st.centre), 0):VectorToWorldSpace(st.geo.pitchOff))
		local v = frame:VectorToObjectSpace(worldPos - origin)
		local yaw = math.deg(math.atan2(-v.X, -v.Z)) - st.centre
		local pitch = math.deg(math.atan2(v.Y, math.sqrt(v.X * v.X + v.Z * v.Z)))
		return clampAim(st.data, (yaw + 180) % 360 - 180, pitch)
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

-- the gun loop: rounds, heat, replication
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
				local d = st.data
				local p = st.gunner
				local occ = st.seat.Occupant
				local ok = occ ~= nil and ((p ~= nil and occupantPlayer(st.seat) == p) or (p == nil and st.npc ~= nil and occ.Parent == st.npc))
				if st.firing and ok and t >= st.lockUntil then
					st.spin += dt
					if st.spin >= (d.spinUp or 0) then
						st.acc += dt * d.rate
						local n = 0
						while st.acc >= 1 and n < 6 and st.firing do
							st.acc -= 1
							n += 1
							shoot(st, p)
						end
						if not st.firing then m:SetAttribute("Firing_" .. st.name, nil) end
					end
					if t - st.lastNoise > 0.6 and _G.ReportEnemyNoise then
						st.lastNoise = t
						pcall(_G.ReportEnemyNoise, vehFrame(m).Position, d.noise)
					end
				else
					if st.firing and not ok then stopMount(st) end
					st.acc = 0
					if not st.firing then st.spin = math.max(0, st.spin - dt * 2) end
					st.heat = math.max(0, st.heat - d.cool * dt)
				end
				if t - st.lastHeatRep > 0.15 then
					st.lastHeatRep = t
					local locked = t < st.lockUntil
					m:SetAttribute("Heat_" .. st.name, math.floor(st.heat * 100 + 0.5) / 100)
					m:SetAttribute("Overheat_" .. st.name, locked or nil)
				end
				if flush and #st.hits > 0 then
					fx:FireAllClients({ v = m, m = st.name, h = st.hits, k = st.kinds, t = t })
					st.hits, st.kinds = {}, {}
				end
			end
		end
	end
end)

print("[MountedGunService] Active")
