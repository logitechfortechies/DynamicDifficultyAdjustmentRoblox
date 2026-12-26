-- BodyIKController (LocalScript, StarterCharacterScripts, Lobby + Ward)
-- Supports BOTH R6 (Torso.Neck / Right Shoulder / Left Shoulder) AND
-- R15 (Head.Neck / RightUpperArm.RightShoulder / LeftUpperArm.LeftShoulder)!

local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")

local player    = Players.LocalPlayer
local character = player.Character or player.CharacterAdded:Wait()
local humanoid  = character:WaitForChild("Humanoid")
local isR15     = (humanoid.RigType == Enum.HumanoidRigType.R15)

local neck, rShoulder, lShoulder
local NECK_BASE, RS_BASE, LS_BASE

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

if isR15 then
	local head = character:WaitForChild("Head", 10)
	local rUA  = character:WaitForChild("RightUpperArm", 10)
	local lUA  = character:WaitForChild("LeftUpperArm", 10)
	neck, NECK_BASE      = readJointBase(head and head:FindFirstChild("Neck"))
	rShoulder, RS_BASE   = readJointBase(rUA and rUA:FindFirstChild("RightShoulder"))
	lShoulder, LS_BASE   = readJointBase(lUA and lUA:FindFirstChild("LeftShoulder"))
else
	local torso = character:WaitForChild("Torso", 10)
	if not torso then warn("[BodyIK] Sem Torso"); return end
	neck      = torso:FindFirstChild("Neck")
	rShoulder = torso:FindFirstChild("Right Shoulder")
	lShoulder = torso:FindFirstChild("Left Shoulder")
	NECK_BASE = CFrame.new(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
	RS_BASE   = CFrame.new(1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0)
	LS_BASE   = CFrame.new(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0)
end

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

local armsWritten = false

-- (Dec 17 2026) the R15 long-gun clips blade the upper torso (left shoulder forward), so R15 joints are
-- pitched about the character's own right axis, not the turned chest's: the gun keeps pointing straight
-- up / down the aim line. On an unturned chest this is exactly the old Angles(p, 0, 0).
local function jointPart0(j)
	if not j then return nil end
	if j:IsA("Motor6D") then return j.Part0 end
	return j.Attachment0 and j.Attachment0.Parent
end
local function pitchAbout(j, base, angle)
	local part0 = jointPart0(j)
	local root = character:FindFirstChild("HumanoidRootPart")
	if part0 and root then
		local axis = (part0.CFrame * base):VectorToObjectSpace(root.CFrame.RightVector)
		if axis.Magnitude > 0.5 then return base * CFrame.fromAxisAngle(axis.Unit, angle) end
	end
	return base * CFrame.Angles(angle, 0, 0)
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
	if neck and NECK_BASE then
		writeJointC0(neck, isR15 and pitchAbout(neck, NECK_BASE, neckP) or NECK_BASE * CFrame.Angles(-neckP, 0, 0))
	end

	local wantsIK = (_G.EQUIPPED_WEAPON_SLOT ~= nil) and (_G.IS_AIMING == true)
	armAlpha = armAlpha + ((wantsIK and 1 or 0) - armAlpha) * math.min(dt * ARM_SPEED, 1)

	if aimSync then
		local now = os.clock()
		if now - sentAt > 0.08 and (math.abs(smoothPitch - sentPitch) > 0.025 or wantsIK ~= sentArms) then
			sentAt, sentPitch, sentArms = now, smoothPitch, wantsIK
			aimSync:FireServer(smoothPitch, wantsIK)
		end
	end

	if armAlpha >= 0.005 or armsWritten then
		local armP = math.clamp(smoothPitch, ARM_DOWN, ARM_UP)
		local alpha = armAlpha >= 0.005 and armAlpha or 0
		if isR15 then
			if rShoulder and RS_BASE then
				writeJointC0(rShoulder, RS_BASE:Lerp(pitchAbout(rShoulder, RS_BASE, armP), alpha))
			end
			if lShoulder and LS_BASE then
				writeJointC0(lShoulder, LS_BASE:Lerp(pitchAbout(lShoulder, LS_BASE, armP), alpha))
			end
		else
			if rShoulder and RS_BASE then
				rShoulder.C0 = RS_BASE:Lerp(RS_BASE * CFrame.Angles(0, 0, armP), alpha)
			end
			if lShoulder and LS_BASE then
				lShoulder.C0 = LS_BASE:Lerp(LS_BASE * CFrame.Angles(0, 0, -armP), alpha)
			end
		end
		armsWritten = alpha > 0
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
