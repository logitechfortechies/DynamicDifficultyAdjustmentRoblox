-- TwoHandGrip (client): long guns and two-handed melee are held with both hands.
-- The weapon clips only drive the right hand onto the grip; after the Animator
-- has posed each R6 character this aims its Left Shoulder so the left hand
-- lands on the weapon's support point:
--   guns   M4 / Shotgun / SMG / HuntingRifle (and any long gun): the Foregrip,
--          Pump or Handguard part, else ~40% of the way down the barrel
--   melee  FireAxe / Crowbar while swung (MeleeWeapon): up the haft
--   pistols Makarov / USP / Judge / Magnum: the left hand cups the shooting hand
--          (let go while sprinting so both arms can pump)
-- The knife and fists stay one-handed. It runs for every character on every
-- client (players and the JGSDF allies in Workspace.Allies), so everyone sees it
-- without any extra network traffic. Left-hand clips (reload, heal, kick,
-- punches, pushes, grabs, vaults...) are left alone: they are recognised by clip
-- id (LocalAnimations / AnimIds) and, for your own character, by WeaponController's
-- flags. The driver of a vehicle keeps both hands on the wheel.
-- (Same script in the Ward and the Lobby: keep them in step.)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local TWO_HANDED = { M4 = true, Shotgun = true, SMG = true, HuntingRifle = true, FireAxe = true, Crowbar = true }
local ONE_HANDED = { CombatKnife = true }
local PISTOLS = { Marakov = true, Handgun = true, USP = true, Magnum = true, Magnum44 = true, Judge = true }
-- pistol support point in Handle space (+Y up, -Z toward the muzzle): beside and
-- just under the shooting hand, so the left hand wraps it
local PISTOL_SUPPORT = CFrame.new(-0.34, -0.16, 0.06)
local SPRINT_SPEED = 17.5

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalAnimations = require(ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("LocalAnimations"))
local localPlayer = Players.LocalPlayer
-- clips that use the left hand for something else, by id (their Animation
-- objects are all called "Animation", so names alone can't tell them apart)
local BUSY_CLIPS = {
	"Weapon/Pistol Reload", "Weapon/Rifle Reload", "Weapon/Pistol Equip", "Weapon/Rifle Equip",
	"Weapon/Shotgun Load Shell", "Weapon/Shotgun Pump", "Weapon/Rifle Bolt",
	"Weapon/Revolver Open", "Weapon/Revolver Load", "Weapon/Revolver Close",
	"Player/Healing", "Player/Pickup", "Player/Parry", "Player/Push", "Player/Kick", "Player/Grab Hold",
	"Player/Throw", "Player/Melee Light A", "Player/Melee Light B", "Player/Melee Heavy",
	"Player/Punch Jab", "Player/Punch Cross", "Player/Uppercut", "Player/Stomp", "Player/Heat Stomp",
	"Player/Charge Windup", "Player/Charge Dash", "Player/Downed", "Player/Vault", "Player/Drive", "Player/Harvest",
	-- CombatClips (Nov 21 2026); the 2H swings and 2H Ready keep the left hand on the haft
	"Player/Punch Hook", "Player/Kick Roundhouse", "Player/Parry Counter", "Player/Knife Heavy",
	"Player/Fight Stance", "Player/Melee 1H Ready", "Player/Grabbed Start", "Player/Grabbed Struggle", "Player/Grab Escape",
}
local busyIds = nil
local function getBusyIds()
	if busyIds then return busyIds end
	busyIds = {}
	for _, path in ipairs(BUSY_CLIPS) do
		local ok, id = pcall(LocalAnimations.get, path)
		if ok and id then busyIds[id] = true end
	end
	return busyIds
end
local SUPPORT_PARTS = { "Foregrip", "Pump", "Handguard" }
local SKIP_CLIPS = { "Reload", "Inspect", "Heal", "Kick", "Push", "Punch", "Uppercut", "Charge", "Stomp",
	"Throw", "Grab", "Vault", "Pickup", "Equip", "Downed", "Hurt", "Parry", "Hold" }
local MAX_STRETCH = 0.45 -- studs the shoulder may push forward to reach
local REACH = 2.0        -- shoulder joint to hand, plus the stretch
local BLADE = math.rad(42) -- aiming a long gun: the torso turns the left shoulder forward
local AIM_FLAT = 0.42    -- a barrel this close to level counts as aimed / shooting

local cache = setmetatable({}, { __mode = "k" }) -- character -> { shoulder, animator }
local weaponInfo = setmetatable({}, { __mode = "k" }) -- weapon model -> { handle, support, offset, melee }

local function infoFor(model)
	local info = weaponInfo[model]
	if info ~= nil then return info or nil end
	local key = model:GetAttribute("GunKit")
	key = type(key) == "string" and key:gsub("^TLN_", "") or nil
	local handle = model:FindFirstChild("Handle") or model.PrimaryPart
	if not handle or not handle:IsA("BasePart") or (key and ONE_HANDED[key]) then weaponInfo[model] = false return nil end
	if key and PISTOLS[key] then
		local vis
		for _, p in ipairs(model:GetDescendants()) do
			if p:IsA("BasePart") and p.Transparency < 1 then vis = p break end
		end
		info = vis and { handle = handle, melee = false, pistol = true, vis = vis, offset = PISTOL_SUPPORT } or false
		weaponInfo[model] = info
		return info or nil
	end
	-- how far the weapon reaches down its barrel / haft (Handle -Z)
	local reach, vis = 0, nil
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") and p.Transparency < 1 then
			vis = vis or p
			local rel = handle.CFrame:PointToObjectSpace(p.Position)
			reach = math.max(reach, -rel.Z + p.Size.Z / 2)
		end
	end
	if not vis then weaponInfo[model] = false return nil end
	local melee = model.Name == "MeleeWeapon"
	if not ((key and TWO_HANDED[key]) or (not melee and reach > 2.6)) then weaponInfo[model] = false return nil end
	local support
	if not melee then
		for _, n in ipairs(SUPPORT_PARTS) do
			local p = model:FindFirstChild(n)
			if p and p:IsA("BasePart") then support = p break end
		end
	end
	info = {
		handle = handle, support = support, melee = melee, vis = vis,
		-- no support part: 40% down a gun; a hand's width up an axe / bar haft
		offset = melee and CFrame.new(0, 0, -math.clamp(reach * 0.3, 0.7, 1.1)) or CFrame.new(0, 0.05, -reach * 0.4),
	}
	weaponInfo[model] = info
	return info
end

local function heldWeapon(char)
	local swing = char:FindFirstChild("MeleeWeapon")
	if swing and swing:IsA("Model") then return swing end
	for _, c in ipairs(char:GetChildren()) do
		if c:IsA("Model") and c.Name:sub(1, 4) == "TLN_" then return c end
	end
	-- allies carry theirs as "Gun" on the same WeaponGrip motor
	local arm = char:FindFirstChild("Right Arm")
	local grip = arm and arm:FindFirstChild("WeaponGrip")
	local h = grip and grip.Part1
	local m = h and h:FindFirstAncestorWhichIsA("Model")
	if m and m ~= char and m.Parent == char then return m end
	return nil
end

local function busyLeftHand(animator, char)
	if char == localPlayer.Character and (_G.IS_RELOADING or _G.IS_MELEE or _G.IS_KICKING or _G.IS_GRABBED) then
		return true
	end
	local ids = getBusyIds()
	for _, t in ipairs(animator:GetPlayingAnimationTracks()) do
		if t.WeightCurrent > 0.25 and t.Animation and ids[t.Animation.AnimationId] then return true end
		local n = (t.Animation and t.Animation.Name or "") .. " " .. t.Name
		for _, s in ipairs(SKIP_CLIPS) do
			if n:find(s) then return true end
		end
	end
	return false
end

-- Aiming / shooting a long gun: blade the body (left shoulder forward) and turn
-- the right arm back by the same amount, so the gun keeps pointing exactly where
-- it did. Every frame all four sign pairings are tried on paper; of those that
-- keep the barrel on target, the one that brings the left shoulder closest to
-- the support point wins (no cached choice, so a pose caught mid-blend can't
-- lock a rig into blading the wrong way). Nothing changes if no pairing helps.
local SIGN_PAIRS = { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }
local MAX_TURN = 0.12
local function bladed(char, rec, info, rj, rs)
	local hrp, torso, rarm = char:FindFirstChild("HumanoidRootPart"), char:FindFirstChild("Torso"), char:FindFirstChild("Right Arm")
	if not (hrp and torso and rarm) then return false end
	local handle = info.handle
	local handleOff = rarm.CFrame:ToObjectSpace(handle.CFrame)
	local support = info.support and info.support.Position or (handle.CFrame * info.offset).Position
	local supportOff = handle.CFrame:PointToObjectSpace(support)
	local dir0 = handle.CFrame.LookVector
	local rjT, rsT = rj.Transform, rs.Transform
	local function trial(sgn, c)
		local t = hrp.CFrame * rj.C0 * (CFrame.Angles(0, 0, sgn * BLADE) * rjT) * rj.C1:Inverse()
		local ra = t * rs.C0 * (CFrame.Angles(0, c * BLADE, 0) * rsT) * rs.C1:Inverse()
		local h = ra * handleOff
		local lj = (t * rec.shoulder.C0).Position
		return (h.LookVector - dir0).Magnitude, (h * supportOff - lj).Magnitude
	end
	-- reach with no blade, for comparison
	local t0 = hrp.CFrame * rj.C0 * rjT * rj.C1:Inverse()
	local baseReach = (support - (t0 * rec.shoulder.C0).Position).Magnitude
	local best, bestReach = nil, baseReach - 0.05
	for _, p in ipairs(SIGN_PAIRS) do
		local turn, reach = trial(p[1], p[2])
		if turn < MAX_TURN and reach < bestReach then best, bestReach = p, reach end
	end
	if not best then return false end
	rj.Transform = CFrame.Angles(0, 0, best[1] * BLADE) * rjT
	rs.Transform = CFrame.Angles(0, best[2] * BLADE, 0) * rsT
	return true
end

local function solve(char, rec, info)
	local torso = char:FindFirstChild("Torso")
	if not torso then return end
	local target = info.support and info.support.Position or (info.handle.CFrame * info.offset).Position
	local sh = rec.shoulder
	local J = torso.CFrame * sh.C0
	-- out of reach (the foregrip on a long barrel): slide the hold back toward the
	-- magwell until the hand can get there
	if (target - J.Position).Magnitude > REACH then
		local near = (info.handle.CFrame * CFrame.new(0, 0.05, -0.45)).Position
		for i = 1, 10 do
			local p = target:Lerp(near, i / 10)
			if (p - J.Position).Magnitude <= REACH then target = p break end
			if i == 10 then target = p end
		end
	end
	-- the hand (bottom of the arm) in the joint's frame with no rotation applied
	local hand0 = sh.C1:Inverse() * Vector3.new(0, -1, 0)
	local want = J:PointToObjectSpace(target)
	if want.Magnitude < 0.2 then return end
	local a, b = hand0.Unit, want.Unit
	local axis = a:Cross(b)
	local angle = math.acos(math.clamp(a:Dot(b), -1, 1))
	local rot = axis.Magnitude > 1e-4 and CFrame.fromAxisAngle(axis.Unit, angle) or CFrame.identity
	local stretch = math.clamp(want.Magnitude - hand0.Magnitude, 0, MAX_STRETCH)
	sh.Transform = CFrame.new(b * stretch) * rot
end

local rigs = {}
local alliesFolder = nil
-- (Nov 28 2026) the support hand is a close-up detail: rigs further than this from the camera
-- keep their animation's own hand and cost nothing per frame
local GRIP_RANGE = 110
RunService.PreSimulation:Connect(function()
	table.clear(rigs)
	local camPos = workspace.CurrentCamera.CFrame.Position
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(rigs, p.Character) end
	end
	alliesFolder = alliesFolder or workspace:FindFirstChild("Allies")
	if alliesFolder then
		for _, a in ipairs(alliesFolder:GetChildren()) do
			if a:IsA("Model") then table.insert(rigs, a) end
		end
	end
	for _, char in ipairs(rigs) do
		local pivot = char.PrimaryPart
		if char.Parent and (pivot == nil or (pivot.Position - camPos).Magnitude <= GRIP_RANGE) then
			local rec = cache[char]
			if rec == nil then
				local torso = char:FindFirstChild("Torso")
				local hum = char:FindFirstChildOfClass("Humanoid")
				local sh = torso and torso:FindFirstChild("Left Shoulder")
				local rs = torso and torso:FindFirstChild("Right Shoulder")
				local hrp = char:FindFirstChild("HumanoidRootPart")
				local rj = hrp and hrp:FindFirstChild("RootJoint")
				local an = hum and hum:FindFirstChildOfClass("Animator")
				rec = (sh and an) and { shoulder = sh, animator = an, hum = hum, rj = rj, rs = rs } or false
				if rec then cache[char] = rec end
			end
			if rec and rec.hum.Health > 0 and char:GetAttribute("Downed") ~= true then
				local w = heldWeapon(char)
				local info = w and infoFor(w)
				-- (Handles are invisible markers: a weapon counts as shown while a real part is)
				local seat = rec.hum.SeatPart
				local driving = seat ~= nil and seat:GetAttribute("Role") == "drive"
				local hrp = char:FindFirstChild("HumanoidRootPart")
				local sprinting = info and info.pistol and hrp and hrp.AssemblyLinearVelocity.Magnitude > SPRINT_SPEED
				if info and not driving and not sprinting and info.vis.Parent and info.vis.Transparency < 1 and info.vis.LocalTransparencyModifier < 1 then
					if not busyLeftHand(rec.animator, char) then
						-- a gun held level is being aimed or fired: two hands, bladed stance
						if not info.melee and not info.pistol and rec.rj and rec.rs and math.abs(info.handle.CFrame.LookVector.Y) < AIM_FLAT then
							bladed(char, rec, info, rec.rj, rec.rs)
						end
						solve(char, rec, info)
					end
				end
			end
		end
	end
end)
