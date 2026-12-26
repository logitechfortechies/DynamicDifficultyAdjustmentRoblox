
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local player    = Players.LocalPlayer
local character = player.Character or player.CharacterAdded:Wait()
local humanoid  = character:WaitForChild("Humanoid", 10)
local animator  = humanoid:WaitForChild("Animator", 10)
local hrp       = character:WaitForChild("HumanoidRootPart", 10)

local remotes    = ReplicatedStorage:WaitForChild("HorrorGame", 10):WaitForChild("Remotes", 10)
local kickFeedback     = remotes:WaitForChild("KickFeedback", 10)
local playerKickRequest = remotes:WaitForChild("PlayerKickRequest", 10)

local AnimationClipProvider = game:GetService("AnimationClipProvider")

local KICK_DURATION = 0.7

-- Load the kick animation from the KeyframeSequence stored in the character
local kickTrack
do
	-- AnimSaves lives in ReplicatedStorage (one shared copy) rather than inside
	-- every character, which kept ~4,100 instances replicating per player.
	local animSaves = ReplicatedStorage:FindFirstChild("PlayerAnimSaves")
		 or character:FindFirstChild("AnimSaves")
	local kickSeq = animSaves and animSaves:FindFirstChild("Kick")
	-- the uploaded kick (AnimIds) first, the local clip as the Studio fallback
	local okLA, LocalAnimations = pcall(require, ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("LocalAnimations"))
	local kickId = okLA and LocalAnimations.get("Player/Kick") or nil

	if kickId then
		local kickAnim = Instance.new("Animation")
		kickAnim.AnimationId = kickId
		kickTrack = animator:LoadAnimation(kickAnim)
	elseif kickSeq and kickSeq:IsA("KeyframeSequence") then
		local animId = AnimationClipProvider:RegisterAnimationClip(kickSeq)
		local kickAnim = Instance.new("Animation")
		kickAnim.AnimationId = animId
		kickTrack = animator:LoadAnimation(kickAnim)
	else
		-- Fallback: try registered ID from edit-time registration
		local kickAnim = Instance.new("Animation")
		kickAnim.AnimationId = "rbxassetid://84651855735204"
		kickTrack = animator:LoadAnimation(kickAnim)
	end
end

kickTrack.Priority = Enum.AnimationPriority.Action3
kickTrack.Looped = false

_G.IS_KICKING = false

_G.KICK_TARGET_MODEL = nil

kickFeedback.OnClientEvent:Connect(function()

	if _G.CancelReload then _G.CancelReload() end

	if kickTrack.IsPlaying then kickTrack:Stop(0) end
	kickTrack.TimePosition = 0

	local targetModel = _G.KICK_TARGET_MODEL
	local enemyRoot = targetModel and targetModel:FindFirstChild("HumanoidRootPart")

	if enemyRoot then

		local toPlayer = (hrp.Position - enemyRoot.Position)
		local flatDir = Vector3.new(toPlayer.X, 0, toPlayer.Z)
		if flatDir.Magnitude > 0.1 then
			flatDir = flatDir.Unit
		else
			flatDir = enemyRoot.CFrame.LookVector * -1
		end

		local kickDist = 3.5
		local targetPos = enemyRoot.Position + flatDir * kickDist
		targetPos = Vector3.new(targetPos.X, hrp.Position.Y, targetPos.Z)

		hrp.CFrame = CFrame.new(targetPos, Vector3.new(enemyRoot.Position.X, targetPos.Y, enemyRoot.Position.Z))
	end

	_G.IS_KICKING = true
	humanoid.WalkSpeed = 0
	humanoid.JumpPower = 0

	kickTrack:Play(0.05, 1, 1)

	local kickLen = (kickTrack.Length > 0.1) and kickTrack.Length or KICK_DURATION
	task.delay(kickLen, function()
		_G.IS_KICKING = false

		if not _G.IS_KICKING then
			local baseSpeed = _G.IS_SPRINTING and 20 or 14
			humanoid.WalkSpeed = baseSpeed
			humanoid.JumpPower = 50
		end
	end)
end)
