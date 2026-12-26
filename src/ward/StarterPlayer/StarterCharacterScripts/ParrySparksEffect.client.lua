--!nocheck
-- ParrySparksEffect (LocalScript, StarterCharacterScripts, all places: keep identical) - rebuilt Dec 23 2026
-- What a parry looks like where it happens. With a blade or a bar in the hand steel meets it: sparks. With bare hands
-- there are none: cloth, dust and two bodies jarred apart. (It used to be 62 sparks and a lamp whatever you held.)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local character = player.Character or player.CharacterAdded:Wait()
local HG = ReplicatedStorage:WaitForChild("HorrorGame", 10)
local parrySuccess = HG:WaitForChild("Remotes", 10):WaitForChild("ParrySuccess", 10)
local ImpactFx = require(HG:WaitForChild("Modules"):WaitForChild("ImpactFx"))

local function nearest(pos)
	local best, bd = nil, 9
	local f = workspace:FindFirstChild("Enemies")
	for _, m in ipairs(f and f:GetChildren() or {}) do
		local r, h = m:FindFirstChild("HumanoidRootPart"), m:FindFirstChildOfClass("Humanoid")
		if r and h and h.Health > 0 then
			local d = (r.Position - pos).Magnitude
			if d < bd then best, bd = m, d end
		end
	end
	return best
end

parrySuccess.OnClientEvent:Connect(function()
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local foe = nearest(root.Position)
	local fr = foe and foe:FindFirstChild("HumanoidRootPart")
	local dir = fr and (fr.Position - root.Position) or root.CFrame.LookVector
	dir = Vector3.new(dir.X, 0, dir.Z)
	dir = dir.Magnitude > 0.1 and dir.Unit or root.CFrame.LookVector
	local hand = character:FindFirstChild("LeftLowerArm") or character:FindFirstChild("Left Arm") or root
	local at = hand.Position + dir * 0.7
	local steel = character:FindFirstChild("MeleeWeapon") ~= nil
	if steel then
		ImpactFx.world(at, (-dir + Vector3.yAxis).Unit, nil, 1.6, { surface = "metal", noHole = true, silent = true })
	else
		ImpactFx.world(at, (-dir + Vector3.yAxis * 0.6).Unit, nil, 1.4, { surface = "cloth", noHole = true, silent = true })
	end
	-- it is thrown off its line; so are you, a little
	if foe and _G.TLN_PredictHit then
		local arm = foe:FindFirstChild("Right Arm") or foe:FindFirstChild("RightLowerArm") or fr
		_G.TLN_PredictHit(arm, arm.Position - dir * 0.4 - Vector3.new(0, 0.6, 0), (dir + Vector3.yAxis * 0.5).Unit, 1.7)
	end
	if _G.BodyDip then _G.BodyDip(2.2) end
	if _G.TriggerCameraShake then _G.TriggerCameraShake(0.38, 0.16) end
	if _G.AddCameraRecoil then _G.AddCameraRecoil(math.rad(1.2), math.rad(1.4)) end
end)
