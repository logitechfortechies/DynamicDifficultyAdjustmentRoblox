local Players              = game:GetService("Players")
local Keybinds = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Keybinds")) -- Settings > CONTROLS
local RunService           = game:GetService("RunService")
local UserInputService     = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local StarterGui           = game:GetService("StarterGui")
-- (Dec 23 2026) speeds that build up and bleed off, wide turns at a run, planted feet: see MoveCore
local MoveCore             = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("MoveCore"))

local Cine = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Cine")) -- scenes and zoom (Dec 24 2026)
local player    = Players.LocalPlayer
local camera    = workspace.CurrentCamera
local character = player.Character or player.CharacterAdded:Wait()
local humanoid  = character:WaitForChild("Humanoid", 10)
local rootPart  = character:WaitForChild("HumanoidRootPart", 10)

local rootAttachment = rootPart:FindFirstChild("RECameraRootAttachment") or Instance.new("Attachment")
rootAttachment.Name = "RECameraRootAttachment"
rootAttachment.Parent = rootPart

local bodyOrientation = rootPart:FindFirstChild("RECameraBodyOrientation") or Instance.new("AlignOrientation")
bodyOrientation.Name = "RECameraBodyOrientation"
bodyOrientation.Mode = Enum.OrientationAlignmentMode.OneAttachment
bodyOrientation.Attachment0 = rootAttachment
bodyOrientation.RigidityEnabled = false
bodyOrientation.Responsiveness = 35
bodyOrientation.MaxTorque = 50000
bodyOrientation.Enabled = false
bodyOrientation.Parent = rootPart

camera.CameraType              = Enum.CameraType.Scriptable
-- MouseBehavior is now managed by applyMouseMode() below
humanoid.AutoRotate            = false
humanoid.WalkSpeed             = 13

local isCursorUnlocked = false
local isRightMouseCamera = false

local function applyMouseMode()
    if _G.INVENTORY_OPEN == true or _G.FORCE_MOUSE_DEFAULT == true then
        UserInputService.MouseBehavior = Enum.MouseBehavior.Default
        _G.CURSOR_UNLOCKED = true
        return
    end

    if isCursorUnlocked then
        if _G.IS_AIMING == true or isRightMouseCamera then
            UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
            _G.CURSOR_UNLOCKED = false
        else
            UserInputService.MouseBehavior = Enum.MouseBehavior.Default
            _G.CURSOR_UNLOCKED = true
        end
        return
    end

    UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
    _G.CURSOR_UNLOCKED = false
end

-- Exposed so other scripts (MainMenuController, etc.) can hand mouse control
-- back to the camera instead of leaving MouseBehavior wherever they set it.
_G.ApplyMouseMode = applyMouseMode

applyMouseMode()

local function toggleCursorLock()
    isCursorUnlocked = not isCursorUnlocked
    if not isCursorUnlocked then
        isRightMouseCamera = false
    end
    applyMouseMode()
end

-- Ctrl (Keybinds "FreeCursor", Alt as a spare) frees / locks the cursor. Roblox's own Shift Lock is OFF
-- since Nov 30 2026 (StarterPlayer.EnableMouseLockOption = false). It used to be rebound to Alt by
-- writing the PlayerModule's BoundKeys, but that re-binds its "MouseLockSwitchAction" (priority 2000)
-- even with Shift Lock off, and that action swallowed the key before ours ran: the cursor stayed
-- locked. So the PlayerModule is left alone, its action is dropped, and ours binds above it.
local mouseLockCtl, mouseLockConn -- unused while Shift Lock is off (kept for the Died cleanup)
local function onToggleAlt(_, state)
    if state ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Pass end
    toggleCursorLock()
    return Enum.ContextActionResult.Sink
end
local function bindToggleAlt()
    ContextActionService:UnbindAction("MouseLockSwitchAction")
    ContextActionService:UnbindAction("ToggleAlt")
    ContextActionService:BindActionAtPriority("ToggleAlt", onToggleAlt, false, Enum.ContextActionPriority.High.Value,
        table.unpack(Keybinds.keys("FreeCursor")))
end
bindToggleAlt()
Keybinds.Changed:Connect(bindToggleAlt)

local function setChatEnabled()
    -- Chat is available in the ward (Survival mode); hidden everywhere else.
    local inWard = player:GetAttribute("Mode") == "Survival"
    pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, inWard) end)
end

local function killUI()
    pcall(function() StarterGui:SetCore("TopbarEnabled", false) end)
    pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false) end)
    setChatEnabled()
    pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false) end)
    pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.EmotesMenu, false) end)
    pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false) end) -- the RE health display only
end
killUI(); task.delay(0.5, killUI); task.delay(1.5, killUI)

-- Re-apply whenever the player moves between the lobby and the ward, so chat
-- comes back on deploy and hides again on return (same character, no respawn).
player:GetAttributeChangedSignal("Mode"):Connect(setChatEnabled)

local CFG = {
    Sensitivity   = 0.0035,
    PitchMin      = math.rad(-35),
    PitchMax      = math.rad(60),

    ShoulderX     = 1.6,
    HeightY       = 1.3,   
    PullbackZ     = 5.4,
    AimShoulderX  = 1.1,
    AimPullbackZ  = 3.0,

    BobSpeedY     = 7,     BobAmountY    = 0.055,
    BobSpeedX     = 3.5,   BobAmountX    = 0.025,
                           BobRollAmount = 0.008,

    SwayMaxRoll   = math.rad(2.2),
    SwaySmoothing = 5,
    SwayFactor    = 0.0015,
    IdleBreath    = 0.003,

    CrouchHeight  = -0.8,  CrouchSpeed   = 8,   CrouchWalk    = 6,
    WalkSpeed     = 13,    SprintSpeed   = 19,

    CamRadius     = 0.3,   CamPad        = 0.15,
}

-- Start looking the way the character spawned facing (yaw 0 would always
-- point the camera south, often straight at the player's face).
local spawnLook    = rootPart.CFrame.LookVector
local yaw, pitch   = math.atan2(-spawnLook.X, -spawnLook.Z), 0
local bodyYaw      = yaw
local bobTime      = 0
local swayAccum    = 0
local swayRoll     = 0
local isCrouching  = false
-- (Dec 26 2026) three stances: standing, crouched (on a knee), lying down. Module Stance has the numbers, StanceClient the legs, BodyMotion the rest
local Stance       = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Stance"))
local stance, eyeOffset, eyeAhead = 0, 0, 0.0
local downAt = nil                      -- from the feet to the belly: over the knee
local standNext = false                 -- on the way from the belly to the feet
_G.STANCE, _G.STANCE_LOCK = 0, 0
local isSprinting  = false
local heatLean     = 0
local sprintHeld   = false -- the key is down: running starts again by itself after a shot
local crouchOffset = 0
local recoilPitch  = 0
local recoilYaw    = 0
local recoilRoll   = 0
local recoilBack   = 0
local recoilPitchVel = 0
local recoilYawVel = 0
local recoilRollVel = 0
local recoilBackVel = 0
local adsAlpha     = 0
local adsT, eyeT   = 0, 0 -- 0..1 in the time this weapon takes (WeaponFeel)
local NO_FEEL      = { ads = 0.24, out = 0.18, walk = 0.62, carry = 1 }
local function easeInOut(x) return x * x * (3 - 2 * x) end
-- ADS (WeaponController: _G.IS_ADS, _G.ADS_ZOOM) zooms the field of view; we
-- only touch FieldOfView while zoomed so cutscenes / inspect can use it too
local baseFov      = camera.FieldOfView
local fovOwned     = false
local pitchMinNow  = CFG.PitchMin -- vehicles let you look further down (vehicle camera below)
local lastMouseLook = 0
local move         = MoveCore.new()
_G.AddBreath = function(x) move.breath = math.clamp(move.breath + x, 0, 1) end -- blows cost breath too (MeleeController)
local runPull, lagPos, dipPos, dipVel = 0, Vector3.zero, 0, 0
local bobWeight    = 0
local shakes       = {}            -- { mag, start, length }
local JUMP_HEIGHT  = 5.4           -- was 7.2 (one and a half times your own height)
humanoid.JumpHeight = JUMP_HEIGHT

-- (Dec 23 2026) a real shake: the camera is knocked about on all axes by smooth noise that dies away.
-- It used to be one 0.1-stud drop. Several shakes at once add up (to a limit).
_G.TriggerCameraShake = function(mag, dur)
	if _G.TLN_SETTINGS and _G.TLN_SETTINGS.CameraShake == false then return end -- Settings: camera shake off
	table.insert(shakes, { math.clamp(tonumber(mag) or 0.3, 0, 2), os.clock(), math.max(0.12, (tonumber(dur) or 0.2) * 1.5) })
	if #shakes > 6 then table.remove(shakes, 1) end
end
local function shakeNow(now)
	local a = 0
	for i = #shakes, 1, -1 do
		local s = shakes[i]
		local t = (now - s[2]) / s[3]
		if t >= 1 then table.remove(shakes, i) else a += s[1] * (1 - t) * (1 - t) end
	end
	a = math.min(a, 1.6)
	if a < 0.004 then return CFrame.identity end
	local t = now * 13
	local k = math.rad(1.7) * a
	return CFrame.new(math.noise(t, 1.3) * 0.10 * a, math.noise(t, 7.1) * 0.12 * a, 0)
		* CFrame.Angles(math.noise(t, 13.7) * k, math.noise(t, 21.9) * k, math.noise(t, 33.3) * k * 0.8)
end

-- Recoil: only RECOIL_KEEP of each kick moves your aim for good (the muzzle
-- climbs if you keep firing); the rest is a snap that springs back by itself
-- in ~0.3s, like RE. Before, the whole kick was permanent, so a few pistol
-- shots or an M4 burst left the camera pointing at the sky.
local RECOIL_KEEP   = 0.2
local RECOIL_SPRING = 34 -- peak of the spring below is kick / 34 per rad/s
_G.AddCameraRecoil = function(pitchKick, yawKick, rollKick, backKick)
    local kick = pitchKick or math.rad(0.4)
    pitch = math.clamp(pitch + kick * RECOIL_KEEP, CFG.PitchMin, CFG.PitchMax)
    recoilPitchVel += kick * (1 - RECOIL_KEEP) * RECOIL_SPRING
    recoilYawVel += (yawKick or 0)
    recoilRollVel += (rollKick or 0)
    recoilBackVel += (backKick or 0)
end
_G.FearLevel = 0
_G.IS_SPRINTING = false
_G.MOVE_SPEEDS = _G.MOVE_SPEEDS or {
    Walk = CFG.WalkSpeed,
    Sprint = CFG.SprintSpeed,
    Crouch = CFG.CrouchWalk,
    AnimWalkBase = CFG.WalkSpeed,
    AnimSprintBase = CFG.SprintSpeed,
    AnimCrouchBase = CFG.CrouchWalk,
}

local function syncMovementSpeeds()
    local speeds = _G.MOVE_SPEEDS or {}
    CFG.WalkSpeed = speeds.Walk or CFG.WalkSpeed
    CFG.SprintSpeed = speeds.Sprint or CFG.SprintSpeed
    CFG.CrouchWalk = speeds.Crouch or CFG.CrouchWalk
end

-- the three gears, and what holds you back right now. MoveCore does the rest.
local function applyCurrentMoveSpeed()
    if character:GetAttribute("Downed") == true or _G.MELEE_HOLDING == true or _G.SPRINT_BLOCKED or _G.HAND_LOCK == true or _G.HAND_SLOW ~= nil or _G.GUN_SLOW ~= nil then
        isSprinting = false
    end
end
local function moveGears()
    syncMovementSpeeds()
    -- Downed players can only crawl (DownedService / DownedClient).
    if character:GetAttribute("Downed") == true then return 2, 2, 2, 1 end
    local limit = 1
    if _G.IS_ADS == true and not isCrouching then limit *= math.min(1, (_G.GUN_FEEL or NO_FEEL).walk * (tonumber(_G.WEAPON_ADSWALK) or 1)) end -- (real weapons) some sights and the PM-9 let you walk
    if _G.GUN_FEEL and _G.EQUIPPED_WEAPON_SLOT ~= nil then limit *= _G.GUN_FEEL.carry end -- what you carry in your hands weighs something
    if _G.MELEE_HOLDING == true then limit *= 0.6 end              -- carrying an anomaly
    if _G.HAND_SLOW then limit *= _G.HAND_SLOW end                 -- dressing a wound on the move
    if _G.GUN_SLOW then limit *= _G.GUN_SLOW end                   -- a very heavy gun (minigun)
    local up = math.clamp(tonumber(_G.SPEED_BOOST) or 1, 0.5, 1.4)
    if up < 1 then limit *= up up = 1 end             -- WAR: heavy gear, a ration
    if _G.LEG_HURT then limit *= _G.LEG_HURT end                   -- a broken leg (BodyHud)
    if _G.IS_INJURED == true then limit *= 0.9 end                 -- limping
    if stance == 2 and _G.IS_ADS == true then limit *= 0.5 end
    if os.clock() < (_G.STANCE_LOCK or 0) then limit *= 0.12 end    -- getting down or up
    return CFG.WalkSpeed * up, CFG.SprintSpeed * up, stance == 2 and Stance.SPEED[2] or CFG.CrouchWalk, limit
end

-- landing: you lose some of your run, the camera dips, and you can't bounce straight up again
local airSince, fallSpeed = nil, 0
humanoid.StateChanged:Connect(function(_, new)
    if new == Enum.HumanoidStateType.Freefall or new == Enum.HumanoidStateType.Jumping then
        airSince = airSince or os.clock()
    elseif new == Enum.HumanoidStateType.Landed or new == Enum.HumanoidStateType.Running then
        if airSince then
            local air = os.clock() - airSince
            airSince = nil
            MoveCore.land(move, os.clock(), air, fallSpeed)
            if air > 0.2 then dipVel -= math.clamp(fallSpeed * 0.055, 0.6, 5) end
            if air > 0.3 and not _G.IS_VAULTING then
                humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
                task.delay(0.35, function()
                    if humanoid.Parent and not _G.IS_VAULTING then humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true) end
                end)
            end
            fallSpeed = 0
        end
    end
end)

-- lying down ------------------------------------------------------------------
-- (Dec 26 2026) aiming: [Q] and [E] take head and gun out to the left or right, round a corner. Everybody sees it (StanceClient, BodyMotion), and the
-- rounds leave from there (AimLine). Both keys mean something else as soon as you stop aiming.
local lean, PPS, promptsOff = 0, game:GetService("ProximityPromptService"), false
_G.LEAN, _G.LEAN_KEY = 0, 0
local leanParams = RaycastParams.new()
leanParams.FilterType, leanParams.RespectCanCollide = Enum.RaycastFilterType.Exclude, true
local function leanStep(dt, inSeat)
	local aims = _G.IS_ADS == true and not inSeat and _G.MOUNTED_GUN == nil
	if aims and not promptsOff and PPS.Enabled then promptsOff, PPS.Enabled = true, false -- [E] picks nothing up now
	elseif not aims and promptsOff then promptsOff, PPS.Enabled = false, true end
	local want = 0
	if aims and stance < 2 and UserInputService:GetFocusedTextBox() == nil and _G.MENU_OPEN ~= true then
		want = (UserInputService:IsKeyDown(Enum.KeyCode.E) and 1 or 0) - (UserInputService:IsKeyDown(Enum.KeyCode.Q) and 1 or 0)
	end
	local room = 1
	if want ~= 0 then -- not into a wall
		leanParams.FilterDescendantsInstances = { character }
		local from = rootPart.Position + Vector3.new(0, 1.4 + eyeOffset, 0)
		local dir = CFrame.Angles(0, yaw, 0):VectorToWorldSpace(Vector3.new(want, 0, 0))
		local hit = workspace:Spherecast(from, 0.3, dir * (Stance.LEAN + 0.35), leanParams)
		if hit then room = math.clamp((hit.Distance - 0.35) / Stance.LEAN, 0, 1) end
	end
	lean += (want * room - lean) * math.min(1, dt * 9)
	if want == 0 and math.abs(lean) < 0.004 then lean = 0 end
	_G.LEAN, _G.LEAN_KEY = lean, room > 0.3 and want or 0
end
local lookHold = nil
local function bareHands()
	local d = player:GetAttribute("MeleeDrawn")
	return _G.EQUIPPED_WEAPON_SLOT == nil and _G.ITEM_HELD == nil and _G.MOUNTED_GUN == nil and _G.GLASS_ZOOM == nil and (d == nil or d == "Fists") and player:GetAttribute("Holding") ~= true and not humanoid.SeatPart
end
local lowParams = RaycastParams.new()
lowParams.FilterType, lowParams.RespectCanCollide = Enum.RaycastFilterType.Exclude, true
local lowOverlap = OverlapParams.new()
lowOverlap.FilterType, lowOverlap.RespectCanCollide, lowOverlap.MaxParts = Enum.RaycastFilterType.Exclude, true, 1
local lowAt = 0
local function lowIgnore()
	if os.clock() < lowAt then return end
	lowAt = os.clock() + 0.5
	local ig = { character }
	for _, n in ipairs({ "Enemies", "Allies", "Neutrals", "Items", "DroppedBags" }) do ig[#ig + 1] = workspace:FindFirstChild(n) end
	for _, p in ipairs(Players:GetPlayers()) do if p ~= player and p.Character then ig[#ig + 1] = p.Character end end
	lowParams.FilterDescendantsInstances, lowOverlap.FilterDescendantsInstances = ig, ig
end
local BODY = Vector3.new(1.5, 0.5, 5.0) -- somebody flat on the ground, a little over it: kerbs and rubble are crawled over
local function lowBox(y) -- where that body would be, looking that way
	local up = rootPart.Size.Y * 0.5 + humanoid.HipHeight - 1.15
	return CFrame.new(rootPart.Position) * CFrame.Angles(0, y, 0) * CFrame.new(0, -up, 0.7)
end
local function roomToLie()
	lowIgnore()
	if #workspace:GetPartBoundsInBox(lowBox(bodyYaw), BODY, lowOverlap) > 0 then return false end
	local feet = rootPart.Position.Y - rootPart.Size.Y * 0.5 - humanoid.HipHeight
	for _, z in ipairs({ -1.4, 2.8 }) do -- ground under the chest and under the feet
		local p = CFrame.new(rootPart.Position) * CFrame.Angles(0, bodyYaw, 0) * Vector3.new(0, 0, z)
		local hit = workspace:Raycast(Vector3.new(p.X, feet + 2, p.Z), Vector3.new(0, -4, 0), lowParams)
		if not hit or math.abs(hit.Position.Y - feet) > 1.5 then return false end
	end
	return true
end
local function noRoom()
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if not pg or pg:FindFirstChild("NoRoom") then return end
	local g = Instance.new("ScreenGui") g.Name, g.ResetOnSpawn, g.DisplayOrder = "NoRoom", false, 20
	local t = Instance.new("TextLabel")
	t.AnchorPoint, t.Position, t.Size, t.BackgroundTransparency = Vector2.new(0.5, 1), UDim2.fromScale(0.5, 0.84), UDim2.fromOffset(420, 26), 1
	t.FontFace, t.TextSize, t.TextColor3, t.TextStrokeTransparency = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Medium), 18, Color3.fromRGB(232, 224, 210), 0.5
	t.Text, t.Parent, g.Parent = "NO ROOM TO LIE DOWN HERE", g, pg
	game:GetService("TweenService"):Create(t, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.9), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	game:GetService("Debris"):AddItem(g, 1.5)
end
local function setStance(n, thrown) -- thrown: a seat, a fall, a grab: out of it at once
	if n == stance then return true end
	local now = os.clock()
	if not thrown then
		if now < (_G.STANCE_LOCK or 0) or humanoid.Health <= 0 or humanoid.SeatPart or _G.IS_VAULTING == true or _G.HAND_LOCK == true or _G.IS_KICKING == true then return false end
		if n == 2 then
			if airSince or not roomToLie() then noRoom() return false end
		end
	end
	local was = stance
	stance = n
	isCrouching = n > 0
	isSprinting = false
	_G.STANCE, _G.IS_CROUCHING = n, isCrouching
	if (n == 2 or was == 2) and not thrown then
		local t = n == 2 and Stance.DOWN or Stance.UP
		_G.STANCE_LOCK = now + t
		if _G.HANDS_WAIT then _G.HANDS_WAIT(t * 0.92) end -- the hands are on the ground: no shooting, no aiming
		if _G.IS_AIMING == true and _G.IS_RELOADING ~= true and _G.CancelWeaponActions then _G.CancelWeaponActions() end
	elseif thrown then
		_G.STANCE_LOCK = 0
		standNext = false
	end
	if n == 0 then humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true) end
	return true
end
_G.StandUp = function() if stance == 1 then setStance(0) end end -- MeleeController
local function stanceStep(now, inSeat)
	if stance > 0 and humanoid:GetStateEnabled(Enum.HumanoidStateType.Jumping) then humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false) end
	if stance > 0 and (inSeat or _G.MENU_OPEN == true or _G.IS_VAULTING == true or character:GetAttribute("Downed") == true or character:GetAttribute("IsGrabbed") == true or _G.IS_GRABBED == true
		or humanoid.Health <= 0 or (airSince and now - airSince > (stance == 2 and 0.5 or 0.32)) or stance == 2 and _G.IS_KICKING == true) then
		setStance(0, true)
	end
	if downAt and now >= downAt then
		downAt = nil
		if stance == 1 then setStance(2) end
	end
	if standNext and stance == 1 and now >= (_G.STANCE_LOCK or 0) then standNext = false setStance(0) end
end
-- crawling: a wall stops the head or the feet, not only the middle of the body
local function crawlFree(dx, dz)
	if dx * dx + dz * dz < 0.01 then return true end
	lowIgnore()
	return workspace:Blockcast(lowBox(bodyYaw), BODY, Vector3.new(dx, 0, dz).Unit * 0.45, lowParams) == nil
end

UserInputService.InputChanged:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseMovement then
        if _G.WEAPON_WHEEL_OPEN == true then return end -- picking on the weapon wheel (WeaponWheel): the view holds still
        if isCursorUnlocked and not isRightMouseCamera and _G.IS_AIMING ~= true then return end
        -- slower turning while zoomed in, so the sight doesn't fly off the target
        local adsSens = (_G.IS_ADS == true) and (1 / math.max(1, _G.ADS_ZOOM or 1)) ^ 0.7 or 1
        if _G.GLASS_ZOOM then adsSens = (1 / _G.GLASS_ZOOM) ^ 0.85 end -- field glasses
        yaw       = yaw - inp.Delta.X * CFG.Sensitivity * adsSens * (_G.TLN_SETTINGS and _G.TLN_SETTINGS.Sensitivity or 1)
        pitch     = math.clamp(pitch - inp.Delta.Y * CFG.Sensitivity * adsSens * (_G.TLN_SETTINGS and _G.TLN_SETTINGS.Sensitivity or 1) * ((_G.TLN_SETTINGS and _G.TLN_SETTINGS.InvertY) and -1 or 1), pitchMinNow, CFG.PitchMax)
        swayAccum = swayAccum + inp.Delta.X
        lastMouseLook = os.clock()
    end
end)

UserInputService.InputBegan:Connect(function(inp, gp)
    if inp.UserInputType == Enum.UserInputType.MouseButton2 and not isCursorUnlocked and not gp and bareHands() then
        lookHold = true -- the body goes round with the view
        return
    end
    if inp.UserInputType == Enum.UserInputType.MouseButton2 and isCursorUnlocked then
        isRightMouseCamera = true
        applyMouseMode()
        return
    end

    -- the jump key gets you up (the default jump action has it already: "game processed")
    if (inp.KeyCode == Enum.KeyCode.Space or inp.KeyCode == Enum.KeyCode.ButtonA) and stance > 0 and not UserInputService:GetFocusedTextBox() and _G.MENU_OPEN ~= true and _G.INVENTORY_OPEN ~= true then
        if stance == 2 then standNext = setStance(1) else setStance(0) end
    end
    if gp then return end
    if _G.MENU_OPEN == true or _G.INVENTORY_OPEN == true then return end
    if Keybinds.is(inp, "Crouch") and _G.VEHICLE_CREW == nil then
        standNext, downAt = false, nil
        setStance(stance == 1 and 0 or 1)
        applyCurrentMoveSpeed()
    end
    if Keybinds.is(inp, "Prone") and _G.VEHICLE_CREW == nil and not humanoid.SeatPart and os.clock() - (_G.SEAT_LEFT or 0) > 0.6 then
        standNext = false
        if stance == 2 then
            standNext = setStance(1) -- all the way up again
        elseif downAt then
            downAt = nil
        elseif stance == 1 then
            setStance(2)
        elseif airSince or not roomToLie() then
            noRoom()
        elseif setStance(1) then
            downAt = os.clock() + 0.2
        end
    end
    if Keybinds.is(inp, "Sprint") then
        sprintHeld = true
        if stance > 0 and _G.IS_ADS ~= true then -- up and away
            if stance == 2 then standNext = setStance(1) else setStance(0) end
        end
        if not isCrouching and not _G.SPRINT_BLOCKED and _G.IS_ADS ~= true then isSprinting = true; applyCurrentMoveSpeed() end
    end
end)
UserInputService.InputEnded:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton2 then lookHold = nil end
    if inp.UserInputType == Enum.UserInputType.MouseButton2 and isCursorUnlocked then
        isRightMouseCamera = false
        applyMouseMode()
        return
    end

    if Keybinds.is(inp, "Sprint") then
        sprintHeld = false
        isSprinting = false
        applyCurrentMoveSpeed()
    end
end)

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function getCamPos(pivot, desired, ignore)
    rayParams.FilterDescendantsInstances = ignore or {character}
    local dir = desired - pivot
    local mag = dir.Magnitude
    if mag < 0.01 then return desired end
    local hit = workspace:Spherecast(pivot, CFG.CamRadius, dir, rayParams)
    if hit then
        local safeDist = math.max(0, hit.Distance - CFG.CamPad)
        return pivot + (dir / mag) * safeDist
    end
    return desired
end

-- Thin props that end up right against the lens (the torii's paper
-- streamers, signs, wires) fade out locally instead of filling the screen.
local nearFaded = {}
local nearParams = OverlapParams.new()
nearParams.FilterType = Enum.RaycastFilterType.Exclude
nearParams.RespectCanCollide = false
pcall(function() RunService:UnbindFromRenderStep("RECameraNearFade") end)
RunService:BindToRenderStep("RECameraNearFade", Enum.RenderPriority.Camera.Value + 2, function()
    local cam = workspace.CurrentCamera
    if not cam or not character then return end
    nearParams.FilterDescendantsInstances = { character }
    local now = {}
    for _, p in ipairs(workspace:GetPartBoundsInRadius(cam.CFrame.Position, 1.6, nearParams)) do
        local s = p.Size
        if p.Transparency < 1 and math.min(s.X, s.Y, s.Z) < 0.6 and math.max(s.X, s.Y, s.Z) < 12 then
            now[p] = true
            p.LocalTransparencyModifier = 0.85
        end
    end
    for p in pairs(nearFaded) do
        if not now[p] and p.Parent then p.LocalTransparencyModifier = 0 end
    end
    nearFaded = now
end)

-- Camera steadiness (Dec 11 2026)
-- * steps, stairs and kerbs popped the camera up by the full step height in one frame: the
--   pivot's height now eases while you're on the ground (a jump or a fall is followed 1:1,
--   and it never trails more than 1.2 studs)
-- * a wall pulled the camera in and it snapped back out the frame the wall cleared, popping on
--   every pillar and doorframe: it still snaps in at once (never clips) but eases back out
local camRootY, camDistNow = nil, nil
local function smoothedRootY(dt, y)
    if camRootY == nil or humanoid.FloorMaterial == Enum.Material.Air or math.abs(y - camRootY) > 6 then
        camRootY = y
    else
        camRootY = math.clamp(camRootY + (y - camRootY) * math.min(1, dt * 14), y - 1.2, y + 1.2)
    end
    return camRootY
end
local function easeCollision(dt, pivot, desired, final)
    local full = (desired - pivot).Magnitude
    if full < 0.01 then camDistNow = nil return final end
    local want = (final - pivot).Magnitude
    if camDistNow == nil or want <= camDistNow then
        camDistNow = want
    else
        camDistNow = math.min(want, camDistNow + (want - camDistNow) * math.min(1, dt * 9))
    end
    return pivot + (desired - pivot) / full * camDistNow
end
local bodyResp = 35
-- * backed against a wall the camera ends up in your back: your character fades out the closer it
--   gets (the gun you hold stays) so you can still see what you aim at
local selfFade = 0
local eyeGunOff = false -- first person while scoping
local fadedAt = 0
local function dim(d, a) if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" or d:IsA("Decal") then d.LocalTransparencyModifier = a end end
local function fadeSelf(a)
    -- all the way out: looked at again now and then, for whatever has been put on you meanwhile
    if math.abs(a - selfFade) < 0.02 and not (a == 0 and selfFade ~= 0) and not (a >= 0.98 and os.clock() > fadedAt) then return end
    if a >= 0.98 then a = 1 end
    selfFade, fadedAt = a, os.clock() + 0.3
    for _, k in ipairs(character:GetChildren()) do
        if not (k:IsA("Model") and (k:GetAttribute("_TLNWeaponModel") or k.Name == "Leaving")) then
            dim(k, a)
            for _, d in ipairs(k:GetDescendants()) do dim(d, a) end
        end
    end
end

local function setBodyYaw(targetYaw, alpha)
    -- an action that faces something (harvesting a body) overrides the camera yaw
    if type(_G.FACE_YAW) == "number" then targetYaw = _G.FACE_YAW end
    local diff = targetYaw - bodyYaw
    while diff >  math.pi do diff -= math.pi * 2 end
    while diff < -math.pi do diff += math.pi * 2 end
    if math.abs(diff) < 0.0005 then return end
    if stance == 2 then -- on the belly you work yourself round, and not through a wall
        alpha *= 0.3
        local step = math.clamp(diff * alpha, -0.045, 0.045)
        lowIgnore()
        if math.abs(diff) > 0.04 and #workspace:GetPartBoundsInBox(lowBox(bodyYaw + step * 2), BODY, lowOverlap) > 0 and #workspace:GetPartBoundsInBox(lowBox(bodyYaw), BODY, lowOverlap) == 0 then return end
        bodyYaw += step
        bodyOrientation.Enabled = true
        bodyOrientation.CFrame = CFrame.Angles(0, bodyYaw, 0)
        return
    end

    bodyYaw = bodyYaw + diff * alpha
    bodyOrientation.Enabled = true
    bodyOrientation.CFrame = CFrame.Angles(0, bodyYaw, 0)
end

-- Vehicle camera (Dec 11 2026) ---------------------------------------------
-- Seated in anything under workspace.Vehicles (HMV, gunship) the camera orbits the vehicle
-- instead of your shoulder: far enough back to see it whole, never inside it, and anomalies
-- climbing on it don't push the lens in. Model attributes tune it: CamDist (studs back),
-- CamHeight (orbit centre above the vehicle's ground point), CamPitch (resting pitch, deg).
-- Drivers / pilots: after 1.2 s without mouse look the camera swings back behind the vehicle
-- while it moves. Passengers and gunners aiming a gun get a shoulder camera over their head.
-- The body is never turned in a seat: the character is welded to the vehicle, so the turn
-- used to steer the whole HMV towards the camera.
local VEH_PITCH_MIN = math.rad(-70)
local function vehicleSeat()
    local s = humanoid.SeatPart
    local seats = s and s.Parent
    local m = seats and seats.Parent
    if m and seats.Name == "Seats" and m.Parent and m.Parent.Name == "Vehicles" then return s, m end
    return nil
end
local function vehFrame(m)
    local ch = m:FindFirstChild("Chassis")
    if not ch then return m:GetPivot() end
    local toVeh = ch:GetAttribute("ChToVeh")
    return typeof(toVeh) == "CFrame" and ch.CFrame * toVeh or ch.CFrame
end
local function angleLerp(a, b, t)
    local d = (b - a + math.pi) % (math.pi * 2) - math.pi
    return a + d * t
end
local function isDriverRole(seat)
    local r = seat:GetAttribute("Role")
    return r == "drive" or r == "pilot"
end
local function vehicleRecenter(dt, seat, m)
    if not isDriverRole(seat) or os.clock() - lastMouseLook < 1.2 or (_G.MOUNTED_GUN ~= nil and not _G.MOUNTED_GUN.crew) then return end
    local ch = m:FindFirstChild("Chassis") or m.PrimaryPart
    local v = ch and ch.AssemblyLinearVelocity or Vector3.zero
    if Vector3.new(v.X, 0, v.Z).Magnitude < 6 then return end
    local fwd = vehFrame(m).LookVector
    fwd = Vector3.new(fwd.X, 0, fwd.Z)
    if fwd.Magnitude < 0.05 then return end
    yaw = angleLerp(yaw, math.atan2(-fwd.X, -fwd.Z), math.min(1, dt * 2.2))
    local restPitch = math.rad(m:GetAttribute("CamPitch") or -12)
    pitch = pitch + (restPitch - pitch) * math.min(1, dt * 1.6)
end
local vehIgnore = {}
local function vehicleCamPos(seat, m, rootPos, camRot, shoulderX, pullbackZ)
    vehIgnore[1] = character
    vehIgnore[2] = m
    vehIgnore[3] = workspace:FindFirstChild("Enemies") or character
    local pivot, desired
    local seatDist = seat:GetAttribute("CamDist")
    if seatDist then
        -- a seat with its own camera (turret / door gun): over the gun, centred on the seat
        pivot = seat.Position + Vector3.new(0, seat:GetAttribute("CamHeight") or 4, 0)
        desired = pivot + camRot:VectorToWorldSpace(Vector3.new(seat:GetAttribute("CamSide") or 0, 0, seatDist))
    elseif not isDriverRole(seat) and (_G.IS_AIMING == true or _G.IS_ADS == true) then
        pivot = rootPos + Vector3.new(0, CFG.HeightY + 0.6, 0)
        desired = pivot + camRot:VectorToWorldSpace(Vector3.new(shoulderX, 0.4, pullbackZ))
    else
        pivot = vehFrame(m).Position + Vector3.new(0, m:GetAttribute("CamHeight") or 6, 0)
        desired = pivot + camRot:VectorToWorldSpace(Vector3.new(0, 0, m:GetAttribute("CamDist") or 16))
    end
    return pivot, desired, getCamPos(pivot, desired, vehIgnore)
end

RunService:BindToRenderStep("RECamera", Enum.RenderPriority.Camera.Value, function(dt)
    if not rootPart or not rootPart.Parent then return end

    -- (Dec 24 2026) one camera at a time: Roblox's own never runs beside this one, and a scene (Cine) has the view alone
    if camera.CameraType ~= Enum.CameraType.Scriptable then camera.CameraType = Enum.CameraType.Scriptable end
    if _G.CINE_CAM ~= nil then
        _G.IS_ADS, _G.ADS_ALPHA = false, 0
        adsAlpha, adsT, eyeT, eyeGunOff, selfFade = 0, 0, 0, false, 0
        _G.EYE_ALPHA = 0
        isSprinting, sprintHeld = false, false
        recoilPitch, recoilYaw, recoilRoll, recoilBack = 0, 0, 0, 0
        camRootY, camDistNow = nil, nil
        table.clear(shakes)
        bodyOrientation.Enabled = false
        if not humanoid.SeatPart then humanoid:Move(Vector3.zero, false) end
        return
    end

    local rootPos  = rootPart.Position
    local vSeat, vModel = vehicleSeat()
    local w = UserInputService:IsKeyDown(Enum.KeyCode.W)
    local s = UserInputService:IsKeyDown(Enum.KeyCode.S)
    local a = UserInputService:IsKeyDown(Enum.KeyCode.A)
    local d = UserInputService:IsKeyDown(Enum.KeyCode.D)
    -- full-screen menus (map / files / safe dial / shop / inspect) hold the character still
    if UserInputService:GetFocusedTextBox() ~= nil or _G.OVERLAY_OPEN == true or _G.FIELD_MENU_OPEN == true or _G.HARVESTING == true or _G.HAND_LOCK == true then w, s, a, d = false, false, false, false end
    local ix = (d and 1 or 0) - (a and 1 or 0)
    local iz = (s and 1 or 0) - (w and 1 or 0)
    local isMoving = math.abs(ix) > 0 or math.abs(iz) > 0
    local fear     = _G.FearLevel or 0

    local dc = _G.CAM_CFG
    if dc then
        if dc.PullbackZ then CFG.PullbackZ = dc.PullbackZ end
        if dc.ShoulderX then CFG.ShoulderX = dc.ShoulderX end
        if dc.HeightY   then CFG.HeightY   = dc.HeightY   end
    end

    stanceStep(os.clock(), vSeat ~= nil or humanoid.SeatPart ~= nil)
    leanStep(dt, vSeat ~= nil or humanoid.SeatPart ~= nil)
    do
        local k = math.min(dt * ((stance == 2 or os.clock() < (_G.STANCE_LOCK or 0)) and 5.2 or CFG.CrouchSpeed), 1)
        crouchOffset += (Stance.CAMERA[stance] - crouchOffset) * k
        eyeOffset += (Stance.EYE[stance] - eyeOffset) * k
        eyeAhead += ((stance == 2 and Stance.AHEAD or 0) - eyeAhead) * k
    end

    local isAiming = _G.IS_AIMING == true
    local vel = rootPart.AssemblyLinearVelocity
    local flatVel = Vector3.new(vel.X, 0, vel.Z)
    local realSpeed = flatVel.Magnitude
    if vel.Y < 0 and airSince then fallSpeed = math.max(fallSpeed, -vel.Y) end
    -- the view rises and falls with your actual steps (AnimationController publishes where in the
    -- stride the legs are), lowest as a foot takes the weight, and leans over that foot
    local phase = _G.STRIDE_PHASE
    local bobWant = (phase and not vSeat and humanoid.FloorMaterial ~= Enum.Material.Air) and math.clamp(realSpeed / 13, 0, 1.7) or 0
    if isAiming then bobWant *= 0.35 end
    if _G.TLN_SETTINGS and _G.TLN_SETTINGS.CameraShake == false then bobWant *= 0.25 end
    bobWeight += (bobWant - bobWeight) * math.min(1, dt * 9)
    if phase then bobTime = phase end
    local fb = bobWeight * (1 + fear * 0.4)
    local bobY    = -math.cos((bobTime - 0.25) * math.pi * 4) * CFG.BobAmountY * fb
    local bobX    = -math.sin(bobTime * math.pi * 2) * CFG.BobAmountX * 1.4 * fb
    local bobRoll = math.sin(bobTime * math.pi * 2) * CFG.BobRollAmount * 0.8 * fb

    local swayTarget = math.clamp(-swayAccum * CFG.SwayFactor, -CFG.SwayMaxRoll, CFG.SwayMaxRoll)
    swayRoll = swayRoll + (swayTarget - swayRoll) * math.min(dt * CFG.SwaySmoothing, 1)
    swayRoll = swayRoll * (1 - dt * CFG.SwaySmoothing * 0.6)
    swayAccum = 0

    local b = CFG.IdleBreath + fear * 0.015
    local sx = math.sin(tick() * (0.7 + fear)) * b
    local sy = math.cos(tick() * (0.4 + fear * 0.5)) * b

    -- pitch kick: frame-rate independent spring (rad/s velocity)
    recoilPitch = (recoilPitch + recoilPitchVel * dt) * math.exp(-dt * 11)
    recoilPitchVel *= math.exp(-dt * 14)
    recoilYawVel *= math.exp(-dt * 14)
    recoilRollVel *= math.exp(-dt * 14)
    recoilBackVel *= math.exp(-dt * 14)
    -- (Dec 11 2026) the yaw / roll / push-back kicks were added once per FRAME, so at 144 fps
    -- every shot shook the camera 2.4x harder than at 60; now scaled to 60 fps whatever the rate
    local k60 = dt * 60
    recoilYaw = (recoilYaw + recoilYawVel * k60) * math.exp(-dt * 11)
    recoilRoll = (recoilRoll + recoilRollVel * k60) * math.exp(-dt * 12)
    recoilBack = (recoilBack + recoilBackVel * k60) * math.exp(-dt * 16)

    applyCurrentMoveSpeed()
    if _G.IS_AIMING == true then
        isSprinting = false
    elseif sprintHeld and not isSprinting and isMoving and not isCrouching and not _G.SPRINT_BLOCKED and _G.HAND_LOCK ~= true and _G.HAND_SLOW == nil and _G.GUN_SLOW == nil and _G.IS_RELOADING ~= true then
        isSprinting = true
        applyCurrentMoveSpeed()
    end
    _G.IS_SPRINTING = isSprinting
	_G.IS_CROUCHING = isCrouching
    local wantResp = (_G.IS_AIMING == true) and 60 or 35
    if wantResp ~= bodyResp then bodyResp = wantResp; bodyOrientation.Responsiveness = wantResp end

    if lookHold and not bareHands() then lookHold = nil end
    local goYaw = yaw
    local lastBodyYaw = bodyYaw
    if vSeat then
        -- in a vehicle: leave the body and the humanoid alone (see the vehicle camera notes)
        bodyOrientation.Enabled = false
        move = MoveCore.new()
    else
        local wishX, wishZ = 0, 0
        if isMoving then
            local wd = CFrame.Angles(0, goYaw, 0):VectorToWorldSpace(Vector3.new(ix, 0, iz))
            wishX, wishZ = wd.X, wd.Z
        elseif _G.HAND_LOCK == true and typeof(_G.HAND_STEP) == "Vector3" then
            wishX, wishZ = _G.HAND_STEP.X, _G.HAND_STEP.Z -- stepping up to what the hands have to reach (HandWork)
        end
        if stance == 2 and (wishX ~= 0 or wishZ ~= 0) and not crawlFree(wishX, wishZ) then wishX, wishZ = 0, 0 end
        local walk, sprint, crouch, limit = moveGears()
        local dirX, dirZ, share, cap = MoveCore.step(move, dt, {
            now = os.clock(), dirX = wishX, dirZ = wishZ,
            faceYaw = _G.MELEE_FACE_YAW or goYaw,
            walk = walk, sprint = sprint, crouch = crouch,
            sprinting = isSprinting, crouching = isCrouching, limit = limit,
            real = humanoid.FloorMaterial ~= Enum.Material.Air and realSpeed or nil,
            rooted = _G.HEAT_ACTION == true or _G.IS_KICKING == true or _G.IS_VAULTING == true,
        })
        _G.BREATH = move.breath
        if move.event == "plant" and _G.BodyDip then _G.BodyDip(2.6) elseif move.event == "brake" and _G.BodyDip then _G.BodyDip(1.6) end
        -- WalkSpeed is only ever one of the gears: CustomFoosteps tells the server about every change
        if _G.HEAT_ACTION == true then cap = 0 end
        if math.abs(humanoid.WalkSpeed - cap) > 0.01 then humanoid.WalkSpeed = cap end
        humanoid:Move(Vector3.new(dirX * share, 0, dirZ * share), false)

        if _G.MELEE_FACE_YAW then
            setBodyYaw(_G.MELEE_FACE_YAW, math.min(dt * 25, 1)) -- melee soft lock (MeleeController)
        elseif isMoving and isSprinting then
            -- run where you're heading; while the planted foot is still sliding, already turn round
            local hx, hz = dirX, dirZ
            if share < 0.01 or dirX * wishX + dirZ * wishZ < -0.2 then hx, hz = wishX, wishZ end
            setBodyYaw(math.atan2(-hx, -hz), math.min(dt * 12, 1))
        elseif isMoving then
            -- aiming: the body (and the gun) follow the crosshair twice as tightly
            setBodyYaw(goYaw, math.min(dt * (_G.IS_AIMING == true and 16 or 8), 1))
        elseif type(_G.FACE_YAW) == "number" then
            setBodyYaw(_G.FACE_YAW, math.min(dt * 12, 1)) -- facing something (harvesting a body)
        elseif _G.IS_AIMING == true then
            setBodyYaw(yaw, math.min(dt * 18, 1))
        elseif lookHold or (isRightMouseCamera and bareHands()) then
            setBodyYaw(yaw, math.min(dt * 13, 1))
        else
            bodyOrientation.Enabled = false
        end
    end
    -- how fast the body is being turned: standing still, the feet have to step round with it
    do
        local r = ((bodyYaw - lastBodyYaw + math.pi) % (math.pi * 2) - math.pi) / math.max(dt, 1 / 240)
        _G.BODY_TURN_RATE = (_G.BODY_TURN_RATE or 0) + (r - (_G.BODY_TURN_RATE or 0)) * math.min(1, dt * 14)
    end

    applyMouseMode()

    -- the over-the-shoulder pull-in and zoom are ADS only; a hipfire shot
    -- (IS_AIMING without IS_ADS) just turns the body to the crosshair
    local adsTarget = (_G.IS_ADS == true) and 1 or 0
    local feel = _G.GUN_FEEL or NO_FEEL
    local up, down = dt / (feel.ads * (_G.ARM_HURT and 1.3 or 1)), dt / feel.out
    adsT = math.clamp(adsT + (adsTarget == 1 and up or -down), 0, 1)
    adsAlpha = easeInOut(adsT)
    _G.ADS_ALPHA = adsAlpha
    local zoom = math.max(1, _G.ADS_ZOOM or 1)
    camera.FieldOfView = Cine.fov() / (1 + (zoom - 1) * adsAlpha)

    local playerCFG = _G.CAM_CFG or {}
    local normalShoulderX = playerCFG.ShoulderX or CFG.ShoulderX
    local normalPullbackZ = playerCFG.PullbackZ  or CFG.PullbackZ
    local normalHeightY   = playerCFG.HeightY    or CFG.HeightY

    local aimShoulderX = 2
    local aimPullbackZ = normalPullbackZ * 0.55

    heatLean += ((_G.HEAT_ACTION == true and 1 or 0) - heatLean) * math.min(1, dt * 7)
    local shoulderX = normalShoulderX + (aimShoulderX - normalShoulderX) * adsAlpha
    local pullbackZ = normalPullbackZ + (aimPullbackZ  - normalPullbackZ) * adsAlpha

    runPull += ((vSeat and 0 or math.clamp((realSpeed - 13.5) / 5.5, 0, 1)) - runPull) * math.min(1, dt * 3.2)
    pullbackZ += runPull * 0.75 * (1 - adsAlpha)
    -- a heat action: the camera leans in, close and to the side, while it happens
    pullbackZ *= 1 - 0.26 * heatLean
    shoulderX += 0.9 * heatLean
    lagPos = lagPos:Lerp((vSeat or adsAlpha > 0.5) and Vector3.zero or flatVel * -0.016, math.min(1, dt * 6))
    dipVel += (-190 * dipPos - 17 * dipVel) * math.min(dt, 1 / 30)
    dipPos = math.clamp(dipPos + dipVel * math.min(dt, 1 / 30), -0.6, 0.15)

    local pitchMin = vSeat and VEH_PITCH_MIN or CFG.PitchMin
    pitchMinNow = pitchMin
    if vSeat then vehicleRecenter(dt, vSeat, vModel) else pitch = math.max(pitch, CFG.PitchMin) end
    local aimSway = _G.AIM_SWAY or Vector2.zero -- the drift of the sights (WeaponJuice)
    local camRot  = CFrame.Angles(0, yaw + recoilYaw + aimSway.Y, 0) * CFrame.Angles(math.clamp(pitch + recoilPitch + aimSway.X, pitchMin, CFG.PitchMax), 0, 0)
    local pivot, desired, final
    if vSeat then
        pivot, desired, final = vehicleCamPos(vSeat, vModel, rootPos, camRot, shoulderX, pullbackZ)
    else
        pivot   = Vector3.new(rootPos.X, smoothedRootY(dt, rootPos.Y) + CFG.HeightY + crouchOffset + dipPos, rootPos.Z) + lagPos
        desired = pivot + camRot:VectorToWorldSpace(Vector3.new(shoulderX, 0, pullbackZ))
        final   = easeCollision(dt, pivot, desired, getCamPos(pivot, desired))
    end
    if lean ~= 0 and not vSeat then final += camRot.RightVector * (lean * Stance.LEAN * 0.8) - Vector3.new(0, math.abs(lean) * Stance.LEAN_DIP, 0) end
    -- a scoped gun being aimed: the camera goes into your eye, your body and the gun step out of the way
    local eyeWant = (_G.IS_ADS == true and (_G.WEAPON_SCOPE == true or _G.WEAPON_SIGHT ~= nil) and not vSeat) and 1 or 0
    eyeT = math.clamp(eyeT + (eyeWant == 1 and up or -down), 0, 1)
    local eyeA = easeInOut(eyeT)
    _G.EYE_ALPHA = eyeA -- SightView, ScopeView
    if eyeA > 0 then
        local eye = Vector3.new(rootPos.X, pivot.Y - CFG.HeightY - crouchOffset + eyeOffset + 1.55, rootPos.Z) + Vector3.new(-math.sin(bodyYaw), 0, -math.cos(bodyYaw)) * eyeAhead + camRot:VectorToWorldSpace(Vector3.new(0, 0.05, -0.55))
        if lean ~= 0 then eye += Vector3.new(math.cos(yaw), 0, -math.sin(yaw)) * (lean * Stance.LEAN) - Vector3.new(0, math.abs(lean) * Stance.LEAN_DIP, 0) end
        final = final:Lerp(eye, eyeA)
    end
    -- you and the gun on your shoulder step out of the way while the lens goes past, and come back on the way out
    local gone = math.clamp((eyeA - 0.2) / 0.28, 0, 1)
    if gone > 0 or eyeGunOff then
        eyeGunOff = gone > 0
        for _, m in ipairs(character:GetChildren()) do
            if m:IsA("Model") and m:GetAttribute("_TLNWeaponModel") then
                for _, p in ipairs(m:GetDescendants()) do dim(p, gone) end
            end
        end
    end
    fadeSelf(vSeat and 0 or math.max(gone, math.clamp((2.6 - (final - pivot).Magnitude) / 1.6, 0, 0.8)))
    local fwd     = camRot:VectorToWorldSpace(Vector3.new(0, 0, -1))

    camera.CFrame = CFrame.new(final, final + fwd)
        * CFrame.new(bobX + sx, bobY + sy, recoilBack)
        * CFrame.Angles(0, 0, swayRoll + bobRoll + recoilRoll - lean * math.rad(Stance.LEAN_ROLL) * (0.35 + 0.65 * eyeA))
        * shakeNow(os.clock())
end)

humanoid.Died:Connect(function()
    _G.STANCE, _G.IS_CROUCHING, _G.STANCE_LOCK = 0, false, 0
    _G.LEAN, _G.LEAN_KEY = 0, 0
    if promptsOff then promptsOff, PPS.Enabled = false, true end
    camera.FieldOfView = Cine.rest()
    _G.IS_ADS = false
    _G.ADS_ALPHA = 0
    RunService:UnbindFromRenderStep("RECamera")
    RunService:UnbindFromRenderStep("RECameraNearFade")
    for p in pairs(nearFaded) do if p.Parent then p.LocalTransparencyModifier = 0 end end
    fadeSelf(0)
    ContextActionService:UnbindAction("ToggleAlt")
    if mouseLockConn then mouseLockConn:Disconnect(); mouseLockConn = nil end
    -- Roblox's Shift Lock off again, so the default camera of the death screen has a free cursor
    pcall(function() if mouseLockCtl and mouseLockCtl:GetIsMouseLocked() then mouseLockCtl:OnMouseLockToggled() end end)
    bodyOrientation.Enabled = false
    isCursorUnlocked = true
    isRightMouseCamera = false
    UserInputService.MouseBehavior = Enum.MouseBehavior.Default
    _G.AddCameraRecoil = nil
    _G.AddBreath = nil
    camera.CameraType = Enum.CameraType.Custom
    pcall(function() StarterGui:SetCore("TopbarEnabled", true) end)
end)

-- (real weapons 2) Dec 24 2026

-- (cam 1) Dec 24 2026

-- (tools 1) Dec 25 2026

-- (boost 1) Dec 25 2026

-- (body 1) Dec 25 2026

-- (sight 1) Dec 25 2026

-- (tanks 1) Dec 26 2026

-- (crew 1) Dec 26 2026

-- (feel 1) Dec 26 2026

-- (stance 1) Dec 26 2026

-- (stance 2) Dec 26 2026

-- (chat 1) Dec 26 2026

-- (lean 1) Dec 26 2026

-- (melee 1) Dec 26 2026

-- (menu 1) Dec 26 2026

-- (menu 2) Dec 26 2026

-- (look 1) Dec 26 2026

-- (door 1) Dec 26 2026
