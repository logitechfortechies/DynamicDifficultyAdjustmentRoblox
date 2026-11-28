local Players              = game:GetService("Players")
local RunService           = game:GetService("RunService")
local UserInputService     = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local StarterGui           = game:GetService("StarterGui")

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

-- Alt is the camera lock. Roblox's own Shift Lock (StarterPlayer.EnableMouseLockOption) is on as well,
-- rebound from Shift (our sprint) to Alt and driving this same lock, so the "Shift Lock Switch" in
-- Roblox's settings does what players expect. With Shift Lock off in their settings, our own Alt
-- binding below (lower priority) does the job instead.
local mouseLockCtl, mouseLockConn
pcall(function()
    local pm = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 5)
    if not pm then return end
    local mlc = pm:FindFirstChild("MouseLockController", true)
    if mlc then
        local icon = mlc:FindFirstChild("CursorImage") or Instance.new("StringValue")
        icon.Name = "CursorImage"
        icon.Value = "" -- keep the normal cursor; the RE camera draws its own crosshair
        icon.Parent = mlc
        local keys = mlc:FindFirstChild("BoundKeys") or Instance.new("StringValue")
        keys.Name = "BoundKeys"
        keys.Parent = mlc
        keys.Value = "LeftAlt,RightAlt"
    end
    local cams = require(pm):GetCameras()
    mouseLockCtl = cams and cams.activeMouseLockController
    if mouseLockCtl and mouseLockCtl.GetBindableToggleEvent then
        mouseLockConn = mouseLockCtl:GetBindableToggleEvent():Connect(toggleCursorLock)
    end
end)
ContextActionService:BindActionAtPriority("ToggleAlt", function(_, state)
    if state ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Pass end
    toggleCursorLock()
    return Enum.ContextActionResult.Sink
end, false, Enum.ContextActionPriority.Low.Value, Enum.KeyCode.LeftAlt, Enum.KeyCode.RightAlt)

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
local shakeMag     = 0
local isCrouching  = false
local isSprinting  = false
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
-- ADS (WeaponController: _G.IS_ADS, _G.ADS_ZOOM) zooms the field of view; we
-- only touch FieldOfView while zoomed so cutscenes / inspect can use it too
local baseFov      = camera.FieldOfView
local fovOwned     = false

_G.TriggerCameraShake = function(mag, dur)
	if _G.TLN_SETTINGS and _G.TLN_SETTINGS.CameraShake == false then return end -- Settings: camera shake off
    shakeMag = mag; task.delay(dur or 0.2, function() shakeMag = 0 end)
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

local function applyCurrentMoveSpeed()
    -- Downed players can only crawl (DownedService / DownedClient).
    if character:GetAttribute("Downed") == true then
        isSprinting = false
        humanoid.WalkSpeed = 2
        return
    end
    syncMovementSpeeds()
    if _G.SPRINT_BLOCKED and isSprinting then
        isSprinting = false
    end
    humanoid.WalkSpeed = isCrouching and CFG.CrouchWalk or (isSprinting and CFG.SprintSpeed or CFG.WalkSpeed)
    -- aiming down sights: slow, steady steps
    if _G.IS_ADS == true and not isCrouching then humanoid.WalkSpeed = humanoid.WalkSpeed * 0.6 end
    -- melee: carrying an anomaly is slow; a Heat Action roots you in place
    if _G.MELEE_HOLDING == true then
        isSprinting = false
        humanoid.WalkSpeed = math.min(humanoid.WalkSpeed, CFG.WalkSpeed * 0.6)
    end
    if _G.HEAT_ACTION == true then humanoid.WalkSpeed = 0 end
end

UserInputService.InputChanged:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseMovement then
        if isCursorUnlocked and not isRightMouseCamera and _G.IS_AIMING ~= true then return end
        -- slower turning while zoomed in, so the sight doesn't fly off the target
        local adsSens = (_G.IS_ADS == true) and (1 / math.max(1, _G.ADS_ZOOM or 1)) ^ 0.7 or 1
        yaw       = yaw - inp.Delta.X * CFG.Sensitivity * adsSens * (_G.TLN_SETTINGS and _G.TLN_SETTINGS.Sensitivity or 1)
        pitch     = math.clamp(pitch - inp.Delta.Y * CFG.Sensitivity * adsSens * (_G.TLN_SETTINGS and _G.TLN_SETTINGS.Sensitivity or 1) * ((_G.TLN_SETTINGS and _G.TLN_SETTINGS.InvertY) and -1 or 1), CFG.PitchMin, CFG.PitchMax)
        swayAccum = swayAccum + inp.Delta.X
    end
end)

UserInputService.InputBegan:Connect(function(inp, gp)
    if inp.UserInputType == Enum.UserInputType.MouseButton2 and isCursorUnlocked then
        isRightMouseCamera = true
        applyMouseMode()
        return
    end

    if gp then return end
    if inp.KeyCode == Enum.KeyCode.C or inp.KeyCode == Enum.KeyCode.LeftControl or inp.KeyCode == Enum.KeyCode.RightControl then
        isCrouching = not isCrouching
        _G.IS_CROUCHING = isCrouching
        isSprinting = false
        applyCurrentMoveSpeed()
    end
    if inp.KeyCode == Enum.KeyCode.LeftShift or inp.KeyCode == Enum.KeyCode.RightShift then
        if not isCrouching and not _G.SPRINT_BLOCKED then isSprinting = true; applyCurrentMoveSpeed() end
    end
end)
UserInputService.InputEnded:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton2 and isCursorUnlocked then
        isRightMouseCamera = false
        applyMouseMode()
        return
    end

    if inp.KeyCode == Enum.KeyCode.LeftShift or inp.KeyCode == Enum.KeyCode.RightShift then
        isSprinting = false
        applyCurrentMoveSpeed()
    end
end)

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function getCamPos(pivot, desired)
    rayParams.FilterDescendantsInstances = {character}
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

local function setBodyYaw(targetYaw, alpha)
    -- an action that faces something (harvesting a body) overrides the camera yaw
    if type(_G.FACE_YAW) == "number" then targetYaw = _G.FACE_YAW end
    local diff = targetYaw - bodyYaw
    while diff >  math.pi do diff -= math.pi * 2 end
    while diff < -math.pi do diff += math.pi * 2 end
    if math.abs(diff) < 0.0005 then return end

    bodyYaw = bodyYaw + diff * alpha
    bodyOrientation.Enabled = true
    bodyOrientation.CFrame = CFrame.Angles(0, bodyYaw, 0)
end

RunService:BindToRenderStep("RECamera", Enum.RenderPriority.Camera.Value, function(dt)
    if not rootPart or not rootPart.Parent then return end

    local rootPos  = rootPart.Position
    local w = UserInputService:IsKeyDown(Enum.KeyCode.W)
    local s = UserInputService:IsKeyDown(Enum.KeyCode.S)
    local a = UserInputService:IsKeyDown(Enum.KeyCode.A)
    local d = UserInputService:IsKeyDown(Enum.KeyCode.D)
    -- full-screen menus (map / files / safe dial / shop / inspect) hold the character still
    if _G.OVERLAY_OPEN == true or _G.FIELD_MENU_OPEN == true or _G.HARVESTING == true then w, s, a, d = false, false, false, false end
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

    crouchOffset = crouchOffset + ((isCrouching and CFG.CrouchHeight or 0) - crouchOffset)
                   * math.min(dt * CFG.CrouchSpeed, 1)

    if isMoving then bobTime += dt * CFG.BobSpeedY end
    local isAiming = _G.IS_AIMING == true
    local mf = isMoving and (isAiming and 0.35 or 1) or 0
    local fb = 1 + fear * 0.4
    local bobY    = math.sin(bobTime)       * CFG.BobAmountY    * mf * fb
    local bobX    = math.sin(bobTime * 0.5) * CFG.BobAmountX    * mf * fb
    local bobRoll = math.sin(bobTime * 0.5) * CFG.BobRollAmount * mf * fb

    local swayTarget = math.clamp(-swayAccum * CFG.SwayFactor, -CFG.SwayMaxRoll, CFG.SwayMaxRoll)
    swayRoll = swayRoll + (swayTarget - swayRoll) * math.min(dt * CFG.SwaySmoothing, 1)
    swayRoll = swayRoll * (1 - dt * CFG.SwaySmoothing * 0.6)
    swayAccum = 0

    local b = CFG.IdleBreath + fear * 0.015
    local sx = math.sin(tick() * (0.7 + fear)) * b
    local sy = math.cos(tick() * (0.4 + fear * 0.5)) * b
    if shakeMag > 0 then
        sy -= shakeMag * 0.18
        shakeMag = math.max(0, shakeMag - dt * 8)
    end

    -- pitch kick: frame-rate independent spring (rad/s velocity)
    recoilPitch = (recoilPitch + recoilPitchVel * dt) * math.exp(-dt * 11)
    recoilPitchVel *= math.exp(-dt * 14)
    recoilYawVel *= math.exp(-dt * 14)
    recoilRollVel *= math.exp(-dt * 14)
    recoilBackVel *= math.exp(-dt * 14)
    recoilYaw = (recoilYaw + recoilYawVel) * math.exp(-dt * 11)
    recoilRoll = (recoilRoll + recoilRollVel) * math.exp(-dt * 12)
    recoilBack = (recoilBack + recoilBackVel) * math.exp(-dt * 16)

    applyCurrentMoveSpeed()
    if _G.SPRINT_BLOCKED and isSprinting then
        isSprinting = false
        humanoid.WalkSpeed = CFG.WalkSpeed
    end
    if _G.IS_AIMING == true then
        isSprinting = false
    end
    _G.IS_SPRINTING = isSprinting
	_G.IS_CROUCHING = isCrouching

    if isMoving then
        local worldDir
        if math.abs(ix) > 0 or math.abs(iz) > 0 then
            local v = Vector3.new(ix, 0, iz)
            if v.Magnitude > 0.01 then
                local vn = v.Unit
                local wd = CFrame.Angles(0, yaw, 0):VectorToWorldSpace(vn)
                worldDir = Vector3.new(wd.X, 0, wd.Z)
                if worldDir.Magnitude < 0.01 then worldDir = nil end
            end
        end

        if worldDir then
            humanoid:Move(worldDir, false)
            if _G.MELEE_FACE_YAW then
                setBodyYaw(_G.MELEE_FACE_YAW, math.min(dt * 25, 1)) -- melee soft lock (MeleeController)
            elseif isSprinting then
                local targetMoveYaw = math.atan2(-worldDir.X, -worldDir.Z)
                setBodyYaw(targetMoveYaw, math.min(dt * 14, 1))
            else
                setBodyYaw(yaw, math.min(dt * 8, 1))
            end
        else
            humanoid:Move(Vector3.zero, false)
        end
    else
        humanoid:Move(Vector3.zero, false)
        if _G.MELEE_FACE_YAW then
            setBodyYaw(_G.MELEE_FACE_YAW, math.min(dt * 25, 1)) -- melee soft lock (MeleeController)
        elseif type(_G.FACE_YAW) == "number" then
            setBodyYaw(_G.FACE_YAW, math.min(dt * 12, 1)) -- facing something (harvesting a body)
        elseif _G.IS_AIMING == true then
            setBodyYaw(yaw, math.min(dt * 10, 1))
        else
            bodyOrientation.Enabled = false
        end
    end

    applyMouseMode()

    -- the over-the-shoulder pull-in and zoom are ADS only; a hipfire shot
    -- (IS_AIMING without IS_ADS) just turns the body to the crosshair
    local adsTarget = (_G.IS_ADS == true) and 1 or 0
    adsAlpha = adsAlpha + (adsTarget - adsAlpha) * math.min(dt * 12, 1)
    _G.ADS_ALPHA = adsAlpha
    local zoom = math.max(1, _G.ADS_ZOOM or 1)
    if adsAlpha > 0.002 then
        if not fovOwned then baseFov = camera.FieldOfView; fovOwned = true end
        camera.FieldOfView = baseFov / (1 + (zoom - 1) * adsAlpha)
    elseif fovOwned then
        camera.FieldOfView = baseFov
        fovOwned = false
    end

    local playerCFG = _G.CAM_CFG or {}
    local normalShoulderX = playerCFG.ShoulderX or CFG.ShoulderX
    local normalPullbackZ = playerCFG.PullbackZ  or CFG.PullbackZ
    local normalHeightY   = playerCFG.HeightY    or CFG.HeightY

    local aimShoulderX = 2
    local aimPullbackZ = normalPullbackZ * 0.55

    local shoulderX = normalShoulderX + (aimShoulderX - normalShoulderX) * adsAlpha
    local pullbackZ = normalPullbackZ + (aimPullbackZ  - normalPullbackZ) * adsAlpha

    local camRot  = CFrame.Angles(0, yaw + recoilYaw, 0) * CFrame.Angles(math.clamp(pitch + recoilPitch, CFG.PitchMin, CFG.PitchMax), 0, 0)
    local pivot   = rootPos + Vector3.new(0, CFG.HeightY + crouchOffset, 0)
    local desired = pivot + camRot:VectorToWorldSpace(Vector3.new(shoulderX, 0, pullbackZ))
    local final   = getCamPos(pivot, desired)
    local fwd     = camRot:VectorToWorldSpace(Vector3.new(0, 0, -1))

    camera.CFrame = CFrame.new(final, final + fwd)
        * CFrame.new(bobX + sx, bobY + sy, recoilBack)
        * CFrame.Angles(0, 0, swayRoll + bobRoll + recoilRoll)
end)

humanoid.Died:Connect(function()
    if fovOwned then camera.FieldOfView = baseFov; fovOwned = false end
    _G.IS_ADS = false
    _G.ADS_ALPHA = 0
    RunService:UnbindFromRenderStep("RECamera")
    RunService:UnbindFromRenderStep("RECameraNearFade")
    for p in pairs(nearFaded) do if p.Parent then p.LocalTransparencyModifier = 0 end end
    ContextActionService:UnbindAction("ToggleAlt")
    if mouseLockConn then mouseLockConn:Disconnect(); mouseLockConn = nil end
    -- Roblox's Shift Lock off again, so the default camera of the death screen has a free cursor
    pcall(function() if mouseLockCtl and mouseLockCtl:GetIsMouseLocked() then mouseLockCtl:OnMouseLockToggled() end end)
    bodyOrientation.Enabled = false
    isCursorUnlocked = true
    isRightMouseCamera = false
    UserInputService.MouseBehavior = Enum.MouseBehavior.Default
    _G.AddCameraRecoil = nil
    camera.CameraType = Enum.CameraType.Custom
    pcall(function() StarterGui:SetCore("TopbarEnabled", true) end)
end)
