-- MeleeController
local Keybinds = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Keybinds")) -- Settings > CONTROLS
--
--   [LMB] / [X] tap   attack. With your best melee weapon (Fire Axe > Crowbar >
--                     knife): light, light, light, then a heavy finisher.
--                     Bare-handed: jab, cross, hook, UPPERCUT (knocks it down).
--                     Keep pressing - presses are buffered, so mashing chains.
--   [LMB] / [X] hold  heavy blow (fists: an uppercut haymaker)
--   [RMB] / [Z]       push (tap) / shoulder charge (hold); see [Z] below
--   Left / right mouse only fight while no gun is out (a gun owns them);
--   [X] works any time as a quick melee.
--   [B]       punches only (no weapon wear)
--   [Z] tap   push - shoves zombies back and staggers them; a staggered
--             zombie can then be kicked with [E] (the existing kick)
--   [Z] hold  shoulder charge: coil up, release (or hold 0.8s) to drive
--             forward and knock down what's in the way. Sprint + [Z] charges
--             straight away.
--   any attack    on an anomaly lying on the ground: a stomp
--   [G]           grab a staggered anomaly and carry it; [G] or any attack
--                 throws it (it bowls over others and slams into walls)
--   [RMB] / [Z]   two hits into a string: ROUNDHOUSE kick finisher (wide arc,
--                 knocks down up to four)
--   right after a successful parry [F]: any attack is the PARRY COUNTER
--   Fire Axe / Crowbar swing two-handed (Melee 2H Light A / B), the knife's
--   heavy is a lunging stab (Knife Heavy). Between blows you hold a guard
--   (Fight Stance) or the weapon at the ready (Melee 1H / 2H Ready).
--   [T]           Heat Action once the Heat meter is half full (was Q, which
--                 also quick-heals - PickupClient): CURB STOMP
--                 (downed), EXECUTION (staggered + melee weapon), FISTICUFFS
--                 (anything else), WALL SLAM / HEAT THROW (while carrying)
-- Every attack soft-locks onto the nearest anomaly (or deployed player) in
-- front of the camera: you turn to face it and step in when it's just out of
-- reach, and MeleeServer gets it as a hint (it still checks range and line of
-- sight). Landed hits give hit-stop and a camera kick. Getting hit by another
-- player's melee (MeleeImpact) slides you back and briefly stops your attacks.

local Players           = game:GetService("Players")
local UserInputService  = game:GetService("UserInputService")
local RunService        = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PVP_ON = (function()
	local ok, cfg = pcall(function() return require(ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("PlaceConfig")) end)
	return ok and type(cfg) == "table" and cfg.PVP == true
end)()
local TweenService      = game:GetService("TweenService")

local player    = Players.LocalPlayer
local character = script.Parent
local humanoid  = character:WaitForChild("Humanoid")
local animator  = humanoid:WaitForChild("Animator")
local rootPart  = character:WaitForChild("HumanoidRootPart")
local camera    = workspace.CurrentCamera

local hg = ReplicatedStorage:WaitForChild("HorrorGame")
local LocalAnimations = require(hg:WaitForChild("Modules"):WaitForChild("LocalAnimations"))
local okReg, ItemRegistry = pcall(require, hg.Modules:WaitForChild("ItemRegistry", 10))
if not okReg then ItemRegistry = nil end
local meleeRequest  = hg.Remotes:WaitForChild("MeleeRequest")
local meleeFeedback = hg.Remotes:WaitForChild("MeleeFeedback")
local meleeImpact   = hg.Remotes:WaitForChild("MeleeImpact", 10)
local MeleeFx = require(hg.Modules:WaitForChild("MeleeFx"))
local ImpactFx = require(hg.Modules:WaitForChild("ImpactFx"))

local CLIPS = {
	lightA = "Player/Melee Light A", lightB = "Player/Melee Light B", heavy = "Player/Melee Heavy",
	push = "Player/Push", jab = "Player/Punch Jab", cross = "Player/Punch Cross",
	windup = "Player/Charge Windup", charge = "Player/Charge Dash",
	stomp = "Player/Stomp", heatStomp = "Player/Heat Stomp", hold = "Player/Grab Hold",
	throw = "Player/Throw", uppercut = "Player/Uppercut", hook = "Player/Punch Hook",
	lightA2 = "Player/Melee 2H Light A", lightB2 = "Player/Melee 2H Light B", knifeHeavy = "Player/Knife Heavy",
	roundhouse = "Player/Kick Roundhouse", counter = "Player/Parry Counter",
	stance = "Player/Fight Stance", ready1 = "Player/Melee 1H Ready", ready2 = "Player/Melee 2H Ready",
}
local LOOPED = { windup = true, stance = true, ready1 = true, ready2 = true }
local STANCES = { stance = true, ready1 = true, ready2 = true }
-- if a clip is missing, borrow the closest one
local FALLBACK = { hook = "cross", lightA2 = "lightA", lightB2 = "lightB", knifeHeavy = "heavy", counter = "cross", roundhouse = "push" }
local TWO_HANDED = { FireAxe = true, Crowbar = true } -- both hands on the haft (design rule)
local STANCE_HOLD = 2.4 -- guard / weapon ready after the last blow (MeleeServer WEAPON_LINGER)
local COUNTER_WINDOW = 1.2 -- after a parry (MeleeServer allows 1.4)
-- timings match MeleeServer
local DURATION = { light = 0.46, heavy = 0.95, push = 0.60, jab = 0.36, cross = 0.42, hook = 0.44, uppercut = 0.58, charge = 0.55, stomp = 0.65, roundhouse = 0.75, counter = 0.60 }
local COOLDOWN = { light = 0.36, heavy = 0.90, push = 1.10, jab = 0.24, cross = 0.30, hook = 0.32, uppercut = 0.55, charge = 2.4, stomp = 0.70, roundhouse = 0.70, counter = 0.50 }
local REACH    = { light = 6.5,  heavy = 7.5,  push = 6.0,  jab = 5.5,  cross = 6.0, hook = 5.8, uppercut = 5.8, charge = 4.0, stomp = 6.5, roundhouse = 6.8, counter = 6.0 }
-- where the lunge stops: close enough that the blow visibly lands (R6 arms are short)
local STRIKE_DIST = { jab = 2.9, cross = 3.0, hook = 2.8, uppercut = 2.7, light = 3.7, heavy = 4.1, stomp = 2.6, push = 3.2, roundhouse = 3.4, counter = 2.8 }
local LUNGE_MAX, LUNGE_TIME = 5, 0.12
-- how far from you the fist, the bar or the foot meets the part it hits; a stunned body hangs forward
local ARM = { jab = 2.35, cross = 2.35, hook = 1.95, uppercut = 1.8, counter = 2.2, push = 2.15, light = 3.1, heavy = 3.3, roundhouse = 3.0 }
local AT_HEAD = { jab = true, cross = true, hook = true, uppercut = true, counter = true }
local PUNCHES = { "jab", "cross", "hook", "uppercut" }
local BUFFER = 0.35          -- a press this close to the end of the current move is queued
local SWING_SFX = {
	punch  = { "rbxassetid://111254855668531" },
	weapon = { "rbxassetid://9120972444", "rbxassetid://9120972323", "rbxassetid://9120972321" },
	blade  = { "rbxassetid://9119751240", "rbxassetid://9119750762", "rbxassetid://9119752176", "rbxassetid://9119751819" }, -- Pro Sound Effects "Sword Whip"
}
local HEAT_COST = 50
local HEAT_DUR = { CURB_STOMP = 1.15, EXECUTION = 1.30, FISTICUFFS = 1.45, WALL_SLAM = 0.70, HEAT_THROW = 0.75 }
local HEAT_BLUE = Color3.fromRGB(214, 172, 98) -- brass, like everything else you earn (it was blue until Dec 23 2026)
local HEAVY_HOLD, HEAVY_AUTO   = 0.3, 0.6
local CHARGE_HOLD, CHARGE_AUTO = 0.25, 0.8
local DASH_SPEED, DASH_TIME    = 30, 0.38
local LOCK_RANGE, LOCK_DOT     = 10, 0.35  -- soft lock: within 10 studs, ~70 degrees off the camera
local HUG_RANGE                = 3.5       -- ...or right next to you, up to ~120 degrees off
local STEP_MAX, STEP_TIME      = 3, 0.12   -- step in toward a target that's just out of reach
local COMBO_WINDOW             = 0.9       -- a press within this of the last attack continues the string

---------------------------------------------------------------------------
-- HUD: durability bar + short messages
---------------------------------------------------------------------------
local OSWALD = "rbxasset://fonts/families/Oswald.json"
local gui = Instance.new("ScreenGui")
gui.Name = "MeleeHud"
gui.ResetOnSpawn = true
gui.IgnoreGuiInset = true
gui.DisplayOrder = 4
gui.Parent = player:WaitForChild("PlayerGui")

local box = Instance.new("Frame")
box.Size = UDim2.fromOffset(260, 46)
box.Position = UDim2.new(0.5, 0, 1, -196)
box.AnchorPoint = Vector2.new(0.5, 1)
box.BackgroundTransparency = 1
box.Parent = gui
local scale = Instance.new("UIScale"); scale.Parent = box

local label = Instance.new("TextLabel")
label.Size = UDim2.new(1, 0, 0, 22)
label.BackgroundTransparency = 1
label.FontFace = Font.new(OSWALD, Enum.FontWeight.Medium)
label.TextSize = 16
label.TextColor3 = Color3.fromRGB(232, 224, 210)
label.TextStrokeTransparency = 0.5
label.TextTransparency = 1
label.Text = ""
label.Parent = box

local track = Instance.new("Frame")
track.Size = UDim2.fromOffset(180, 4)
track.Position = UDim2.new(0.5, 0, 0, 28)
track.AnchorPoint = Vector2.new(0.5, 0)
track.BackgroundColor3 = Color3.new(0, 0, 0)
track.BackgroundTransparency = 1
track.BorderSizePixel = 0
track.Parent = box
local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(1, 1)
fill.BackgroundColor3 = Color3.fromRGB(232, 224, 210)
fill.BackgroundTransparency = 1
fill.BorderSizePixel = 0
fill.Parent = track

-- Heat meter: fills with melee hits, ready at the white tick
local heatBox = Instance.new("Frame")
heatBox.Size = UDim2.fromOffset(250, 20)
heatBox.Position = UDim2.new(0.5, 0, 1, -172) -- clear of the spell cards
heatBox.AnchorPoint = Vector2.new(0.5, 1)
heatBox.BackgroundTransparency = 1
heatBox.Visible = false
heatBox.Parent = gui
local heatScale = Instance.new("UIScale"); heatScale.Parent = heatBox
local heatLabel = Instance.new("TextLabel")
heatLabel.Size = UDim2.fromOffset(46, 20)
heatLabel.BackgroundTransparency = 1
heatLabel.FontFace = Font.new(OSWALD, Enum.FontWeight.Bold)
heatLabel.TextSize = 15
heatLabel.TextXAlignment = Enum.TextXAlignment.Left
heatLabel.TextColor3 = HEAT_BLUE
heatLabel.TextStrokeTransparency = 0.4
heatLabel.Text = "HEAT"
heatLabel.Parent = heatBox
local heatTrack = Instance.new("Frame")
heatTrack.Size = UDim2.fromOffset(160, 7)
heatTrack.Position = UDim2.fromOffset(46, 7)
heatTrack.BackgroundColor3 = Color3.fromRGB(16, 13, 11)
heatTrack.BackgroundTransparency = 0.35
heatTrack.BorderSizePixel = 0
heatTrack.Parent = heatBox
local heatFill = Instance.new("Frame")
heatFill.Size = UDim2.fromScale(0, 1)
heatFill.BackgroundColor3 = HEAT_BLUE
heatFill.BorderSizePixel = 0
heatFill.Parent = heatTrack
local heatGrad = Instance.new("UIGradient")
heatGrad.Color = ColorSequence.new(Color3.fromRGB(150, 62, 30), Color3.fromRGB(224, 176, 96))
heatGrad.Parent = heatFill
local heatTick = Instance.new("Frame")
heatTick.Size = UDim2.fromOffset(2, 11)
heatTick.Position = UDim2.new(0.5, -1, 0, -2)
heatTick.BackgroundColor3 = Color3.fromRGB(240, 240, 240)
heatTick.BorderSizePixel = 0
heatTick.Parent = heatTrack
-- [T] ready: the same RE-style key cap as every other prompt (KeyCapUI)
local KeyCapUI = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("KeyCapUI"))
local heatHint = KeyCapUI.make(heatBox, Keybinds.keyName("HeatAction"), 20)
Keybinds.Changed:Connect(function() KeyCapUI.relabel(heatHint, Keybinds.keyName("HeatAction")) end)
heatHint.Position = UDim2.fromOffset(214, 0)
heatHint.Visible = false

-- Heat Action title, centre screen
local banner = Instance.new("TextLabel")
banner.AnchorPoint = Vector2.new(0.5, 0.5)
banner.Position = UDim2.new(0.5, 0, 1, -250)
banner.Size = UDim2.new(0.9, 0, 0, 36)
banner.BackgroundTransparency = 1
banner.FontFace = Font.new(OSWALD, Enum.FontWeight.Bold)
banner.TextSize = 28
banner.TextColor3 = Color3.fromRGB(232, 224, 210)
banner.TextStrokeColor3 = Color3.new(0, 0, 0)
banner.TextStrokeTransparency = 0.45
banner.TextTransparency = 1
banner.Text = ""
banner.Parent = gui
local bannerScale = Instance.new("UIScale"); bannerScale.Parent = banner
local bannerSub = Instance.new("TextLabel")
bannerSub.AnchorPoint = Vector2.new(0.5, 1)
bannerSub.Position = UDim2.new(0.5, 0, 0, 2)
bannerSub.Size = UDim2.new(1, 0, 0, 20)
bannerSub.BackgroundTransparency = 1
bannerSub.FontFace = Font.new(OSWALD, Enum.FontWeight.Medium)
bannerSub.TextSize = 16
bannerSub.TextColor3 = HEAT_BLUE
bannerSub.TextStrokeTransparency = 0.4
bannerSub.TextTransparency = 1
bannerSub.Text = "HEAT ACTION"
bannerSub.Parent = banner

local hudToken = 0
local function flash(text, color, frac)
	hudToken += 1
	local my = hudToken
	scale.Scale = math.clamp(camera.ViewportSize.Y / 1080, 0.6, 1.3)
	label.Text = text
	label.TextColor3 = color or Color3.fromRGB(232, 224, 210)
	label.TextTransparency = 0
	if frac then
		track.BackgroundTransparency = 0.4
		fill.BackgroundTransparency = 0
		fill.Size = UDim2.fromScale(math.clamp(frac, 0, 1), 1)
		fill.BackgroundColor3 = frac > 0.3 and Color3.fromRGB(232, 224, 210) or Color3.fromRGB(205, 52, 44)
	else
		track.BackgroundTransparency = 1
		fill.BackgroundTransparency = 1
	end
	task.delay(2.2, function()
		if my ~= hudToken then return end
		local ti = TweenInfo.new(0.5)
		TweenService:Create(label, ti, { TextTransparency = 1 }):Play()
		TweenService:Create(track, ti, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(fill, ti, { BackgroundTransparency = 1 }):Play()
	end)
end

---------------------------------------------------------------------------
-- Animation, movement and facing helpers
---------------------------------------------------------------------------
local tracks = {}
local function getTrack(key)
	if tracks[key] == nil then
		local id = LocalAnimations.get(CLIPS[key])
		if id then
			local a = Instance.new("Animation")
			a.AnimationId = id
			local t = animator:LoadAnimation(a)
			-- stances sit under the blows (Action); every blow is Action4
			t.Priority = STANCES[key] and Enum.AnimationPriority.Action or Enum.AnimationPriority.Action4
			t.Looped = LOOPED[key] == true
			tracks[key] = t
		else
			tracks[key] = false
		end
	end
	return tracks[key] or nil
end
task.spawn(function() -- load every clip before it is needed: the first swing used to start late
	task.wait(1.5)
	for key in pairs(CLIPS) do
		if not animator.Parent then return end
		pcall(getTrack, key)
		task.wait(0.05)
	end
end)

-- drive the body along the ground for a moment (step-in, dash, knockback);
-- the client owns its character, so this is where movement has to happen
local function drive(dir, speed, time)
	if not rootPart.Parent then return end
	local att = rootPart:FindFirstChild("MeleeDriveAtt")
	if not att then
		att = Instance.new("Attachment")
		att.Name = "MeleeDriveAtt"
		att.Parent = rootPart
	end
	local old = rootPart:FindFirstChild("MeleeDrive")
	if old then old:Destroy() end
	local lv = Instance.new("LinearVelocity")
	lv.Name = "MeleeDrive"
	lv.Attachment0 = att
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	lv.PrimaryTangentAxis = Vector3.xAxis
	lv.SecondaryTangentAxis = Vector3.zAxis
	lv.PlaneVelocity = Vector2.new(dir.X * speed, dir.Z * speed)
	lv.ForceLimitMode = Enum.ForceLimitMode.Magnitude
	lv.MaxForce = 60000
	lv.Parent = rootPart
	task.delay(time, function() if lv.Parent then lv:Destroy() end end)
end

-- RECameraController turns the body toward _G.MELEE_FACE_YAW while it's set
local faceToken = 0
local function face(dir, seconds)
	faceToken += 1
	local my = faceToken
	_G.MELEE_FACE_YAW = math.atan2(-dir.X, -dir.Z)
	task.delay(seconds, function()
		if my == faceToken then _G.MELEE_FACE_YAW = nil end
	end)
end

-- soft lock: the nearest anomaly (or deployed player) in front of the camera.
-- anomaliesOnly skips players; preferDown favours anomalies lying on the ground.
local function lockTarget(anomaliesOnly, preferDown)
	local look = camera.CFrame.LookVector
	local fwd = Vector3.new(look.X, 0, look.Z)
	if fwd.Magnitude < 0.01 then fwd = Vector3.new(rootPart.CFrame.LookVector.X, 0, rootPart.CFrame.LookVector.Z) end
	fwd = fwd.Unit
	local best, bestScore = nil, math.huge
	local function consider(m)
		local hum = m:FindFirstChildOfClass("Humanoid")
		local r = m:FindFirstChild("HumanoidRootPart")
		if not hum or not r or hum.Health <= 0 or m:GetAttribute("Downed") == true then return end
		local off = r.Position - rootPart.Position
		local flat = Vector3.new(off.X, 0, off.Z)
		local d = flat.Magnitude
		if d > LOCK_RANGE or math.abs(off.Y) > 6 then return end
		local dot = d > 0.5 and fwd:Dot(flat.Unit) or 1
		-- anything hugging you counts from the side too (not from straight behind)
		if dot < LOCK_DOT and not (d <= HUG_RANGE and dot > -0.5) then return end
		local score = d * (2 - dot) -- close and straight ahead first
		if preferDown and m:GetAttribute("AIState") == "Ragdoll" then score *= 0.5 end
		if score < bestScore then best, bestScore = m, score end
	end
	local enemies = workspace:FindFirstChild("Enemies")
	for _, m in ipairs(enemies and enemies:GetChildren() or {}) do
		if m:GetAttribute("AIState") ~= "Held" then consider(m) end
	end
	-- other survivors are only targets when the place runs PvP (PlaceConfig.PVP)
	if not anomaliesOnly and PVP_ON then
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= player and p.Character and p:GetAttribute("InGame") == true then consider(p.Character) end
		end
	end
	return best, fwd
end

local function towards(target, fwd)
	local r = target and target:FindFirstChild("HumanoidRootPart")
	if not r then return fwd, nil end
	local flat = Vector3.new(r.Position.X - rootPart.Position.X, 0, r.Position.Z - rootPart.Position.Z)
	if flat.Magnitude < 0.3 then return fwd, 0 end
	return flat.Unit, flat.Magnitude
end

-- MeleeServer publishes the best melee weapon as the MeleeWeapon attribute;
-- the inventory scan is only a fallback (entries don't carry isMelee, so the
-- old check read item.isMelee and always said no)
local function hasMelee()
	if player:GetAttribute("MeleeWeapon") ~= nil then return true end
	for _, item in pairs(_G.INVENTORY or {}) do
		if type(item) == "table" then
			if item.isMelee then return true end
			local data = ItemRegistry and ItemRegistry.get and ItemRegistry.get(item.id)
			if data and data.isMelee then return true end
		end
	end
	return false
end

-- "2h" (Fire Axe, Crowbar), "1h" (knife) or nil (fists)
local function weaponClass()
	local id = player:GetAttribute("MeleeWeapon")
	if id == nil then return nil end
	local data = ItemRegistry and ItemRegistry.get(id) -- (arms patch)
	return (TWO_HANDED[id] or (data and data.twoHanded)) and "2h" or "1h"
end

local stunnedUntil = 0
local function blocked()
	return _G.MENU_OPEN == true or _G.INVENTORY_OPEN == true
		or humanoid.Health <= 0
		or humanoid.SeatPart ~= nil or _G.MOUNTED_GUN ~= nil or _G.VEHICLE_BOARDING ~= nil -- no fists from a seat or behind the roof gun
		or (player:GetAttribute("InGame") ~= true and player:GetAttribute("InRing") ~= true)
		or character:GetAttribute("Downed") == true
		or character:GetAttribute("IsGrabbed") == true
		or player:GetAttribute("IsGrabbed") == true
		or _G.IS_GRABBED == true or _G.IS_KICKING == true
		or os.clock() < stunnedUntil
end

---------------------------------------------------------------------------
-- Attacks
---------------------------------------------------------------------------
local busyUntil, lastLight, meleeToken = 0, 0, 0
local comboStep, lastPunch, lightStep = 0, 0, 0
local currentTrack = nil
local pending, pendingAt = nil, 0   -- a buffered press
local counterUntil = 0              -- a successful parry opens the riposte
local lastAttackAt, lastArmed = 0, false -- drive the guard / weapon-ready stance
local sheathed = true
-- (Dec 11 2026) contact frames, the same as MeleeServer's KINDS hitAt (keep them in step): the hit-stop
-- is predicted on this frame (predictStrike, set up with the feedback below)
local HIT_AT = { light = 0.18, heavy = 0.45, push = 0.20, jab = 0.12, cross = 0.15, hook = 0.16, uppercut = 0.22,
	roundhouse = 0.30, counter = 0.20, stomp = 0.30 }
local FINISHERS = { uppercut = true, roundhouse = true, counter = true }
local HEAVY_HITS = { heavy = true, cross = true, hook = true, stomp = true }
local predictStrike = nil

local swingSound = Instance.new("Sound")
swingSound.Name = "MeleeSwing"
swingSound.Volume = 0.55
swingSound.Parent = rootPart
local function whoosh(kind)
	local list = (kind == "light" or kind == "heavy" or kind == "flash") and SWING_SFX.weapon or SWING_SFX.punch
	if list == SWING_SFX.weapon then
		local id = player:GetAttribute("MeleeWeapon")
		local data = id and ItemRegistry and ItemRegistry.get(id)
		if data and data.bladed then list = SWING_SFX.blade end
	end
	swingSound.SoundId = list[math.random(#list)]
	swingSound.PlaybackSpeed = (kind == "heavy" or kind == "uppercut") and 0.8 or (1.0 + math.random() * 0.2)
	swingSound.Volume = (kind == "jab") and 0.4 or 0.55
	swingSound.TimePosition = 0
	swingSound:Play()
end

-- the last of a blow is steered: the fist (or both palms) ends on the place it hits, not somewhere near it
local FISTS = { jab = 1, cross = 1, hook = 1, uppercut = 1, counter = 1, push = 2 }
local function guideFist(kind, target, my)
	local W = _G.BODY_WORK
	if not FISTS[kind] or not target or not W then return end
	task.delay(math.max(0.02, (HIT_AT[kind] or 0.15) - 0.07), function()
		if my ~= meleeToken or not target.Parent then return end
		local rh = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
		local lh = character:FindFirstChild("LeftHand") or character:FindFirstChild("Left Arm")
		local hit = MeleeFx.contact(rootPart, target, kind, 1)
		if not hit or not rh or not lh then return end
		local at = hit.position - hit.fwd * 0.15
		local o = { strike = true, look = hit.position }
		if FISTS[kind] == 2 then
			local side = rootPart.CFrame.RightVector * 0.38
			o.r, o.l = at + side, at - side
		else -- the hand that is already on its way
			local f = rootPart.CFrame.LookVector
			o[(rh.Position - rootPart.Position):Dot(f) >= (lh.Position - rootPart.Position):Dot(f) and "r" or "l"] = at
		end
		W[character] = o
		task.delay(0.14, function() if W[character] == o then W[character] = nil end end)
	end)
end

local function startAttack(kind, key, target, dir)
	face(dir, DURATION[kind])
	_G.IS_AIMING = false
	_G.IS_MELEE = true
	meleeToken += 1
	local my = meleeToken
	local t = getTrack(key)
	if not t and FALLBACK[key] then t = getTrack(FALLBACK[key]) end
	lastAttackAt = os.clock()
	lastArmed = (kind == "light" or kind == "heavy")
	if lastArmed then sheathed = false end
	if kind == "counter" then
		-- cut the parry short: the riposte comes straight out of it
		for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do
			if tr ~= t and tr.Priority == Enum.AnimationPriority.Action4 then tr:Stop(0.05) end
		end
	end
	if t then
		if currentTrack and currentTrack ~= t and currentTrack.IsPlaying then currentTrack:Stop(0.06) end
		t:Play(0.04)
		currentTrack = t
	end
	if kind ~= "push" and kind ~= "stomp" then whoosh(kind) end
	meleeRequest:FireServer(kind, target)
	if predictStrike then predictStrike(kind, target, my, (kind == "light" and lightStep % 2 == 0) and -1 or 1) end
	guideFist(kind, target, my)
	if _G.AddBreath then _G.AddBreath(MeleeFx.BREATH[kind] or 0.03) end
	task.delay(DURATION[kind], function()
		if my == meleeToken then _G.IS_MELEE = false end
	end)
end

-- carrying an anomaly: throw it the way the camera faces
local function throwHeld()
	if blocked() or os.clock() < busyUntil then return end
	busyUntil = os.clock() + 0.75
	local look = camera.CFrame.LookVector
	local dir = Vector3.new(look.X, 0, look.Z)
	if dir.Magnitude < 0.01 then dir = Vector3.new(rootPart.CFrame.LookVector.X, 0, rootPart.CFrame.LookVector.Z) end
	dir = dir.Unit
	face(dir, 0.75)
	meleeToken += 1
	local t = getTrack("throw")
	if t then t:Play(0.05); currentTrack = t end
	meleeRequest:FireServer("throw")
end

local function perform(kind)
	if player:GetAttribute("Holding") == true then throwHeld() return end
	if blocked() then return end
	local now = os.clock()
	if now < busyUntil then
		-- buffer it: lands the moment the current move allows, so mashing chains
		if busyUntil - now <= BUFFER then pending, pendingAt = kind, now end
		return
	end
	pending = nil
	local armed = hasMelee()
	if kind ~= "push" and now < counterUntil then
		-- straight after a parry: any attack is the riposte
		counterUntil = 0
		kind = "counter"
	elseif kind == "push" and ((now - lastPunch < COMBO_WINDOW and comboStep >= 2)
		or (now - lastLight < COMBO_WINDOW and lightStep >= 2)) then
		-- two hits into a string, [RMB] / [Z] finishes it with a roundhouse kick
		kind = "roundhouse"
		comboStep, lightStep = 0, 0
	end
	if not armed then
		if kind == "light" then kind = "punch" elseif kind == "heavy" then kind = "uppercut" end
	end
	-- something lying on the ground in front: stomp it
	if kind ~= "push" and kind ~= "counter" and kind ~= "roundhouse" then
		local down = lockTarget(true, true)
		if down and down:GetAttribute("AIState") == "Ragdoll" then kind = "stomp" end
	end
	if _G.MELEE_DEBUG then print("[Melee]", kind, player:GetAttribute("MeleeWeapon")) end
	if kind == "punch" then
		-- jab, cross, hook, UPPERCUT
		comboStep = (now - lastPunch < COMBO_WINDOW) and (comboStep % #PUNCHES) + 1 or 1
		lastPunch = now
		kind = PUNCHES[comboStep]
	elseif kind == "uppercut" then
		comboStep, lastPunch = 0, now -- a haymaker resets the string
	elseif kind == "light" then
		-- weapon: light, light, light, then the heavy finisher
		lightStep = (now - lastLight < COMBO_WINDOW) and lightStep + 1 or 1
		lastLight = now
		if lightStep >= 4 then kind, lightStep = "heavy", 0 end
	elseif kind == "heavy" then
		lightStep, lastLight = 0, now
	end
	-- arms get heavy: out of breath you are a little slower to the next one
	busyUntil = now + COOLDOWN[kind] * (1 + 0.16 * math.clamp(((_G.BREATH or 0) - 0.65) / 0.35, 0, 1))
	local key = kind
	local class = weaponClass()
	if kind == "light" then
		-- Fire Axe / Crowbar: both hands on the haft; the knife: one hand
		if lightStep % 2 == 1 then key = (class == "2h") and "lightA2" or "lightA" else key = (class == "2h") and "lightB2" or "lightB" end
	elseif kind == "heavy" and class == "1h" then
		key = "knifeHeavy"
	end
	local target, fwd
	if kind == "stomp" then target, fwd = lockTarget(true, true) else target, fwd = lockTarget() end
	local dir, dist = towards(target, fwd)
	-- lunge in so the blow visibly connects; with nothing locked, a short step
	if dist then
		local want = STRIKE_DIST[kind] or 3
		local hrp = target:FindFirstChild("HumanoidRootPart")
		local part = target:FindFirstChild(AT_HEAD[kind] and "Head" or "Torso") or target:FindFirstChild("UpperTorso")
		if part and hrp and ARM[kind] then
			want = math.max(want - 0.4, math.clamp((hrp.Position - part.Position):Dot(dir), -0.5, 2.4) + ARM[kind])
		end
		local gap = dist - want
		if gap > 0.25 then
			drive(dir, math.min(gap, LUNGE_MAX) / LUNGE_TIME, LUNGE_TIME)
		elseif gap < -0.45 and ARM[kind] then
			drive(-dir, math.min(-gap, 1.7) / 0.1, 0.1) -- too close to swing: half a step back first
		end
	elseif kind ~= "push" and kind ~= "stomp" then
		drive(dir, 7, 0.08)
	end
	startAttack(kind, key, target, dir)
end

local function fovPunchFlash()
	if _G.IS_ADS == true then return end
	local base = camera.FieldOfView
	TweenService:Create(camera, TweenInfo.new(0.1, Enum.EasingStyle.Quad), { FieldOfView = base + 9 }):Play()
	task.delay(0.22, function() TweenService:Create(camera, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { FieldOfView = base }):Play() end)
end
-- FLASH DRAW (the katana's ability; WeaponAbilityClient calls this and sends the direction to the server): coil up,
-- cross the ground in a fifth of a second with the cut already made, stand still with the blade out, and put it away.
_G.TLN_FlashDrawLocal = function(ab)
	if blocked() or os.clock() < busyUntil or player:GetAttribute("Holding") == true then return nil end
	local look = camera.CFrame.LookVector
	local dir = Vector3.new(look.X, 0, look.Z)
	if dir.Magnitude < 0.05 then return nil end
	dir = dir.Unit
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.RespectCanCollide = true
	local ignore = { character }
	for _, n in ipairs({ "Enemies", "Items", "DroppedBags", "Allies" }) do
		local f = workspace:FindFirstChild(n)
		if f then table.insert(ignore, f) end
	end
	rp.FilterDescendantsInstances = ignore
	local from, dist = rootPart.Position, tonumber(ab.reach) or 24
	local wall = workspace:Raycast(from, dir * (dist + 2), rp)
	if wall then dist = math.max(0, wall.Distance - 2.5) end
	for d = 3, dist, 2.5 do -- never off an edge
		if not workspace:Raycast(from + dir * d + Vector3.new(0, 2, 0), Vector3.new(0, -12, 0), rp) then dist = math.max(0, d - 3) break end
	end
	busyUntil = os.clock() + 1.35
	face(dir, 1.35)
	_G.IS_AIMING = false
	_G.IS_MELEE = true
	_G.MELEE_HOLDING = nil
	meleeToken += 1
	local my = meleeToken
	lastAttackAt, lastArmed, sheathed = os.clock(), true, false
	if currentTrack and currentTrack.IsPlaying then currentTrack:Stop(0.06) end
	local t = getTrack("lightA2") or getTrack("lightA")
	currentTrack = t
	if t then
		t:Play(0.08)
		t.TimePosition = 0.05
		t:AdjustSpeed(0.1)
	end
	if _G.AddBreath then _G.AddBreath(0.08) end
	task.delay(0.16, function()
		if my ~= meleeToken then return end
		whoosh("flash")
		if t then t:AdjustSpeed(1.4) end
		fovPunchFlash()
		if dist > 1 then
			drive(dir, dist / 0.2, 0.2)
			-- through the bodies, not into them
			local t0 = os.clock()
			local c
			c = RunService.Stepped:Connect(function()
				if os.clock() - t0 > 0.24 or not rootPart.Parent then c:Disconnect() return end
				for _, p in ipairs(character:GetChildren()) do if p:IsA("BasePart") then p.CanCollide = false end end
			end)
			task.delay(0.21, function() if rootPart.Parent then rootPart.AssemblyLinearVelocity = Vector3.new(0, math.min(0, rootPart.AssemblyLinearVelocity.Y), 0) end end)
		end
		local w = character:FindFirstChild("MeleeWeapon")
		local blade = w and w:FindFirstChild("Blade")
		if blade then
			local z = blade.Size
			local axis = (z.X >= z.Y and z.X >= z.Z) and Vector3.xAxis or ((z.Y >= z.Z) and Vector3.yAxis or Vector3.zAxis)
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
			a0.Position, a1.Position = axis * z:Dot(axis) * 0.48, -axis * z:Dot(axis) * 0.48
			a0.Parent, a1.Parent = blade, blade
			local tr = Instance.new("Trail")
			tr.Attachment0, tr.Attachment1 = a0, a1
			tr.Lifetime, tr.LightEmission, tr.LightInfluence, tr.FaceCamera = 0.24, 0, 1, false
			tr.Color = ColorSequence.new(Color3.fromRGB(214, 218, 224))
			tr.Transparency = NumberSequence.new(0.62, 1)
			tr.Parent = blade
			task.delay(0.26, function() tr.Enabled = false end)
			for _, o in ipairs({ a0, a1, tr }) do game:GetService("Debris"):AddItem(o, 0.7) end
		end
	end)
	task.delay(0.42, function() if my == meleeToken and t then t:AdjustSpeed(0) end end) -- standing still, the cut held out
	task.delay(0.92, function()
		if my ~= meleeToken then return end
		if t then t:AdjustSpeed(0.7) t:Stop(0.35) end
		local s = Instance.new("Sound") -- the blade going home
		s.SoundId, s.Volume, s.PlaybackSpeed, s.TimePosition = "rbxassetid://9113454109", 0.5, 1.5, 0.1
		s.Parent = rootPart
		s:Play()
		task.delay(0.3, function() s:Destroy() end)
	end)
	task.delay(1.02, function() if my == meleeToken and _G.TriggerCameraShake then _G.TriggerCameraShake(0.45, 0.2) end end)
	task.delay(1.3, function() if my == meleeToken then _G.IS_MELEE = false end end)
	return dir
end

-- shoulder charge
local winding, windTrack, zDown = false, nil, nil
local function stopWindup()
	if winding then _G.IS_MELEE = false end
	winding = false
	if windTrack then windTrack:Stop(0.1) end
end

local function charge()
	stopWindup()
	if blocked() or os.clock() < busyUntil then return end
	busyUntil = os.clock() + COOLDOWN.charge
	local target, fwd = lockTarget()
	local dir = towards(target, fwd)
	startAttack("charge", "charge", target, dir)
	drive(dir, DASH_SPEED, DASH_TIME)
	if _G.TriggerCameraShake then _G.TriggerCameraShake(0.4, 0.2) end
end

---------------------------------------------------------------------------
-- Grab and Heat Actions
---------------------------------------------------------------------------
local function grab()
	if player:GetAttribute("Holding") == true then throwHeld() return end
	if blocked() or os.clock() < busyUntil then return end
	local target, fwd = lockTarget(true)
	local st = target and target:GetAttribute("AIState")
	if not target or (st ~= "Stagger" and st ~= "GettingUp") then
		-- nothing to grab: [G] throws a grenade if you carry one (GrenadeClient)
		if (player:GetAttribute("Grenades") or 0) > 0 and _G.ThrowGrenade then
			_G.ThrowGrenade()
			return
		end
		if not target then flash("NOTHING TO GRAB") return end
		flash("STAGGER IT FIRST  -  PUSH, CROSS OR HEAVY", HEAT_BLUE)
		return
	end
	busyUntil = os.clock() + 0.4
	local dir, dist = towards(target, fwd)
	if dist and dist > 3.5 then drive(dir, math.min(dist - 3, STEP_MAX) / STEP_TIME, STEP_TIME) end
	face(dir, 0.4)
	meleeRequest:FireServer("grab", target)
end

local function showBanner(act)
	banner.Text = string.gsub(act, "_", " ")
	bannerScale.Scale = 1.12
	banner.TextTransparency = 0
	banner.TextStrokeTransparency = 0.45
	bannerSub.TextTransparency = 0
	TweenService:Create(bannerScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(1.1, function()
		local ti = TweenInfo.new(0.45)
		TweenService:Create(banner, ti, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		TweenService:Create(bannerSub, ti, { TextTransparency = 1 }):Play()
	end)
end

local function fovPunch(dur)
	if _G.IS_ADS == true then return end
	local base = camera.FieldOfView
	TweenService:Create(camera, TweenInfo.new(0.15, Enum.EasingStyle.Quad), { FieldOfView = base - 5 }):Play()
	task.delay(math.max(0.2, dur - 0.35), function()
		TweenService:Create(camera, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { FieldOfView = base }):Play()
	end)
end

local function runHeat(act, target, fwd)
	local dur = HEAT_DUR[act]
	busyUntil = os.clock() + dur
	local dir, dist = towards(target, fwd)
	if dist and dist > 3.5 and target then drive(dir, math.min(dist - 3, STEP_MAX) / STEP_TIME, STEP_TIME) end
	face(dir, dur)
	_G.IS_AIMING = false
	_G.IS_MELEE = true
	_G.HEAT_ACTION = true
	meleeToken += 1
	local my = meleeToken
	local function play(key, speed)
		if my ~= meleeToken then return end
		local t = getTrack(key)
		if t then
			t:Play(0.05)
			if speed then t:AdjustSpeed(speed) end
			currentTrack = t
		end
	end
	if act == "CURB_STOMP" then
		play("heatStomp")
	elseif act == "EXECUTION" then
		play("heavy", 0.75)
	elseif act == "FISTICUFFS" then
		play("jab")
		task.delay(0.40, function() play("cross") end)
		task.delay(0.88, function() play("uppercut") end)
	elseif act == "WALL_SLAM" then
		play("push")
	else
		play("throw")
	end
	meleeRequest:FireServer("heat", target, act)
	showBanner(act)
	fovPunch(dur)
	if _G.TriggerCameraShake then _G.TriggerCameraShake(0.25, 0.15) end
	task.delay(dur, function()
		if my == meleeToken then
			_G.HEAT_ACTION = nil
			if player:GetAttribute("Holding") ~= true then _G.IS_MELEE = false end
		end
	end)
end

local wallRay = RaycastParams.new()
wallRay.FilterType = Enum.RaycastFilterType.Exclude
local function heatAction()
	if blocked() or os.clock() < busyUntil then return end
	if (player:GetAttribute("Heat") or 0) < HEAT_COST then
		flash("NOT ENOUGH HEAT", HEAT_BLUE)
		return
	end
	if player:GetAttribute("Holding") == true then
		local ignore = { character }
		for _, n in ipairs({ "Enemies", "Items", "DroppedBags" }) do
			local f = workspace:FindFirstChild(n)
			if f then table.insert(ignore, f) end
		end
		wallRay.FilterDescendantsInstances = ignore
		local look = Vector3.new(rootPart.CFrame.LookVector.X, 0, rootPart.CFrame.LookVector.Z).Unit
		local hit = workspace:Raycast(rootPart.Position, look * 7, wallRay)
		local wall = hit and hit.Instance.Anchored and hit.Instance.CanCollide and hit.Instance.Transparency < 0.9
		runHeat(wall and "WALL_SLAM" or "HEAT_THROW", nil, look)
		return
	end
	local target, fwd = lockTarget(true, true)
	if not target then flash("NO TARGET", HEAT_BLUE) return end
	local st = target:GetAttribute("AIState")
	local act = "FISTICUFFS"
	if st == "Ragdoll" then
		act = "CURB_STOMP"
	elseif hasMelee() and (st == "Stagger" or st == "GettingUp") then
		act = "EXECUTION"
	end
	runHeat(act, target, fwd)
end

-- carrying (MeleeServer sets the Holding attribute): arms out, slower walk
local conns = {}
local holdTrack = nil
local function onHolding()
	local h = player:GetAttribute("Holding") == true
	_G.MELEE_HOLDING = h or nil
	if h then
		_G.IS_AIMING = false
		_G.IS_MELEE = true
		holdTrack = getTrack("hold")
		if holdTrack then holdTrack:Play(0.15) end
		flash(((player:GetAttribute("Heat") or 0) >= HEAT_COST) and Keybinds.fmt("[G] THROW     [T] HEAT ACTION") or Keybinds.fmt("[G] THROW"), HEAT_BLUE)
	else
		if holdTrack then holdTrack:Stop(0.15) end
		if not _G.HEAT_ACTION then _G.IS_MELEE = false end
	end
end
table.insert(conns, player:GetAttributeChangedSignal("Holding"):Connect(onHolding))

-- heat meter
local heatHideToken = 0
local function onHeat()
	local v = math.clamp(player:GetAttribute("Heat") or 0, 0, 100)
	heatScale.Scale = math.clamp(camera.ViewportSize.Y / 1080, 0.6, 1.3)
	TweenService:Create(heatFill, TweenInfo.new(0.15), { Size = UDim2.fromScale(v / 100, 1) }):Play()
	local ready = v >= HEAT_COST
	heatHint.Visible = ready
	heatLabel.TextColor3 = ready and Color3.fromRGB(232, 224, 210) or HEAT_BLUE
	heatHideToken += 1
	if v > 0 then
		heatBox.Visible = true
	else
		local my = heatHideToken
		task.delay(2, function() if my == heatHideToken then heatBox.Visible = false end end)
	end
end
table.insert(conns, player:GetAttributeChangedSignal("Heat"):Connect(onHeat))
onHeat()
if player:GetAttribute("Holding") == true then onHolding() end

---------------------------------------------------------------------------
-- Feedback
---------------------------------------------------------------------------
local function hitStop(strength)
	local t = currentTrack
	if t and t.IsPlaying then
		t:AdjustSpeed(0)
		task.delay(0.05 + 0.03 * strength, function() if t.IsPlaying then t:AdjustSpeed(1) end end)
	end
	if _G.AddCameraRecoil then
		_G.AddCameraRecoil(math.rad(0.5 + 0.5 * strength), (math.random() - 0.5) * math.rad(1.2 * strength))
	end
end

-- (Dec 11 2026) hit-stop ON the contact frame. It used to wait for MeleeServer's feedback, which comes
-- after the server's own wait for the blow plus a round trip, so online the freeze landed after the
-- swing had already gone through. Now a blow at a soft-locked target that is still in reach when the
-- clip reaches its contact frame (HIT_AT) freezes both bodies right then and jolts the target
-- (HitReactions); the server's feedback only adds the finisher flourish. A miss the server disagrees
-- with costs a 50 ms pause, nothing else.
local predictedAt = 0
local function freezeVictim(model, seconds)
	local hum = model:FindFirstChildOfClass("Humanoid")
	local an = hum and hum:FindFirstChildOfClass("Animator")
	if not an then return end
	for _, tr in ipairs(an:GetPlayingAnimationTracks()) do
		local sp = tr.Speed
		if sp ~= 0 then
			tr:AdjustSpeed(0)
			task.delay(seconds, function()
				if tr.IsPlaying and tr.Speed == 0 then tr:AdjustSpeed(sp) end
			end)
		end
	end
end
-- nothing soft-locked: a wall, a car or a door in the way stops the blow, and tells you what it is made of
local swingRay = RaycastParams.new()
swingRay.FilterType = Enum.RaycastFilterType.Exclude
local WALL_REACH = { light = 4.6, heavy = 5.0, roundhouse = 3.6 }
local function hitWorld(kind, my)
	if my ~= meleeToken or not rootPart.Parent or kind == "stomp" or kind == "push" then return end
	local ignore = { character }
	for _, n in ipairs({ "Enemies", "Allies", "Items", "DroppedBags" }) do
		local f = workspace:FindFirstChild(n)
		if f then table.insert(ignore, f) end
	end
	for _, p in ipairs(Players:GetPlayers()) do if p.Character then table.insert(ignore, p.Character) end end
	swingRay.FilterDescendantsInstances = ignore
	local armed = kind == "light" or kind == "heavy"
	local hit = workspace:Raycast(rootPart.Position + Vector3.new(0, 0.9, 0), rootPart.CFrame.LookVector * (WALL_REACH[kind] or 3.1), swingRay)
	if not hit or hit.Instance.Transparency > 0.8 or not hit.Instance.CanCollide then return end
	local power = (kind == "heavy" and 1.7) or (armed and 1.2) or (kind == "roundhouse" and 1.2) or 0.6
	ImpactFx.world(hit.Position, hit.Normal, hit.Instance, power, { noHole = true, noRicochet = true })
	hitStop(armed and 2 or 1)
	if _G.TriggerCameraShake then _G.TriggerCameraShake(armed and 0.36 or 0.16, 0.14) end
end
predictStrike = function(kind, target, my, side)
	local at = HIT_AT[kind]
	if not at then return end
	if typeof(target) ~= "Instance" then task.delay(at, hitWorld, kind, my) return end
	task.delay(at, function()
		if my ~= meleeToken or not target.Parent or not rootPart.Parent then return end
		local hum = target:FindFirstChildOfClass("Humanoid")
		local r = target:FindFirstChild("HumanoidRootPart")
		if not hum or hum.Health <= 0 or not r then return end
		if (r.Position - rootPart.Position).Magnitude > (REACH[kind] or 6) + 1.5 then return end
		local strength = FINISHERS[kind] and 2.6 or (HEAVY_HITS[kind] and 1.6 or 1)
		predictedAt = os.clock()
		hitStop(strength)
		freezeVictim(target, 0.04 + 0.02 * strength)
		local weapon = (kind == "light" or kind == "heavy") and player:GetAttribute("MeleeWeapon") or nil
		local c = MeleeFx.contact(rootPart, target, kind, side, weapon)
		if c then
			if FINISHERS[kind] then c.power = 2.1 end
			if _G.TLN_PredictImpact then _G.TLN_PredictImpact(c) end
			if _G.TLN_PredictHit then pcall(_G.TLN_PredictHit, c.hitPart, c.position, c.dir, c.power) end
		end
	end)
end

meleeFeedback.OnClientEvent:Connect(function(fb)
	if type(fb) ~= "table" then return end
	if fb.kind == "grab" then
		if not fb.ok then
			flash(fb.why == "heavy" and "TOO HEAVY TO LIFT" or (fb.why == "stagger" and "STAGGER IT FIRST" or "NOTHING TO GRAB"), Color3.fromRGB(205, 52, 44))
		end
		return
	elseif fb.kind == "heatDenied" then
		if currentTrack then currentTrack:Stop(0.1) end
		_G.HEAT_ACTION = nil
		if player:GetAttribute("Holding") ~= true then _G.IS_MELEE = false end
		busyUntil = os.clock() + 0.3
		flash("NO HEAT ACTION HERE", Color3.fromRGB(205, 52, 44))
		return
	elseif fb.kind == "collide" or fb.kind == "wallslam" then
		if _G.TriggerCameraShake then _G.TriggerCameraShake(0.35, 0.15) end
		if fb.kind == "wallslam" then flash("WALL SLAM", HEAT_BLUE) end
		return
	elseif fb.kind == "heat" then
		hitStop(2.4)
		if _G.TriggerCameraShake then _G.TriggerCameraShake(0.6, 0.25) end
		return
	end
	if (tonumber(fb.hits) or 0) > 0 then
		local predicted = os.clock() - predictedAt < 0.6 -- the freeze already played on the contact frame
		if fb.finisher then
			-- the end of a string: hold the frame, punch the camera in
			if not predicted then hitStop(2.6) end
			fovPunch(0.45)
			if _G.TriggerCameraShake then _G.TriggerCameraShake(0.45, 0.18) end
		elseif not predicted then
			hitStop((fb.kind == "heavy" or fb.kind == "charge" or fb.kind == "cross" or fb.kind == "hook") and 1.6 or 1)
		end
	end
	if not fb.item then return end
	if fb.broke then
		flash(string.upper(fb.name or "weapon") .. " BROKE", Color3.fromRGB(205, 52, 44), nil)
	else
		flash(string.upper(fb.name or "") .. ("   %d / %d"):format(fb.left or 0, fb.max or 0), nil, (fb.left or 0) / math.max(1, fb.max or 1))
	end
end)

-- another player's melee landed on us: slide back, short stun
if meleeImpact then
	meleeImpact.OnClientEvent:Connect(function(data)
		if type(data) ~= "table" then return end
		local dir = typeof(data.dir) == "Vector3" and Vector3.new(data.dir.X, 0, data.dir.Z) or Vector3.zero
		local speed = math.clamp(tonumber(data.speed) or 0, 0, 60)
		local time = math.clamp(tonumber(data.time) or 0.2, 0, 0.5)
		local stun = math.clamp(tonumber(data.stun) or 0, 0, 1.5)
		if stun > 0 then
			stunnedUntil = math.max(stunnedUntil, os.clock() + stun)
			stopWindup()
			zDown = nil
			if _G.CancelWeaponActions then _G.CancelWeaponActions() end
		end
		if speed > 0 and dir.Magnitude > 0.01 then drive(dir.Unit, speed, time) end
		if _G.AddCameraRecoil then _G.AddCameraRecoil(math.rad(1.5 + stun * 2), (math.random() - 0.5) * math.rad(4)) end
		if _G.TriggerCameraShake then _G.TriggerCameraShake(0.3 + stun * 0.4, 0.2) end
	end)
end

---------------------------------------------------------------------------
-- Input
---------------------------------------------------------------------------
local holdStart, lmbStart = nil, nil
-- left / right mouse fight only while no gun is out (a gun owns them)
local function mouseMelee()
	return _G.EQUIPPED_WEAPON_SLOT == nil and humanoid.SeatPart == nil and _G.MOUNTED_GUN == nil and _G.MENU_OPEN ~= true and _G.INVENTORY_OPEN ~= true and _G.WEAPON_WHEEL_OPEN ~= true
end
UserInputService.InputBegan:Connect(function(input, gp)
	if gp then return end
	local ut = input.UserInputType
	if (ut == Enum.UserInputType.MouseButton1 or ut == Enum.UserInputType.MouseButton2) and mouseMelee() then
		if player:GetAttribute("Holding") == true then throwHeld() return end
		if ut == Enum.UserInputType.MouseButton1 then
			lmbStart = os.clock()
		elseif _G.IS_SPRINTING == true and not blocked() and os.clock() >= busyUntil then
			charge() -- running start: straight into the shoulder charge
		else
			zDown = os.clock()
		end
		return
	end
	local k = input.KeyCode
	if Keybinds.is(input, "Melee") then
		if player:GetAttribute("Holding") == true then throwHeld() return end
		holdStart = os.clock()
	elseif Keybinds.is(input, "Punch") then
		perform("punch")
	elseif Keybinds.is(input, "Grab") then
		grab()
	elseif Keybinds.is(input, "HeatAction") then
		heatAction()
	elseif Keybinds.is(input, "Shove") then
		if player:GetAttribute("Holding") == true then throwHeld() return end
		if _G.IS_SPRINTING == true and not blocked() and os.clock() >= busyUntil then
			charge() -- running start: straight into the shoulder charge
		else
			zDown = os.clock()
		end
	end
end)
UserInputService.InputEnded:Connect(function(input)
	local k = input.KeyCode
	local ut = input.UserInputType
	if ut == Enum.UserInputType.MouseButton1 and lmbStart then
		local held = os.clock() - lmbStart
		lmbStart = nil
		perform(held >= HEAVY_HOLD and "heavy" or "light")
	elseif Keybinds.is(input, "Melee") and holdStart then
		local held = os.clock() - holdStart
		holdStart = nil
		perform(held >= HEAVY_HOLD and "heavy" or "light")
	elseif (Keybinds.is(input, "Shove") or ut == Enum.UserInputType.MouseButton2) and zDown then
		local held = os.clock() - zDown
		zDown = nil
		if winding then
			charge()
		elseif held < CHARGE_HOLD then
			perform("push")
		end
	end
end)
RunService.Heartbeat:Connect(function()
	if holdStart and os.clock() - holdStart >= HEAVY_AUTO then
		holdStart = nil
		perform("heavy")
	end
	if lmbStart and os.clock() - lmbStart >= HEAVY_AUTO then
		lmbStart = nil
		perform("heavy")
	end
	-- a buffered press fires as soon as the current move allows
	if pending and os.clock() >= busyUntil then
		local k = pending
		pending = nil
		if os.clock() - pendingAt < 0.6 then perform(k) end
	end
	if zDown then
		local held = os.clock() - zDown
		if not winding and held >= CHARGE_HOLD then
			if blocked() or os.clock() < busyUntil then
				zDown = nil
			else
				winding = true
				_G.IS_AIMING = false
				_G.IS_MELEE = true -- no shooting while coiled
				windTrack = getTrack("windup")
				if windTrack then windTrack:Play(0.1) end
			end
		elseif winding and held >= CHARGE_AUTO then
			zDown = nil
			charge()
		end
	end
end)

---------------------------------------------------------------------------
-- Guard / weapon ready between blows, and the parry riposte
---------------------------------------------------------------------------
-- For STANCE_HOLD after the last blow you keep your fists up (Fight Stance)
-- or the weapon at the ready (Melee 1H / 2H Ready); the legs keep walking.
-- A gun, a sprint, a crouch or carrying something drops it, and the melee
-- weapon (MeleeServer keeps it in the hand meanwhile) is put away.
-- (Dec 11 2026) the weapon wheel (WeaponWheel) draws a melee weapon like a gun: MeleeServer keeps it
-- in the hand (player attribute MeleeDrawn) and swings it, and the ready stance holds while it's out.
-- id = a melee item id, or "Fists" for bare hands. Any gun is holstered first.
_G.DrawMelee = function(id)
	if blocked() then return false end
	if _G.EQUIPPED_WEAPON_SLOT ~= nil and _G.UnequipWeapon then _G.UnequipWeapon() end
	meleeRequest:FireServer("draw", nil, id)
	sheathed = id == "Fists"
	lastArmed = id ~= "Fists"
	lastAttackAt = os.clock()
	return true
end

local stanceKey, stanceTrack = nil, nil
local function wantStance()
	local d = player:GetAttribute("MeleeDrawn")
	local drawnWeapon = d ~= nil and d ~= "Fists"
	if not drawnWeapon and os.clock() - lastAttackAt > STANCE_HOLD then return nil end
	if _G.EQUIPPED_WEAPON_SLOT ~= nil or _G.IS_SPRINTING == true or _G.IS_CROUCHING == true then return nil end
	if player:GetAttribute("Holding") == true or humanoid.Sit or blocked() then return nil end
	if lastArmed or drawnWeapon then
		local c = weaponClass()
		if c == "2h" then return "ready2" elseif c == "1h" then return "ready1" end
	end
	return "stance"
end
table.insert(conns, RunService.Heartbeat:Connect(function()
	local want = wantStance()
	if want ~= stanceKey then
		if stanceTrack and stanceTrack.IsPlaying then stanceTrack:Stop(0.25) end
		stanceKey, stanceTrack = want, nil
		if want then
			stanceTrack = getTrack(want)
			if stanceTrack then stanceTrack:Play(0.2) end
		end
	end
	-- a gun coming out puts the melee weapon away; a sprint only does so when it wasn't drawn on purpose
	local drawnNow = player:GetAttribute("MeleeDrawn")
	if (not sheathed or drawnNow ~= nil) and humanoid.SeatPart ~= nil then -- (Dec 22) sitting down puts the blade away
		sheathed = true
		if character:FindFirstChild("MeleeWeapon") or drawnNow ~= nil then meleeRequest:FireServer("sheathe") end
	end
	if not sheathed and (_G.EQUIPPED_WEAPON_SLOT ~= nil or (_G.IS_SPRINTING == true and drawnNow == nil)) then
		sheathed = true
		if character:FindFirstChild("MeleeWeapon") or drawnNow ~= nil then meleeRequest:FireServer("sheathe") end
	end
end))

local parrySuccess = hg.Remotes:WaitForChild("ParrySuccess", 10)
if parrySuccess then
	table.insert(conns, parrySuccess.OnClientEvent:Connect(function()
		counterUntil = os.clock() + COUNTER_WINDOW
		busyUntil = math.min(busyUntil, os.clock())
		flash(mouseMelee() and "[LMB]  COUNTER" or Keybinds.fmt("[X]  COUNTER"), HEAT_BLUE)
	end))
end

character.AncestryChanged:Connect(function()
	if not character.Parent then
		_G.IS_MELEE = false
		_G.MELEE_FACE_YAW = nil
		_G.MELEE_HOLDING = nil
		_G.HEAT_ACTION = nil
		for _, c in ipairs(conns) do c:Disconnect() end
		gui:Destroy()
	end
end)

-- (real weapons 9) Dec 24 2026
