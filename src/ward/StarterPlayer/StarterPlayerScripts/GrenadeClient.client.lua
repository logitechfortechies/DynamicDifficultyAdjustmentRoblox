--!nocheck
-- GrenadeClient (client, match place) - Nov 23 2026
-- _G.ThrowGrenade(): MeleeController calls it when [G] has nothing staggered to grab and the player
-- carries a grenade (player attribute Grenades, kept by DestructionService). Throws along the camera's
-- aim; the server checks, spends the grenade and owns the physics and the blast.
local RS = game:GetService("ReplicatedStorage")
local HG = RS:WaitForChild("HorrorGame")
if not require(HG:WaitForChild("Modules"):WaitForChild("PlaceConfig")).isMatch() then return end

local Players = game:GetService("Players")
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local remote = HG:WaitForChild("Remotes"):WaitForChild("ThrowGrenade", 60)
if not remote then return end

local throwAnimId
do
	local ok, ids = pcall(require, HG.Modules:WaitForChild("AnimIds", 10))
	if ok and type(ids) == "table" then
		for k, v in pairs(ids) do
			if type(k) == "string" and k:find("Player") and k:find("Throw") and type(v) == "table" and v.id then throwAnimId = v.id break end
		end
	end
end

local last = 0
-- the AK-12 with the GP-34 under it: no throw, the launcher kicks (DestructionService flies the grenade)
local Attach = require(HG.Modules:WaitForChild("WeaponAttachments"))
local function launcherUp()
	for _, m in ipairs(player.Character and player.Character:GetChildren() or {}) do
		local id = m:GetAttribute("_TLNServerWeapon") and m:GetAttribute("Hidden") ~= true and m:GetAttribute("WeaponId")
		if id == "AK12M" then return true end -- (Jan 2 2027) here it is part of the gun
		if id == "AK12" then return Attach.fitted(Attach.setFor(player, "AK12"), "grip") == "GPL" end
	end
	return false
end
local thump = Instance.new("Sound")
thump.SoundId, thump.Volume, thump.PlaybackSpeed, thump.Parent = "rbxassetid://9118173988", 0.55, 1.5, script
_G.ThrowGrenade = function(posed) -- posed: the arm is thrown by ItemHands already
	if os.clock() - last < (launcherUp() and 1.7 or 1.1) then return false end
	if (player:GetAttribute("Grenades") or 0) <= 0 then return false end
	last = os.clock()
	local dir = camera.CFrame.LookVector
	dir = Vector3.new(dir.X, math.clamp(dir.Y, -0.4, 0.8), dir.Z)
	local gl = launcherUp()
	if gl then dir = camera.CFrame.LookVector end
	remote:FireServer(dir)
	if gl then
		thump:Play()
		if _G.HandWork and _G.IS_ADS ~= true and (player:GetAttribute("Grenades") or 0) > 1 then -- the next round goes in
			task.delay(0.22, function() if _G.IS_RELOADING ~= true then pcall(_G.HandWork, "round40", nil, 1.35) end end)
		end
		if _G.ShowHint then pcall(_G.ShowHint, "GRENADES LEFT  -  " .. math.max(0, (player:GetAttribute("Grenades") or 1) - 1), "info") end
		return true
	end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if animator and throwAnimId and not posed then
		pcall(function()
			local a = Instance.new("Animation")
			a.AnimationId = throwAnimId
			local tr = animator:LoadAnimation(a)
			tr.Priority = Enum.AnimationPriority.Action2
			tr:Play(0.05, 1, 1.4)
		end)
	end
	if _G.ShowHint then pcall(_G.ShowHint, "GRENADE OUT  -  " .. math.max(0, (player:GetAttribute("Grenades") or 1) - 1) .. " LEFT", "info") end
	return true
end

-- (rifles 1) Dec 25 2026

-- (gear 1) Dec 26 2026

-- (ak12m 1) Jan 2 2027
