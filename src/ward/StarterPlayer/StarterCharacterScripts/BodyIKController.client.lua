-- BodyIKController (LocalScript, StarterCharacterScripts, all places: keep identical) - rebuilt Dec 23 2026
-- Where you aim: smooths the camera's pitch and says how far your arms are up on the gun.
--   _G.AIM_PITCH (radians, up is +), _G.AIM_ARMS (0..1)   -> BodyMotion bends chest, head and arms with them
--   AimSync remote                                        -> the same for everyone else's screen (RemoteWeaponPose)
-- (It used to write joint C0 / attachments, which the new AnimationConstraint avatars are not meant to have moved.)
-- It still slides the gun in the hand while you walk and aim (walkAimZ in ItemRegistryData).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local character = player.Character or player.CharacterAdded:Wait()
local humanoid = character:WaitForChild("Humanoid")

local SMOOTH, ARM_SPEED, WALK_AIM_SPEED = 14, 11, 10
local smoothPitch, armAlpha, walkCompensate = 0, 0, 0
_G.AIM_PITCH, _G.AIM_ARMS = 0, 0

local aimSync = nil
task.spawn(function()
	local r = game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Remotes")
	aimSync = r:WaitForChild("AimSync", 30)
end)
local sentPitch, sentArms, sentAt = 999, nil, 0

local cachedMotor, cachedBaseC0 = nil, nil
local function getWeaponMotor()
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	return hand and hand:FindFirstChild("WeaponGrip")
end

RunService.RenderStepped:Connect(function(dt)
	if not character.Parent then return end
	if humanoid.Health <= 0 then _G.AIM_PITCH, _G.AIM_ARMS = 0, 0 return end
	local cam = workspace.CurrentCamera
	if not cam then return end

	local rawPitch = math.asin(math.clamp(cam.CFrame.LookVector.Y, -1, 1))
	smoothPitch += (rawPitch - smoothPitch) * (1 - math.exp(-dt * SMOOTH))
	local wants = _G.EQUIPPED_WEAPON_SLOT ~= nil and _G.IS_AIMING == true
	armAlpha += ((wants and 1 or 0) - armAlpha) * (1 - math.exp(-dt * ARM_SPEED))
	if armAlpha < 0.003 then armAlpha = 0 end
	_G.AIM_PITCH, _G.AIM_ARMS = smoothPitch, armAlpha

	if aimSync then
		local now = os.clock()
		if now - sentAt > 0.08 and (math.abs(smoothPitch - sentPitch) > 0.025 or wants ~= sentArms) then
			sentAt, sentPitch, sentArms = now, smoothPitch, wants
			aimSync:FireServer(smoothPitch, wants)
		end
	end

	local equipped = _G.EQUIPPED_WEAPON_SLOT and (_G.INVENTORY or {})[_G.EQUIPPED_WEAPON_SLOT]
	local walkAimZ = equipped and tonumber(equipped.walkAimZ) or nil
	local lift = (wants and walkAimZ and humanoid.MoveDirection.Magnitude > 0.1) and walkAimZ or 0
	walkCompensate += (lift - walkCompensate) * math.min(dt * WALK_AIM_SPEED, 1)
	local motor = getWeaponMotor()
	if motor ~= cachedMotor then
		cachedMotor, cachedBaseC0 = motor, motor and motor.C0 or nil
		walkCompensate = 0
	end
	if cachedMotor and cachedBaseC0 then
		if math.abs(walkCompensate) > 0.001 then
			cachedMotor.C0 = CFrame.new(cachedBaseC0.X, cachedBaseC0.Y, cachedBaseC0.Z + walkCompensate) * cachedBaseC0.Rotation
		else
			cachedMotor.C0 = cachedBaseC0
		end
	end
end)
