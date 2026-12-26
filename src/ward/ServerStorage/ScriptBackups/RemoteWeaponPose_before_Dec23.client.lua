--!nocheck
-- RemoteWeaponPose (LocalScript, StarterPlayerScripts, Ward + Lobby: keep them in step) - Dec 11 2026
-- How OTHER players' guns look on your screen (your own is WeaponController / BodyIKController):
--   * aim pose: BodyIKController poses your character locally and sends its pitch (AimSync ->
--     character attributes AimPitch / AimArms, WeaponDisplayService). Here the same head / arm pose
--     is put on every other player in range, smoothed, so their gun points where they aim.
--   * shots (WeaponFx from WeaponServer): muzzle flash + light, a 3D gunshot, a tracer to where the
--     round stopped, and a kick on the gun that springs back.
--   * hidden guns (model attribute Hidden: spells / parry / grabs) are hidden here too.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local HG = ReplicatedStorage:WaitForChild("HorrorGame")
local remotes = HG:WaitForChild("Remotes")
local ItemRegistry = require(HG:WaitForChild("Modules"):WaitForChild("ItemRegistry"))
local okCos, CosmeticCatalog = pcall(require, HG:WaitForChild("Modules"):WaitForChild("CosmeticCatalog", 5))
local function gunFx(gun)
	if not (gun and okCos and CosmeticCatalog and CosmeticCatalog.getWeaponFx) then return nil end
	return CosmeticCatalog.getWeaponFx(gun:GetAttribute("WeaponSkinId"))
end

-- the same pose numbers as BodyIKController
local NECK_BASE = CFrame.new(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
local RS_BASE   = CFrame.new(1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0)
local LS_BASE   = CFrame.new(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0)
local NECK_UP, NECK_DOWN = math.rad(28), -math.rad(22)
local ARM_UP, ARM_DOWN = math.rad(70), -math.rad(8)
local POSE_RANGE = 220   -- studs from the camera; further away nobody can tell
local FX_RANGE = 380     -- flashes / tracers beyond this are skipped (the gunshot still plays)

-- NB no weak tables keyed by Instances here: Luau collects an Instance's wrapper object whenever no
-- script holds it, even while the Instance itself lives on, and the weak entry goes with it. So the
-- pose states are a plain table pruned every few seconds, the muzzle kit is found by name and the
-- Hidden listener is marked with a (local) attribute.
local rigs = {}      -- character -> pose state
local qaRigs = {}    -- Studio QA stand-ins for other players
local pruneAt = 0

local function applyHidden(gun)
	local h = gun:GetAttribute("Hidden") == true
	for _, d in ipairs(gun:GetDescendants()) do
		if d:IsA("BasePart") then d.LocalTransparencyModifier = h and 1 or 0 end
	end
end

local function readJointBase(j)
	if not j then return nil, nil end
	if j:IsA("Motor6D") then return j, j.C0 end
	if j:IsA("AnimationConstraint") and j.Attachment0 then return j, j.Attachment0.CFrame end
	return nil, nil
end

local function writeJointC0(j, cf)
	if not j then return end
	if j:IsA("Motor6D") then
		j.C0 = cf
	elseif j:IsA("AnimationConstraint") and j.Attachment0 then
		j.Attachment0.CFrame = cf
	end
end

local function rigOf(char)
	local st = rigs[char]
	if st then return st end
	local torso = char:FindFirstChild("Torso")
	if torso then
		local neck = torso:FindFirstChild("Neck")
		if not neck or not neck:IsA("Motor6D") then return nil end
		st = {
			isR15 = false,
			neck = neck, rs = torso:FindFirstChild("Right Shoulder"), ls = torso:FindFirstChild("Left Shoulder"),
			neckBase = NECK_BASE, rsBase = RS_BASE, lsBase = LS_BASE,
			pitch = 0, arms = 0, armsWritten = false, kick = 0, kickVel = 0, fxUntil = 0, gun = nil, scanAt = 0,
		}
		rigs[char] = st
		return st
	end
	local head = char:FindFirstChild("Head")
	local rUA = char:FindFirstChild("RightUpperArm")
	local lUA = char:FindFirstChild("LeftUpperArm")
	local neck, neckBase = readJointBase(head and head:FindFirstChild("Neck"))
	local rs, rsBase = readJointBase(rUA and rUA:FindFirstChild("RightShoulder"))
	local ls, lsBase = readJointBase(lUA and lUA:FindFirstChild("LeftShoulder"))
	if not neck and not rs then return nil end
	st = {
		isR15 = true,
		neck = neck, rs = rs, ls = ls,
		neckBase = neckBase, rsBase = rsBase, lsBase = lsBase,
		pitch = 0, arms = 0, armsWritten = false, kick = 0, kickVel = 0, fxUntil = 0, gun = nil, scanAt = 0,
	}
	rigs[char] = st
	return st
end

-- the server-built gun (WeaponDisplayService) in this character, cached
local function gunOf(char, st, force)
	local g = st.gun
	if g and g.Parent == char then return g end
	st.gun, st.motor = nil, nil
	local now = os.clock()
	if not force and now < st.scanAt then return nil end
	st.scanAt = now + 0.25
	for _, c in ipairs(char:GetChildren()) do
		if c:IsA("Model") and c:GetAttribute("_TLNServerWeapon") == true then
			st.gun = c
			local handle = c:FindFirstChild("Handle", true)
			local hand = char:FindFirstChild("Right Arm") or char:FindFirstChild("RightHand")
			if hand and handle then
				for _, m in ipairs(hand:GetChildren()) do
					if m:IsA("Motor6D") and m.Part1 == handle then st.motor = m break end
				end
			end
			if not c:GetAttribute("_RWPHooked") then
				c:SetAttribute("_RWPHooked", true) -- local to this client
				c:GetAttributeChangedSignal("Hidden"):Connect(function() applyHidden(c) end)
				if c:GetAttribute("Hidden") == true then applyHidden(c) end
			end
			return c
		end
	end
	return nil
end

-- (Dec 17 2026) as BodyIKController: R15 joints pitch about the character's own right axis, because the
-- R15 long-gun clips blade the upper torso (on an unturned chest this is the old Angles(p, 0, 0))
local function pitchAbout(char, j, base, angle)
	local part0 = j and (j:IsA("Motor6D") and j.Part0 or (j.Attachment0 and j.Attachment0.Parent))
	local root = char:FindFirstChild("HumanoidRootPart")
	if part0 and root then
		local axis = (part0.CFrame * base):VectorToObjectSpace(root.CFrame.RightVector)
		if axis.Magnitude > 0.5 then return base * CFrame.fromAxisAngle(axis.Unit, angle) end
	end
	return base * CFrame.Angles(angle, 0, 0)
end

local function pose(char, st, dt, now)
	local gun = gunOf(char, st, false)
	local want = tonumber(char:GetAttribute("AimPitch")) or 0
	st.pitch += (want - st.pitch) * math.min(1, dt * 12)
	local armsWant = gun and (char:GetAttribute("AimArms") == true or now < st.fxUntil) and 1 or 0
	st.arms += (armsWant - st.arms) * math.min(1, dt * 9)
	if st.neck and st.neckBase then
		local np = math.clamp(st.pitch, NECK_DOWN, NECK_UP)
		writeJointC0(st.neck, st.isR15 and pitchAbout(char, st.neck, st.neckBase, np) or st.neckBase * CFrame.Angles(-np, 0, 0))
	end
	if st.arms > 0.005 or st.armsWritten then
		local a = math.clamp(st.pitch, ARM_DOWN, ARM_UP)
		local alpha = st.arms > 0.005 and st.arms or 0
		if st.isR15 then
			if st.rs and st.rsBase then writeJointC0(st.rs, st.rsBase:Lerp(pitchAbout(char, st.rs, st.rsBase, a), alpha)) end
			if st.ls and st.lsBase then writeJointC0(st.ls, st.lsBase:Lerp(pitchAbout(char, st.ls, st.lsBase, a), alpha)) end
		else
			if st.rs then st.rs.C0 = RS_BASE:Lerp(RS_BASE * CFrame.Angles(0, 0, a), alpha) end
			if st.ls then st.ls.C0 = LS_BASE:Lerp(LS_BASE * CFrame.Angles(0, 0, -a), alpha) end
		end
		st.armsWritten = alpha > 0
	end
	-- the gun kicks back and up on each shot and springs home (local C1 only)
	local m = st.motor
	if m and (st.kick ~= 0 or st.kickVel ~= 0) then
		local acc = -420 * st.kick - 30 * st.kickVel
		st.kickVel += acc * dt
		st.kick += st.kickVel * dt
		if math.abs(st.kick) < 1e-4 and math.abs(st.kickVel) < 1e-3 then st.kick, st.kickVel = 0, 0 end
		m.C1 = (CFrame.new(0, 0, st.kick * 0.55) * CFrame.Angles(math.rad(st.kick * 55), 0, 0)):Inverse()
	end
end

local function poseIfNear(char, camPos, dt, now)
	local root = char and char.PrimaryPart
	if root and (root.Position - camPos).Magnitude < POSE_RANGE then
		local st = rigOf(char)
		if st and ((st.neck and st.neck.Parent) or (st.rs and st.rs.Parent)) then pose(char, st, dt, now) end
	end
end
RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 1 / 20)
	local cam = workspace.CurrentCamera
	if not cam then return end
	local camPos = cam.CFrame.Position
	local now = os.clock()
	if now > pruneAt then
		pruneAt = now + 3
		for char in pairs(rigs) do
			if not char.Parent then rigs[char] = nil end
		end
		for char in pairs(qaRigs) do
			if not char.Parent then qaRigs[char] = nil end
		end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player and p.Character then poseIfNear(p.Character, camPos, dt, now) end
	end
	for char in pairs(qaRigs) do
		if char.Parent then poseIfNear(char, camPos, dt, now) end
	end
end)

-- shots -------------------------------------------------------------------------
local function muzzleKit(gun)
	local endPart = gun:FindFirstChild("End", true)
	local handle = gun:FindFirstChild("Handle", true)
	local host = (endPart and endPart:IsA("BasePart")) and endPart or handle
	if not host then return nil end
	local found = host:FindFirstChild("RemoteMuzzle")
	if found then
		local f, s, l = found:FindFirstChild("Flash"), found:FindFirstChild("Smoke"), found:FindFirstChild("Light")
		if f and s and l then return { att = found, flash = f, smoke = s, light = l } end
		found:Destroy()
	end
	local att = Instance.new("Attachment")
	att.Name = "RemoteMuzzle"
	if host == handle then att.Position = Vector3.new(0, 0, -(handle.Size.Z * 0.5) - 0.05) end
	att.Parent = host
	local flash = Instance.new("ParticleEmitter")
	flash.Texture = "rbxasset://textures/particles/fire_main.dds"
	flash.LightEmission = 1
	flash.LightInfluence = 0
	flash.Rate = 0
	flash.Rotation = NumberRange.new(0, 360)
	flash.RotSpeed = NumberRange.new(-180, 180)
	flash.Lifetime = NumberRange.new(0.03, 0.06)
	flash.Speed = NumberRange.new(18, 32)
	flash.SpreadAngle = Vector2.new(6, 6)
	flash.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.34), NumberSequenceKeypoint.new(0.4, 0.2), NumberSequenceKeypoint.new(1, 0) })
	flash.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 210)), ColorSequenceKeypoint.new(0.3, Color3.fromRGB(255, 190, 60)), ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 80, 20)) })
	flash.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.4), NumberSequenceKeypoint.new(1, 1) })
	flash.Parent = att
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.LightInfluence = 1
	smoke.Rate = 0
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-30, 30)
	smoke.Lifetime = NumberRange.new(0.18, 0.35)
	smoke.Speed = NumberRange.new(1.5, 4)
	smoke.SpreadAngle = Vector2.new(25, 25)
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(0.5, 0.22), NumberSequenceKeypoint.new(1, 0.32) })
	smoke.Color = ColorSequence.new(Color3.fromRGB(210, 200, 180), Color3.fromRGB(140, 130, 120))
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.5, 0.75), NumberSequenceKeypoint.new(1, 1) })
	smoke.Parent = att
	local light = Instance.new("PointLight")
	light.Brightness = 1.6
	light.Range = 12
	light.Color = Color3.fromRGB(255, 210, 120)
	light.Shadows = false
	light.Enabled = false
	light.Parent = att
	flash.Name, smoke.Name, light.Name = "Flash", "Smoke", "Light" -- found by name next shot
	return { att = att, flash = flash, smoke = smoke, light = light }
end

local function tracer(from, to, fx)
	local seg = to - from
	local len = seg.Magnitude
	if len < 4 then return end
	local dir = seg / len
	local tw = (fx and fx.tracerWidth) or 0.06
	local tLen = (fx and fx.tier == "Mythic") and 7 or 4
	local streak = Instance.new("Part")
	streak.Anchored = true
	streak.CanCollide = false
	streak.CanQuery = false
	streak.CanTouch = false
	streak.CastShadow = false
	streak.Material = Enum.Material.Neon
	streak.Color = (fx and fx.primary) or Color3.fromRGB(255, 220, 150)
	streak.Transparency = fx and 0.1 or 0.2
	streak.Size = Vector3.new(tw, tw, tLen)
	streak.CFrame = CFrame.lookAt(from + dir * (tLen * 0.5), from + dir * tLen)
	streak.Parent = workspace
	local t = 0
	local conn
	conn = RunService.Heartbeat:Connect(function(dt)
		t += 620 * dt
		if t >= len or not streak.Parent then
			conn:Disconnect()
			streak:Destroy()
			return
		end
		local head = math.min(len, t + tLen * 0.5)
		streak.CFrame = CFrame.lookAt(from + dir * math.max(0, head - tLen), from + dir * head)
	end)
end

local function gunshot(gun, spec, fx)
	local sid = spec and spec.fireSoundId
	if type(sid) ~= "string" or sid == "" or sid == "rbxassetid://0" then return end
	local host = gun:FindFirstChild("Handle", true) or gun.PrimaryPart
	if not host then return end
	local s = Instance.new("Sound")
	s.SoundId = sid
	s.Volume = 0.85
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 14
	s.RollOffMaxDistance = 450
	s.Parent = host
	s:Play()
	Debris:AddItem(s, 3)
	if fx and fx.shotSound then
		local hs = Instance.new("Sound")
		hs.SoundId = fx.shotSound
		hs.Volume = (fx.shotVol or 0.3) * 0.85
		hs.PlaybackSpeed = fx.shotPitch or 1.35
		hs.RollOffMode = Enum.RollOffMode.InverseTapered
		hs.RollOffMinDistance = 12
		hs.RollOffMaxDistance = 260
		hs.Parent = host
		hs:Play()
		Debris:AddItem(hs, 2.5)
	end
end

local function onShot(char, weaponId, endPos)
	local st = rigOf(char)
	local gun = st and gunOf(char, st, true)
	if not gun then return end
	local fx = gunFx(gun)
	local spec = type(weaponId) == "string" and ItemRegistry.get(weaponId) or nil
	gunshot(gun, spec, fx)
	st.fxUntil = os.clock() + 0.4 -- the arms come up for the shot
	local auto = spec and spec.fireMode == "auto"
	st.kickVel += auto and 2.6 or 5.2
	if gun:GetAttribute("Hidden") == true then return end
	local cam = workspace.CurrentCamera
	local k = muzzleKit(gun)
	if not k or not cam or (k.att.WorldPosition - cam.CFrame.Position).Magnitude > FX_RANGE then return end
	if fx then
		k.flash.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, fx.core or Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(0.35, fx.primary),
			ColorSequenceKeypoint.new(1, fx.secondary or fx.primary),
		})
		k.light.Color = fx.primary
	end
	k.flash:Emit(fx and 12 or 9)
	k.smoke:Emit(4)
	local my = (k.att:GetAttribute("Shot") or 0) + 1
	k.att:SetAttribute("Shot", my)
	-- brightness carries the flash, not just Enabled: DistancePerfCuller may switch a light back on
	-- (it isn't, for guns in player characters, but a light left on at 0 shows nothing either way)
	k.light.Brightness = fx and 2.2 or 1.6
	k.light.Enabled = true
	task.delay(0.06, function()
		if k.att:GetAttribute("Shot") == my and k.light.Parent then
			k.light.Brightness = 0
			k.light.Enabled = false
		end
	end)
	if typeof(endPos) == "Vector3" then tracer(k.att.WorldPosition, endPos, fx) end
end

-- Studio QA only: a solo playtest has no other players, so a test can hand this script any R6 rig
-- (with a server-style gun) to pose and to shoot: QA:Fire(rig) / QA:Fire(rig, weaponId, endPos)
if RunService:IsStudio() then
	local qa = Instance.new("BindableEvent")
	qa.Name = "QA"
	qa.Parent = script
	qa.Event:Connect(function(char, weaponId, endPos)
		if typeof(char) ~= "Instance" then return end
		qaRigs[char] = true
		if weaponId then onShot(char, weaponId, endPos) end
	end)
end

local weaponFx = remotes:WaitForChild("WeaponFx", 30)
if weaponFx then
	weaponFx.OnClientEvent:Connect(function(shooter, weaponId, endPos)
		if typeof(shooter) ~= "Instance" or not shooter:IsA("Player") or shooter == player then return end
		if shooter.Character then onShot(shooter.Character, weaponId, endPos) end
	end)
end
