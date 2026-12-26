--!nocheck
-- KickController (LocalScript, StarterCharacterScripts, all places: keep identical) - rebuilt Dec 23 2026
-- [E] on a staggered body. The server says yes (KickFeedback) and lands the kick KICK_AT later; meanwhile you turn to
-- it, step into range and drive the foot in. (It used to teleport you to 3.5 studs and set your WalkSpeed itself.)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local character = player.Character or player.CharacterAdded:Wait()
local humanoid = character:WaitForChild("Humanoid", 10)
local animator = humanoid:WaitForChild("Animator", 10)
local hrp = character:WaitForChild("HumanoidRootPart", 10)
local HG = ReplicatedStorage:WaitForChild("HorrorGame", 10)
local remotes = HG:WaitForChild("Remotes", 10)
local kickFeedback = remotes:WaitForChild("KickFeedback", 10)

local KICK_AT = 0.28      -- EnemyBrain: config.KickWindup
local STAND = 3.2         -- studs between you and it when the foot lands
local STEP = 0.24         -- seconds of the step in
local LENGTH = 0.7

local kickTrack
do
	local LocalAnimations = require(HG:WaitForChild("Modules"):WaitForChild("LocalAnimations"))
	local a = Instance.new("Animation")
	a.AnimationId = LocalAnimations.get("Player/Kick") or "rbxassetid://84651855735204"
	kickTrack = animator:LoadAnimation(a)
	kickTrack.Priority = Enum.AnimationPriority.Action4
	kickTrack.Looped = false
end

_G.IS_KICKING = false
_G.KICK_TARGET_MODEL = nil

local function drive(v, seconds)
	local old = hrp:FindFirstChild("KickDrive")
	if old then old:Destroy() end
	local att = hrp:FindFirstChild("KickDriveAtt")
	if not att then
		att = Instance.new("Attachment")
		att.Name = "KickDriveAtt"
		att.Parent = hrp
	end
	local lv = Instance.new("LinearVelocity")
	lv.Name = "KickDrive"
	lv.Attachment0 = att
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	lv.PrimaryTangentAxis, lv.SecondaryTangentAxis = Vector3.xAxis, Vector3.zAxis
	lv.PlaneVelocity = Vector2.new(v.X, v.Z)
	lv.ForceLimitMode = Enum.ForceLimitMode.Magnitude
	lv.MaxForce = 60000
	lv.Parent = hrp
	task.delay(seconds, function() if lv.Parent then lv:Destroy() end end)
end

local token = 0
kickFeedback.OnClientEvent:Connect(function(model)
	if _G.CancelReload then _G.CancelReload() end
	token += 1
	local my = token
	local target = (typeof(model) == "Instance" and model) or _G.KICK_TARGET_MODEL
	local root = target and target:FindFirstChild("HumanoidRootPart")
	local dir = hrp.CFrame.LookVector
	if root then
		local flat = Vector3.new(root.Position.X - hrp.Position.X, 0, root.Position.Z - hrp.Position.Z)
		if flat.Magnitude > 0.1 then
			dir = flat.Unit
			local gap = math.clamp(flat.Magnitude - STAND, -1.6, 4.5)
			if math.abs(gap) > 0.15 then drive(dir * (gap / STEP), STEP) end
		end
	end
	_G.IS_KICKING = true
	_G.MELEE_FACE_YAW = math.atan2(-dir.X, -dir.Z)
	if _G.AddBreath then _G.AddBreath(0.06) end
	if kickTrack.IsPlaying then kickTrack:Stop(0) end
	kickTrack:Play(0.06, 1, 1)
	local len = kickTrack.Length > 0.1 and kickTrack.Length or LENGTH

	task.delay(KICK_AT, function()
		if my ~= token or not hrp.Parent then return end
		-- the foot stops in the body for a moment, and you feel it
		if root and root.Parent and (root.Position - hrp.Position).Magnitude < 6.5 then
			kickTrack:AdjustSpeed(0)
			task.delay(0.08, function() if kickTrack.IsPlaying then kickTrack:AdjustSpeed(1) end end)
			if _G.AddCameraRecoil then _G.AddCameraRecoil(math.rad(1.6), (math.random() - 0.5) * math.rad(2)) end
			if _G.TriggerCameraShake then _G.TriggerCameraShake(0.4, 0.18) end
			if _G.BodyDip then _G.BodyDip(1.4) end
		end
	end)
	task.delay(len, function()
		if my ~= token then return end
		_G.IS_KICKING = false
		_G.MELEE_FACE_YAW = nil
		_G.WEAPON_ANIM_DIRTY = true
	end)
end)
