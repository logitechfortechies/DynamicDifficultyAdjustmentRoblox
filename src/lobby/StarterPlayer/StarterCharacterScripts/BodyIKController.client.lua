local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")

local player    = Players.LocalPlayer
local character = player.Character or player.CharacterAdded:Wait()
local humanoid  = character:WaitForChild("Humanoid")
local torso     = character:WaitForChild("Torso", 10)
if not torso then warn("[BodyIK] Sem Torso"); return end

local neck      = torso:FindFirstChild("Neck")
local rShoulder = torso:FindFirstChild("Right Shoulder")
local lShoulder = torso:FindFirstChild("Left Shoulder")
if not neck then warn("[BodyIK] Sem Neck"); return end

local NECK_BASE = CFrame.new(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
local RS_BASE   = CFrame.new(1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0)
local LS_BASE   = CFrame.new(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0)

local NECK_UP   =  math.rad(28)
local NECK_DOWN = -math.rad(22)
local ARM_UP    =  math.rad(70)
local ARM_DOWN  = -math.rad(8)

local WALK_AIM_SPEED = 10

local smoothPitch    = 0
local armAlpha       = 0
local walkCompensate = 0
local SMOOTH         = 9
local ARM_SPEED      = 8

local cachedMotor   = nil
local cachedBaseC0  = nil
local lastSlot      = nil

-- (Dec 11 2026) this pose is only on your screen; the pitch goes to the server (AimSync ->
-- AimPitch / AimArms) so RemoteWeaponPose shows it on everyone else's, ~12 times a second
local aimSync = nil
task.spawn(function()
    local r = game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Remotes")
    aimSync = r:WaitForChild("AimSync", 30)
end)
local sentPitch, sentArms, sentAt = 999, nil, 0

local function getWeaponMotor()
    local char = player.Character
    if not char then return nil end
    local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
    if not hand then return nil end
    return hand:FindFirstChild("WeaponGrip")
end

local function refreshCache()
    local slot = _G.EQUIPPED_WEAPON_SLOT
    if slot == lastSlot then return end
    lastSlot = slot
    if slot then
        local motor = getWeaponMotor()
        cachedMotor  = motor
        cachedBaseC0 = motor and motor.C0 or nil
    else
        cachedMotor  = nil
        cachedBaseC0 = nil
    end
    walkCompensate = 0
end

RunService.RenderStepped:Connect(function(dt)
    if not character or not character.Parent then return end
    if humanoid.Health <= 0 then return end
    local cam = workspace.CurrentCamera
    if not cam then return end

    refreshCache()

    local rawPitch = math.asin(math.clamp(cam.CFrame.LookVector.Y, -1, 1))
    smoothPitch    = smoothPitch + (rawPitch - smoothPitch) * math.min(dt * SMOOTH, 1)

    local neckP = math.clamp(smoothPitch, NECK_DOWN, NECK_UP)
    neck.C0 = NECK_BASE * CFrame.Angles(-neckP, 0, 0)

    local wantsIK = (_G.EQUIPPED_WEAPON_SLOT ~= nil) and (_G.IS_AIMING == true)
    armAlpha = armAlpha + ((wantsIK and 1 or 0) - armAlpha) * math.min(dt * ARM_SPEED, 1)

    if aimSync then
        local now = os.clock()
        if now - sentAt > 0.08 and (math.abs(smoothPitch - sentPitch) > 0.025 or wantsIK ~= sentArms) then
            sentAt, sentPitch, sentArms = now, smoothPitch, wantsIK
            aimSync:FireServer(smoothPitch, wantsIK)
        end
    end

    if armAlpha >= 0.005 then
        local armP = math.clamp(smoothPitch, ARM_DOWN, ARM_UP)
        if rShoulder then
            rShoulder.C0 = RS_BASE:Lerp(RS_BASE * CFrame.Angles(0, 0, armP), armAlpha)
        end
        if lShoulder then
            lShoulder.C0 = LS_BASE:Lerp(LS_BASE * CFrame.Angles(0, 0, -armP), armAlpha)
        end
    end

    local equipped  = _G.EQUIPPED_WEAPON_SLOT and (_G.INVENTORY or {})[_G.EQUIPPED_WEAPON_SLOT]
    local walkAimZ  = equipped and tonumber(equipped.walkAimZ) or nil

    local isMoving  = humanoid.MoveDirection.Magnitude > 0.1
    local wantsLift = wantsIK and isMoving and (walkAimZ ~= nil)
    local liftTarget = wantsLift and walkAimZ or 0

    walkCompensate = walkCompensate + (liftTarget - walkCompensate)
                     * math.min(dt * WALK_AIM_SPEED, 1)

    local currentMotor = getWeaponMotor()
    if currentMotor ~= cachedMotor then
        cachedMotor  = currentMotor
        cachedBaseC0 = currentMotor and currentMotor.C0 or nil
        walkCompensate = 0
    end

    if cachedMotor and cachedBaseC0 and math.abs(walkCompensate) > 0.001 then
        local rot = cachedBaseC0 - cachedBaseC0.Position
        cachedMotor.C0 = CFrame.new(
            cachedBaseC0.X,
            cachedBaseC0.Y,
            cachedBaseC0.Z + walkCompensate
        ) * rot
    elseif cachedMotor and cachedBaseC0 then
        cachedMotor.C0 = cachedBaseC0
    end
end)
