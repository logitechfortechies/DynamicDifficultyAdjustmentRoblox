--!nocheck
-- WeaponJuice (LocalScript, StarterPlayerScripts, all places: keep identical) - Nov 16 2026, rebuilt Dec 23 2026
-- The weight of the gun in your hands, on top of WeaponController (which fires, reloads and keeps the ammo):
--   * recoil goes through the body: the gun jumps in the grip, the arms ride up, the shoulders rock back
--   * the gun has weight: it lags behind a turn, moves with your steps and your breath, comes up against a wall
--   * aiming is alive: the sights drift with your breathing (_G.AIM_SWAY, read by RECameraController), less when you
--     crouch or stand still, more when you are out of breath. Hold the Sprint key while aiming to hold your breath.
--   * working parts: slide / bolt cycle and LOCK OPEN on an empty gun, hammer, turning cylinder that swings out,
--     pump and bolt handle that really move, the charging handle on a dry reload
--   * the magazine leaves the gun and falls, the next one comes up in your left hand and goes in (timed to the clips)
--   * real brass (GunFx), a soft streak, barrel smoke
-- Hooks called by WeaponController: OnWeaponShot, OnGunAction, OnReloadBegin, OnReloadFinish, OnReloadStop, OnRoundLoad.
-- Output for BodyMotion: _G.GUN_POSE = { arms, yaw, torso } (radians).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local HG = ReplicatedStorage:WaitForChild("HorrorGame")
local Modules = HG:WaitForChild("Modules")
local GunFx = require(Modules:WaitForChild("GunFx"))
local AimLine = require(Modules:WaitForChild("AimLine"))
local Keybinds = require(Modules:WaitForChild("Keybinds"))
local okCos, CosmeticCatalog = pcall(require, Modules:WaitForChild("CosmeticCatalog", 5))

local rad, sin, cos, exp, clamp, noise = math.rad, math.sin, math.cos, math.exp, math.clamp, math.noise
local rnd = Random.new()

-- back = studs the gun slides in the grip, up / roll = degrees it turns there; arms / torso = degrees the body gives;
-- weight = how far it lags and sways; sway = degrees the sights drift when aiming; reach = extra length for walls
local CLASS = {
	pistol   = { back = 0.10, up = 8.0, roll = 2.2, arms = 4.0, torso = 1.2, weight = 0.6, sway = 0.17, travel = 0.27, cycle = 0.075, shell = "Casing_Pistol" },
	revolver = { back = 0.15, up = 14,  roll = 3.2, arms = 8.5, torso = 2.8, weight = 0.8, sway = 0.20 },
	breakopen = { back = 0.19, up = 9, roll = 2.8, arms = 9.0, torso = 4.6, weight = 0.95, sway = 0.19, manual = true },
	launcher = { back = 0.12, up = 2.2, roll = 1.0, arms = 5.0, torso = 5.5, weight = 1.7, sway = 0.26, manual = true },
	smg      = { back = 0.06, up = 2.2, roll = 0.9, arms = 1.5, torso = 0.6, weight = 0.8, sway = 0.16, travel = 0.34, cycle = 0.06, shell = "Casing_Pistol" },
	rifle    = { back = 0.07, up = 1.6, roll = 0.7, arms = 1.8, torso = 0.9, weight = 1.0, sway = 0.14, travel = 0.42, cycle = 0.07, shell = "Casing_Rifle" },
	shotgun  = { back = 0.16, up = 3.4, roll = 1.8, arms = 8.0, torso = 4.4, weight = 1.15, sway = 0.19, shell = "Casing_12ga", manual = true },
	bolt     = { back = 0.18, up = 3.0, roll = 1.5, arms = 7.0, torso = 4.0, weight = 1.25, sway = 0.21, shell = "Casing_Rifle", manual = true },
	silenced = { back = 0.055, up = 1.3, roll = 0.6, arms = 1.5, torso = 0.7, weight = 0.95, sway = 0.12, travel = 0.42, cycle = 0.065, shell = "Casing_Rifle" },
	minigun  = { back = 0.035, up = 0.5, roll = 0.5, arms = 0.7, torso = 0.8, weight = 1.7, sway = 0.30, shell = "Casing_Rifle", every = 3 },
}
-- where in the reload clip the hand does what (measured on the clips, fraction of the clip)
local RELOAD = {
	pistol = { out = 0.17, pick = 0.36, seat = 0.535, rack = 0.72 },
	smg    = { out = 0.23, pick = 0.41, seat = 0.585, rack = 0.79 },
	rifle  = { out = 0.23, pick = 0.41, seat = 0.585, rack = 0.79 },
	bolt   = { out = 0.10, pick = 0.41, seat = 0.60, rack = 0.79, loose = "Round_Rifle" },
}
RELOAD.silenced, RELOAD.minigun = RELOAD.rifle, RELOAD.rifle -- (arms patch)
_G.GUN_RELOAD_MARKS = RELOAD -- WeaponController: a reload with a round still chambered ends just after "seat"

local function skinFx(model)
	if not (okCos and CosmeticCatalog and CosmeticCatalog.getWeaponFx) then return nil end
	local sid = model and model:GetAttribute("WeaponSkinId")
	if not sid or sid == "" then
		local item = _G.EQUIPPED_WEAPON_SLOT and _G.INVENTORY and _G.INVENTORY[_G.EQUIPPED_WEAPON_SLOT]
		local wid = item and (item.weaponId or item.id)
		if wid then sid = player:GetAttribute("WeaponSkin_" .. wid) end
	end
	return CosmeticCatalog.getWeaponFx(sid)
end

-- the gun in the hand --------------------------------------------------------------
local function gripMotor()
	local char = player.Character
	if not char then return nil end
	local hand = char:FindFirstChild("Right Arm") or char:FindFirstChild("RightHand")
	local d = hand and hand:FindFirstChild("WeaponGrip")
	if d and d:IsA("Motor6D") and d.Part1 then return d end
	return nil
end
local function equippedItem()
	local slot, inv = _G.EQUIPPED_WEAPON_SLOT, _G.INVENTORY
	return slot and inv and inv[slot] or nil
end

-- moving parts: replace WeldConstraints with Welds we can drive (local copy only). A plain table, pruned below (a
-- weak one forgot live guns whenever Luau collected the model's wrapper, and a second set of welds fought the first)
local prepared = {}
local function prepare(model, handle)
	if prepared[model] then return prepared[model] end
	for m in pairs(prepared) do
		if not m.Parent then prepared[m] = nil end
	end
	local info = { welds = {} }
	for _, name in ipairs({ "Slide", "Bolt", "Charge", "Cylinder", "Hammer", "Pump", "Barrels", "Break" }) do
		local p = model:FindFirstChild(name)
		if p and p:IsA("BasePart") and p ~= handle then
			for _, holder in ipairs({ handle, p }) do
				for _, wc in ipairs(holder:GetChildren()) do
					if wc:IsA("WeldConstraint") and (wc.Part1 == p or wc.Part0 == p) then wc:Destroy() end
				end
			end
			local old = handle:FindFirstChild("Juice_" .. name)
			local w = old or Instance.new("Weld")
			w.Name = "Juice_" .. name
			w.Part0, w.Part1 = handle, p
			if not old then w.C0 = handle.CFrame:ToObjectSpace(p.CFrame) end
			w.C1 = CFrame.identity
			w.Parent = handle
			info.welds[name] = { weld = w, rest = w.C0, size = p.Size, part = p }
		end
	end
	-- (real weapons) a double barrel: the shells sit in the barrels and swing with them
	local brk, shl = info.welds.Break, model:FindFirstChild("Shell")
	if brk and shl and not brk.shell then
		for _, holder in ipairs({ handle, shl }) do
			for _, wc in ipairs(holder:GetChildren()) do
				if wc:IsA("WeldConstraint") and (wc.Part1 == shl or wc.Part0 == shl) then wc:Destroy() end
			end
		end
		local w = Instance.new("Weld")
		w.Name, w.Part0, w.Part1, w.C0, w.Parent = "Juice_Shell", brk.part, shl, brk.part.CFrame:ToObjectSpace(shl.CFrame), brk.part
		brk.shell = shl
		local hinge = model:FindFirstChild("AtHinge")
		brk.pivot = hinge and handle.CFrame:ToObjectSpace(hinge.CFrame).Position or Vector3.new(0, 0.1, -0.7)
	end
	local port = model:FindFirstChild("Port") or model:FindFirstChild("Slide") or model:FindFirstChild("Bolt") or model:FindFirstChild("Receiver")
	info.port = port and handle.CFrame:PointToObjectSpace(port.Position) or Vector3.new(0, 0.35, -0.2)
	if port then info.port = Vector3.new(0.08, info.port.Y + port.Size.Y * 0.2, info.port.Z) end
	local endPart = model:FindFirstChild("End")
	info.muzzle = endPart and handle.CFrame:PointToObjectSpace(endPart.Position) or Vector3.new(0, 0.4, -1)
	info.mag = model:FindFirstChild("Mag")
	prepared[model] = info
	return info
end

-- state -----------------------------------------------------------------------------
local function spr() return { x = 0, v = 0 } end
local gBack, gUp, gRoll, bArms, bTorso, bYaw = spr(), spr(), spr(), spr(), spr(), spr()
local function step(s, k, c, dt)
	s.v += (-k * s.x - c * s.v) * dt
	s.x += s.v * dt
	return s.x
end
-- the push that makes a spring peak at about `peak`
local function hit(s, k, peak) s.v += peak * math.sqrt(k) / 0.56 end

local activeMotor, info, classId, cls, model, handle
local slideS, slideT, locked = 0, nil, false      -- 0 home .. 1 fully back
local cylAngle, cylTarget, cylOut, cylOutWant = 0, 0, 0, 0
local hammerT = 0
local barrelAngle = 0
local action = nil                                 -- pump / bolt stroke { t, len, ejected }
local reload = nil                                 -- { track, marks, empty, did = {} , carried, weld }
local lagYaw, lagPitch, lastYaw, lastPitch = 0, 0, nil, nil
local wall, wallWant, wallAt = 0, 0, 0
local lastShot = 0
local breathT, holdLeft, winded, steady = 0, 4, 0, 1
local pose = { arms = 0, yaw = 0, torso = 0 }
_G.GUN_POSE = pose
_G.AIM_SWAY = Vector2.zero

local function setMagShown(on)
	if info and info.mag and info.mag.Parent then info.mag.LocalTransparencyModifier = on and 0 or 1 end
end
local function dropCarried()
	if reload and reload.carried then reload.carried:Destroy() reload.carried, reload.weld = nil, nil end
end
local function endReload()
	if not reload then return end
	dropCarried()
	setMagShown(true)
	reload = nil
	cylOutWant = 0
end

local function leftHand()
	local c = player.Character
	return c and (c:FindFirstChild("LeftHand") or c:FindFirstChild("Left Arm"))
end
local function palm(hand)
	return hand.CFrame * (hand.Name == "LeftHand" and CFrame.new(0, -0.16, -0.05) or CFrame.new(0, -0.98, -0.05))
end
-- something in the left hand, lined up with the gun
local function carry(part)
	local hand = leftHand()
	if not hand or not reload or not part then return end
	dropCarried()
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, false, true
	part.LocalTransparencyModifier = 0
	local w = Instance.new("Weld")
	w.Part0, w.Part1 = hand, part
	w.Parent = part
	part.Parent = player.Character
	reload.carried, reload.weld, reload.hand = part, w, hand
end

local function eject()
	if not (cls and cls.shell and handle and handle.Parent) then return end
	local cf = handle.CFrame
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local base = root and root.AssemblyLinearVelocity or Vector3.zero
	local v = base + cf.RightVector * rnd:NextNumber(6, 10) + cf.UpVector * rnd:NextNumber(5, 8.5) - cf.LookVector * rnd:NextNumber(0.5, 3)
	GunFx.casing(cls.shell, cf.Rotation + cf:PointToWorldSpace(info.port), v)
end

-- every frame ------------------------------------------------------------------------
local function moveParts(dt)
	-- slide / bolt: back in a blink, forward a little slower; held back when the gun is dry
	local w = info.welds.Slide or info.welds.Bolt
	if slideT then
		slideT += dt
		local cyc = cls.cycle or 0.07
		if slideT < cyc * 0.35 then slideS = slideT / (cyc * 0.35)
		elseif locked then slideS = 0.92 slideT = nil
		elseif slideT < cyc then slideS = 1 - (slideT - cyc * 0.35) / (cyc * 0.65)
		else slideS = 0 slideT = nil end
	end
	if w and cls.travel then
		local len = info.welds.Slide and w.size.Z * cls.travel or math.max(0.16, w.size.Z * cls.travel)
		w.weld.C0 = w.rest * CFrame.new(0, 0, len * slideS)
	end
	if hammerT > 0 then
		hammerT = math.max(0, hammerT - dt / 0.09)
		local h = info.welds.Hammer
		if h then h.weld.C0 = h.rest * CFrame.Angles(rad(-30 * sin(hammerT * math.pi)), 0, 0) end
	end
	local bw = info.welds.Barrels
	if bw then -- turned by the motor (WeaponController: _G.GUN_SPIN 0..1)
		barrelAngle = (barrelAngle + (tonumber(_G.GUN_SPIN) or 0) * 26 * dt) % (2 * math.pi)
		bw.weld.C0 = bw.rest * CFrame.Angles(0, 0, barrelAngle)
	end
	local bk = info.welds.Break
	if bk then -- the barrels drop on the hinge pin, quick to fall, snapped shut
		cylOut += (cylOutWant - cylOut) * (1 - exp(-dt * (cylOutWant > cylOut and 11 or 20)))
		local piv = CFrame.new(bk.pivot or Vector3.new(0, 0.1, -0.7))
		bk.weld.C0 = piv * (classId == "launcher" and CFrame.Angles(0, rad(-104) * cylOut, 0) or CFrame.Angles(rad(-42) * cylOut, 0, 0)) * piv:Inverse() * bk.rest -- the venturi swings to the left
	end
	local cw = info.welds.Cylinder
	if cw then
		cylAngle += (cylTarget - cylAngle) * (1 - exp(-dt * 24))
		cylOut += (cylOutWant - cylOut) * (1 - exp(-dt * 13))
		local pivot = CFrame.new(-0.03, -cw.size.Y * 0.62, 0)
		cw.weld.C0 = cw.rest * pivot * CFrame.Angles(0, 0, rad(88) * cylOut) * pivot:Inverse() * CFrame.Angles(0, 0, rad(cylAngle))
	end
	if action then
		action.t += dt / action.len
		local t = action.t
		local function ramp(a, b) return clamp((t - a) / (b - a), 0, 1) end
		if classId == "bolt" then
			local b = info.welds.Bolt
			local lift = ramp(0.26, 0.38) - ramp(0.72, 0.82)
			local back = ramp(0.38, 0.50) - ramp(0.58, 0.72)
			if b then
				local axis = CFrame.new(-b.rest.X, 0, 0) -- the bolt body lies on the gun's centre line, its handle out to the right
				b.weld.C0 = b.rest * CFrame.new(0, 0, 0.42 * back) * axis * CFrame.Angles(0, 0, rad(52) * lift) * axis:Inverse()
			end
			if t > 0.49 and not action.ejected then action.ejected = true eject() end
		else
			local p = info.welds.Pump
			local back = ramp(0.08, 0.42) - ramp(0.5, 0.86)
			if p then p.weld.C0 = p.rest * CFrame.new(0, 0, 0.42 * back) end
			local b = info.welds.Bolt
			if b then b.weld.C0 = b.rest * CFrame.new(0, 0, 0.3 * back) end
			if t > 0.36 and not action.ejected then action.ejected = true eject() end
		end
		if t >= 1 then action = nil end
	end
end

local function runReload()
	local r = reload
	local track = r.track
	local f = (track and track.Length > 0) and track.TimePosition / track.Length or (os.clock() - r.at) / r.dur
	if track and not track.IsPlaying and os.clock() - r.at > 0.3 then f = 1 end
	local m, did = r.marks, r.did
	if not m then return end
	if m.out and not did.out and f >= m.out then
		did.out = true
		if info.mag and not m.loose then
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			GunFx.drop(info.mag, (root and root.AssemblyLinearVelocity or Vector3.zero) * 0.8 - handle.CFrame.UpVector * 5 - handle.CFrame.RightVector * 1.5)
			setMagShown(false)
			hit(bArms, 200, rad(1.6))
		end
		if m.loose then slideS = 0 local b = info.welds.Bolt if b then b.weld.C0 = b.rest * CFrame.new(0, 0, 0.42) end end
	end
	if m.pick and not did.pick and f >= m.pick and f < m.seat then
		did.pick = true
		if m.loose then carry(GunFx.propFor(m.loose))
		elseif info.mag then
			local c = info.mag:Clone()
			for _, d in ipairs(c:GetChildren()) do if d:IsA("JointInstance") or d:IsA("WeldConstraint") then d:Destroy() end end
			carry(c)
		end
	end
	if r.carried and r.weld and r.hand and r.hand.Parent then
		local seatCf
		if m.loose then seatCf = handle.CFrame * CFrame.new(info.port)
		else seatCf = info.mag.CFrame end
		local inHand = seatCf.Rotation + palm(r.hand).Position
		local a = clamp((f - (m.seat - 0.075)) / 0.075, 0, 1)
		a = a * a * (3 - 2 * a)
		r.weld.C0 = r.hand.CFrame:ToObjectSpace(inHand:Lerp(seatCf, a))
	end
	if m.seat and not did.seat and f >= m.seat then
		did.seat = true
		dropCarried()
		setMagShown(true)
		hit(bArms, 200, rad(2.4)) -- the slap of the magazine going home
		if m.loose then local b = info.welds.Bolt if b then b.weld.C0 = b.rest end end
	end
	if m.rack and r.empty and not did.rack and f >= m.rack then
		did.rack = true
		locked = false
		slideT = 0
		local ch = info.welds.Charge
		if ch then
			task.spawn(function()
				for i = 1, 14 do
					ch.weld.C0 = ch.rest * CFrame.new(0, 0, 0.26 * sin(i / 14 * math.pi))
					task.wait()
				end
				ch.weld.C0 = ch.rest
			end)
		end
		hit(bArms, 200, rad(-1.8))
	end
end

RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 1 / 30)
	local now = os.clock()
	local motor = gripMotor()
	local cam = workspace.CurrentCamera
	if not motor or not cam then
		if activeMotor then endReload() end
		activeMotor, info = nil, nil
		pose.arms, pose.yaw, pose.torso = 0, 0, 0
		_G.AIM_SWAY = Vector2.zero
		return
	end
	if motor ~= activeMotor then
		-- the server's copy of the gun replaces ours in mid-draw: carry the state over when it is the same gun
		local item = equippedItem()
		local id = item and (item.weaponId or item.id)
		local same = model and handle and info and classId and activeMotor and cls and model.Name == motor.Part1.Parent.Name
		activeMotor, handle = motor, motor.Part1
		model = handle.Parent
		info = prepare(model, handle)
		classId = GunFx.classOf(id, model, item)
		cls = CLASS[classId] or CLASS.pistol
		if not same then
			reload = nil
			for _, s in ipairs({ gBack, gUp, gRoll, bArms, bTorso, bYaw }) do s.x, s.v = 0, 0 end
			slideS, slideT, hammerT, action, cylOut, cylOutWant = 0, nil, 0, nil, 0, 0
			hit(bArms, 200, rad(-3)) -- the weight arriving in the hands
		end
		locked = item ~= nil and (tonumber(item.currentAmmo) or 1) <= 0 and cls.travel ~= nil
		if locked then slideS = 0.92 end
	end

	-- recoil
	local back, up, roll = step(gBack, 520, 26, dt), step(gUp, 480, 25, dt), step(gRoll, 420, 24, dt)
	local arms, torso, yawK = step(bArms, 200, 17, dt), step(bTorso, 150, 15, dt), step(bYaw, 200, 18, dt)

	-- weight: the gun arrives a moment after the view does
	local look = cam.CFrame.LookVector
	local yaw, pitch = math.atan2(-look.X, -look.Z), math.asin(clamp(look.Y, -1, 1))
	local dy = lastYaw and ((yaw - lastYaw + math.pi) % (2 * math.pi) - math.pi) / dt or 0
	local dp = lastPitch and (pitch - lastPitch) / dt or 0
	lastYaw, lastPitch = yaw, pitch
	local ads = _G.ADS_ALPHA or 0
	local lagK = cls.weight * (1 - ads * 0.55)
	lagYaw += (clamp(-dy * 0.020 * lagK, -rad(6), rad(6)) - lagYaw) * (1 - exp(-dt * 12))
	lagPitch += (clamp(-dp * 0.018 * lagK, -rad(5), rad(5)) - lagPitch) * (1 - exp(-dt * 12))

	-- breath and steps
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local vel = root and root.AssemblyLinearVelocity or Vector3.zero
	local speed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	local breath = clamp(_G.BREATH or 0, 0, 1)
	breathT += dt * (1.5 + 3.2 * breath)
	local calm = (_G.IS_CROUCHING == true and 0.6 or 1)
	local moveK = clamp(speed / 13, 0, 1.5)
	local phase = _G.STRIDE_PHASE
	local bobP, bobY = 0, 0
	if phase and moveK > 0.05 then
		bobP = sin(phase * math.pi * 4) * rad(0.75) * moveK * cls.weight
		bobY = sin(phase * math.pi * 2) * rad(1.0) * moveK * cls.weight
	end
	local idleP = sin(breathT) * rad(0.30 + 1.1 * breath) * calm
	local idleY = noise(now * 0.45, 3.1) * rad(0.7) * calm

	-- up against a wall: the muzzle comes up instead of going through it
	if now > wallAt then
		wallAt = now + 0.05
		wallWant = 0
		local o = root and AimLine.origin(char)
		if o and _G.IS_SPRINTING ~= true and not reload then
			local flat = root.CFrame.LookVector
			local reach = 0.6 - info.muzzle.Z * 0.82
			local p = RaycastParams.new()
			p.FilterType = Enum.RaycastFilterType.Exclude
			p.FilterDescendantsInstances = { char, workspace:FindFirstChild("Enemies") or char, workspace:FindFirstChild("Allies") or char }
			p.RespectCanCollide = true
			local h = workspace:Raycast(o - flat * 0.9, flat * (reach + 0.9), p)
			if h then wallWant = clamp((reach + 0.9 - h.Distance) / reach * 1.5, 0, 1) end
		end
	end
	local wallMax = (_G.IS_AIMING == true or now - lastShot < 0.6) and 0.28 or 1
	wall += (wallWant * wallMax - wall) * (1 - exp(-dt * 9))

	pose.arms = arms + lagPitch * 0.7 + bobP + idleP + rad(50) * wall
	pose.yaw = yawK + lagYaw * 0.7 + bobY + idleY
	pose.torso = torso
	motor.C1 = (CFrame.new(0, 0, back) * CFrame.Angles(up + lagPitch * 0.5, lagYaw * 0.5, roll + lagYaw * 0.35)):Inverse()

	-- the sights never sit perfectly still; hold your breath (Sprint key) to steady them
	if ads > 0.05 then
		local held = false
		held = Keybinds.isDown("Sprint") == true
		if held and holdLeft > 0 and winded <= 0 then
			holdLeft -= dt
			if holdLeft <= 0 then winded = 2.2 end
		else
			holdLeft = math.min(4, holdLeft + dt * 0.9)
			held = false
		end
		winded = math.max(0, winded - dt)
		_G.HOLDING_BREATH = held
		local want = held and 0.12 or (winded > 0 and 2.0 or 1)
		steady += (want - steady) * (1 - exp(-dt * (held and 6 or 3)))
		local amp = cls.sway * ads * steady * (_G.IS_CROUCHING == true and 0.5 or 1) * (1 + 1.7 * breath) * (1 + 0.9 * moveK) * 2
		local t = now * (0.34 + 0.35 * breath)
		_G.AIM_SWAY = Vector2.new(rad(amp * (noise(t, 7.7) + 0.35 * sin(breathT * 0.9))), rad(amp * noise(t * 0.8, 21.3)))
	else
		_G.AIM_SWAY = Vector2.zero
		_G.HOLDING_BREATH = false
		steady = 1
		holdLeft = math.min(4, holdLeft + dt)
		winded = math.max(0, winded - dt)
	end

	moveParts(dt)
	if reload then runReload() end
end)

-- hooks ------------------------------------------------------------------------------
local shotN = 0
_G.OnGunShot = function(item)
	if not (activeMotor and info and handle.Parent) then return end
	local now = os.clock()
	lastShot = now
	shotN += 1
	local soft = (_G.IS_CROUCHING == true and 0.8 or 1) * ((_G.ADS_ALPHA or 0) > 0.5 and 0.85 or 1)
	hit(gBack, 520, cls.back)
	hit(gUp, 480, rad(cls.up) * rnd:NextNumber(0.88, 1.12) * soft)
	hit(gRoll, 420, rad(cls.roll) * rnd:NextNumber(-1, 1))
	hit(bArms, 200, rad(cls.arms) * rnd:NextNumber(0.9, 1.1) * soft)
	hit(bTorso, 150, rad(cls.torso) * soft)
	hit(bYaw, 200, rad(cls.arms * 0.22) * rnd:NextNumber(-1, 1))
	if _G.BodyDip and cls.torso > 2.5 then _G.BodyDip(1.1) end
	if cls.travel then
		locked = (tonumber(item and item.currentAmmo) or 1) <= 0
		slideT = 0
	end
	if info.welds.Hammer then hammerT = 1 end
	if info.welds.Cylinder then cylTarget += 360 / ((model.Name:lower():find("judge")) and 5 or 6) end
	if cls.shell and not cls.manual then eject() end
	local fx = skinFx(model)
	GunFx.muzzle(model, classId, true, fx)
	local from = handle.CFrame:PointToWorldSpace(info.muzzle)
	local to = _G.LAST_SHOT_END
	if typeof(to) == "Vector3" and classId ~= "silenced" and classId ~= "launcher" and (not cls.every or shotN % cls.every == 0) and (cls.cycle == nil or classId == "pistol" or shotN % 3 == 0 or fx) then
		GunFx.tracer(from, to, fx, classId == "pistol" or classId == "shotgun")
	end
	if fx and fx.shotSound then
		local snd = Instance.new("Sound")
		snd.SoundId, snd.Volume = fx.shotSound, (fx.shotVol or 0.30) * 0.8
		snd.PlaybackSpeed = (fx.shotPitch or 1.35) * rnd:NextNumber(0.95, 1.05)
		snd.RollOffMode, snd.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, 70
		snd.Parent = handle
		snd:Play()
		game:GetService("Debris"):AddItem(snd, 2.2)
	end
end
-- the pump or the bolt being worked (WeaponController.playPump)
_G.OnGunAction = function(_, len)
	if activeMotor and cls and cls.manual then action = { t = 0, len = math.max(0.25, len or 0.45), ejected = false } end
end
-- a magazine reload, or the opening of a revolver / start of shell loading
_G.OnReloadBegin = function(item, dur, empty, track)
	if not (activeMotor and info) then return end
	endReload()
	reload = { at = os.clock(), dur = math.max(0.2, dur or 1), empty = empty == true, track = track, did = {}, marks = (item and item.shellReload ~= true) and RELOAD[classId] or nil }
	if classId == "launcher" then
		cylOutWant = 0 -- (HandWork opens it)
	elseif classId == "breakopen" then
		cylOutWant = 1
		local bk = info.welds.Break
		local spent = clamp((tonumber(item.magazineSize) or 2) - (tonumber(item.currentAmmo) or 0), 0, 2)
		if bk and bk.shell then bk.shell.LocalTransparencyModifier = spent > 0 and 1 or 0 end
		task.delay(0.22, function()
			if not (bk and bk.part.Parent) then return end
			for i = 1, spent do -- the empties jump out over your shoulder
				local cf = bk.part.CFrame * CFrame.new((i == 1 and 1 or -1) * 0.07, bk.size.Y * 0.2, bk.size.Z * 0.5)
				GunFx.casing("Casing_12ga", cf, -handle.CFrame.LookVector * rnd:NextNumber(7, 10) + Vector3.new(rnd:NextNumber(-2, 2), rnd:NextNumber(6, 9), rnd:NextNumber(-1, 1)), 0.9)
			end
		end)
		task.delay(0.7, function() if bk and bk.shell and bk.shell.Parent then bk.shell.LocalTransparencyModifier = 0 end end)
	elseif classId == "revolver" then
		cylOutWant = 1
		local spent = clamp((tonumber(item.magazineSize) or 6) - (tonumber(item.currentAmmo) or 0), 0, 6)
		local judge = model.Name:lower():find("judge") ~= nil
		task.delay(0.28, function()
			local cw = info and info.welds.Cylinder
			if not cw or not cw.part.Parent then return end
			for i = 1, spent do
				local cf = cw.part.CFrame * CFrame.new(rnd:NextNumber(-0.1, 0.1), rnd:NextNumber(-0.1, 0.1), cw.size.Z * 0.6)
				GunFx.casing(judge and "Casing_12ga" or "Casing_Pistol", cf, cf.LookVector * -rnd:NextNumber(1.5, 3.5) - Vector3.new(0, 2, 0) + Vector3.new(rnd:NextNumber(-1, 1), 0, rnd:NextNumber(-1, 1)), judge and 0.8 or 1.2)
				task.wait(0.02)
			end
		end)
	end
end
-- one round or shell going in by hand
_G.OnRoundLoad = function(item, dur)
	if not (activeMotor and info) then return end
	if not reload then reload = { at = os.clock(), dur = dur, did = {}, empty = false } end
	local kind = classId == "revolver" and "Casing_Pistol" or "Casing_12ga"
	local judge = model.Name:lower():find("judge") ~= nil
	task.delay(dur * 0.34, function()
		if not reload or not info then return end
		local p = GunFx.propFor(judge and "Casing_12ga" or kind)
		if not p then return end
		if judge then p.Size *= 0.8 elseif classId == "revolver" then p.Size *= 1.2 end
		carry(p)
		local r = reload
		if r and r.weld then r.weld.C0 = r.hand.CFrame:ToObjectSpace(palm(r.hand) * CFrame.Angles(rad(35), 0, rad(20))) end
		task.delay(dur * 0.44, function()
			if reload == r and r.carried == p then dropCarried() hit(bArms, 200, rad(1.4)) end
		end)
	end)
end
_G.OnReloadFinish = function(item)
	if reload then
		if reload.empty and cls and cls.travel and locked then locked = false slideT = 0 end
		endReload()
	end
	if item and (tonumber(item.currentAmmo) or 0) > 0 and locked then locked = false slideT = 0 end
end
_G.OnReloadStop = function() endReload() end

player.CharacterAdded:Connect(function() activeMotor, info, reload = nil, nil, nil end)

if RunService:IsStudio() then
	_G.TLN_GunState = function()
		return { class = classId, slide = slideS, locked = locked, reload = reload ~= nil, wall = wall, sway = _G.AIM_SWAY, arms = pose.arms, torso = pose.torso, carried = reload and reload.carried and reload.carried.Name }
	end
end

-- (real weapons 5) Dec 24 2026

-- (shell 1) Jan 1 2027
