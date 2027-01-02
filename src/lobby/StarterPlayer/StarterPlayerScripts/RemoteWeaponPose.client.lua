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
local GunFx = require(HG.Modules:WaitForChild("GunFx"))
local okArmy, ArmyData = pcall(require, HG.Modules:WaitForChild("ArmyData", 5)) -- guns only soldiers carry
if not okArmy then ArmyData = nil end
local okCos, CosmeticCatalog = pcall(require, HG:WaitForChild("Modules"):WaitForChild("CosmeticCatalog", 5))
local function gunFx(gun)
	if not (gun and okCos and CosmeticCatalog and CosmeticCatalog.getWeaponFx) then return nil end
	return CosmeticCatalog.getWeaponFx(gun:GetAttribute("WeaponSkinId"))
end

local POSE_RANGE = 220   -- studs from the camera; further away nobody can tell
local FX_RANGE = 380     -- flashes / tracers beyond this are skipped (the gunshot still plays)

-- NB no weak tables keyed by Instances here: Luau collects an Instance's wrapper object whenever no
-- script holds it, even while the Instance itself lives on, and the weak entry goes with it. So the
-- pose states are a plain table pruned every few seconds, the muzzle kit is found by name and the
-- Hidden listener is marked with a (local) attribute.
_G.REMOTE_AIM = {}   -- character -> { pitch, arms, gun }: read by BodyMotion
local rigs = {}      -- character -> pose state
local qaRigs = {}    -- Studio QA stand-ins for other players
local pruneAt = 0

local function applyHidden(gun)
	local h = gun:GetAttribute("Hidden") == true
	for _, d in ipairs(gun:GetDescendants()) do
		if d:IsA("BasePart") then d.LocalTransparencyModifier = h and 1 or 0 end
	end
end

local function rigOf(char)
	local st = rigs[char]
	if st then return st end
	if not (char:FindFirstChild("Head") and char:FindFirstChildOfClass("Humanoid")) then return nil end
	st = { pitch = 0, arms = 0, kick = 0, kickVel = 0, fxUntil = 0, gun = nil, scanAt = 0 }
	rigs[char] = st
	return st
end

-- the server-built gun (WeaponDisplayService) in this character, cached
local function gunOf(char, st, force)
	local g = st.gun
	if g and g.Parent == char and g:GetAttribute("Stowed") ~= true then return g end
	st.gun, st.motor = nil, nil
	local now = os.clock()
	if not force and now < st.scanAt then return nil end
	st.scanAt = now + 0.25
	for _, c in ipairs(char:GetChildren()) do
		if c:IsA("Model") and c:GetAttribute("Stowed") ~= true and (c:GetAttribute("_TLNServerWeapon") == true or c:GetAttribute("NpcGun") ~= nil) then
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

local function pose(char, st, dt, now)
	local gun = gunOf(char, st, false)
	local want = tonumber(char:GetAttribute("AimPitch")) or 0
	st.pitch += (want - st.pitch) * math.min(1, dt * 12)
	local armsWant = gun and (char:GetAttribute("AimArms") == true or now < st.fxUntil) and 1 or 0
	st.arms += (armsWant - st.arms) * math.min(1, dt * 9)
	-- BodyMotion bends the chest, head and arms (it owns the joints); this only says how far
	local rec = st.aim
	if not rec then
		rec = { pitch = 0, arms = 0, gun = { arms = 0, yaw = 0, torso = 0 } }
		st.aim = rec
	end
	rec.pitch, rec.arms = st.pitch, st.arms
	rec.gun.arms, rec.gun.torso = st.kick * 0.32, st.kick * 0.14
	_G.REMOTE_AIM[char] = rec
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

-- (Dec 24 2026) soldiers and allies with a gun (ServerStorage.NpcGun tags them) are posed like other players
local npcs = {}
do
	local CS = game:GetService("CollectionService")
	for _, m in ipairs(CS:GetTagged("NpcGun")) do npcs[m] = true end
	CS:GetInstanceAddedSignal("NpcGun"):Connect(function(m) npcs[m] = true end)
	CS:GetInstanceRemovedSignal("NpcGun"):Connect(function(m) npcs[m] = nil end)
end
local function poseIfNear(char, camPos, dt, now, range)
	local root = char and (char.PrimaryPart or char:FindFirstChild("HumanoidRootPart"))
	if root and (root.Position - camPos).Magnitude < (range or POSE_RANGE) then
		local st = rigOf(char)
		if st then pose(char, st, dt, now) end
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
			if not char.Parent then rigs[char] = nil _G.REMOTE_AIM[char] = nil end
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
	for char in pairs(npcs) do
		if char.Parent then poseIfNear(char, camPos, dt, now, 130) end
	end
end)

-- shots -------------------------------------------------------------------------
local function gunshot(gun, spec, fx)
	local sid = spec and spec.fireSoundId
	local can = spec and (gun:FindFirstChild("SUPR", true) or gun:FindFirstChild("SUPP", true)) ~= nil -- a silencer on it
	if can and not spec.silent then sid = "rbxassetid://9119135228" end
	if type(sid) ~= "string" or sid == "" or sid == "rbxassetid://0" then return end
	local host = gun:FindFirstChild("Handle", true) or gun.PrimaryPart
	if not host then return end
	local s = Instance.new("Sound")
	s.SoundId = sid
	s.Volume = can and 0.5 or spec.silent and 0.4 or 0.85
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = can and 7 or spec.silent and 5 or 14
	s.RollOffMaxDistance = can and 130 or spec.silent and 40 or 450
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

-- somebody else's minigun: the barrels turn while it fires and run down after -- (arms patch)
local turning = {} -- gun -> { weld, rest, speed, angle, till }
local function turn(gun)
	local t = turning[gun]
	if not t then
		local handle, b = gun:FindFirstChild("Handle", true), gun:FindFirstChild("Barrels", true)
		if not handle or not b then return end
		for _, holder in ipairs({ handle, b }) do
			for _, wc in ipairs(holder:GetChildren()) do
				if wc:IsA("WeldConstraint") and (wc.Part1 == b or wc.Part0 == b) then wc:Destroy() end
			end
		end
		local w = Instance.new("Weld")
		w.Part0, w.Part1, w.C0 = handle, b, handle.CFrame:ToObjectSpace(b.CFrame)
		w.Parent = handle
		t = { weld = w, rest = w.C0, speed = 0, angle = 0, till = 0 }
		turning[gun] = t
	end
	t.till = os.clock() + 0.25
end
RunService.RenderStepped:Connect(function(dt)
	for gun, t in pairs(turning) do
		if not gun.Parent or not t.weld.Parent then
			turning[gun] = nil
		else
			t.speed += ((os.clock() < t.till and 26 or 0) - t.speed) * (1 - math.exp(-dt * 3))
			if t.speed > 0.05 then
				t.angle = (t.angle + t.speed * dt) % (2 * math.pi)
				t.weld.C0 = t.rest * CFrame.Angles(0, 0, t.angle)
			end
		end
	end
end)

local function onShot(char, weaponId, endPos)
	local st = rigOf(char)
	local gun = st and gunOf(char, st, true)
	if not gun then return end
	local fx = gunFx(gun)
	local spec = type(weaponId) == "string" and (npcs[char] and ArmyData and ArmyData.spec(weaponId) or ItemRegistry.get(weaponId)) or nil
	if npcs[char] and os.clock() - (st.shotAt or 0) < 0.07 then else gunshot(gun, spec, fx) end
	st.shotAt = os.clock()
	st.fxUntil = os.clock() + 0.4 -- the arms come up for the shot
	local auto = spec and spec.fireMode == "auto"
	st.kickVel += auto and 2.6 or 5.2
	if gun:GetAttribute("Hidden") == true then return end
	local cam = workspace.CurrentCamera
	local handle = gun:FindFirstChild("Handle", true)
	if not cam or not handle or (handle.Position - cam.CFrame.Position).Magnitude > FX_RANGE then return end
	local class = GunFx.classOf(weaponId, gun, spec)
	GunFx.muzzle(gun, class, false, fx)
	if class == "minigun" then turn(gun) end
	local endPart = gun:FindFirstChild("End", true)
	local from = endPart and endPart.Position or handle.Position + handle.CFrame.LookVector
	if typeof(endPos) == "Vector3" and class ~= "silenced" then GunFx.tracer(from, endPos, fx, false) end
	local shell = ((class == "rifle" or class == "silenced" or class == "minigun") and "Casing_Rifle") or ((class == "pistol" or class == "smg") and "Casing_Pistol") or nil
	if shell and (handle.Position - cam.CFrame.Position).Magnitude < 60 then
		GunFx.casing(shell, handle.CFrame * CFrame.new(0.08, 0.4, -0.3), handle.CFrame.RightVector * 8 + Vector3.new(0, 6, 0))
	end
end

-- a shot from a soldier or an ally (AllyClient); true = drawn here
_G.TLN_NPC_SHOT = function(model, endPos)
	if not npcs[model] or not model.Parent then return false end
	local st = rigOf(model)
	local gun = st and gunOf(model, st, true)
	if not gun then return false end
	onShot(model, gun:GetAttribute("NpcGun"), endPos)
	return true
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

-- (holster 1) Dec 25 2026

-- (silencer 1) Jan 1 2027
