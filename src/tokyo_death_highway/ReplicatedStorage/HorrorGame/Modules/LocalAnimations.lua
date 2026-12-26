-- LocalAnimations
--
-- Rig-aware animation resolver supporting BOTH R15 (players) and R6 (NPCs,
-- zombies, bosses, and R6 player fallback):
--   * R6 clips:  AnimIds (published) -> local PlayerAnimSaves / WeaponAnimSaves / ZombieWaveSystemV1.AnimSaves
--   * R15 clips: AnimIdsR15 (published Blender R15 retargets) -> local *AnimSavesR15 -> R6 fallback
--   * "Zombie/*" paths ALWAYS stay R6.
--   * When `rig` is omitted:
--       - On Client: automatically matches Players.LocalPlayer.Character's Humanoid.RigType!
--       - On Server: defaults to R6 (for Allies, Zombies, Bosses) unless a rig/Humanoid/Model is passed.

local AnimationClipProvider = game:GetService("AnimationClipProvider")
local ReplicatedStorage     = game:GetService("ReplicatedStorage")
local Players               = game:GetService("Players")
local RunService            = game:GetService("RunService")

local LocalAnimations = {}

local okIds, AnimIds = pcall(require, script.Parent:WaitForChild("AnimIds", 5))
if not okIds or type(AnimIds) ~= "table" then AnimIds = {} end
LocalAnimations.Uploaded = AnimIds

local r15Mod = script.Parent:FindFirstChild("AnimIdsR15")
local okR15, AnimIdsR15 = false, nil
if r15Mod then
	okR15, AnimIdsR15 = pcall(require, r15Mod)
end
if not okR15 or type(AnimIdsR15) ~= "table" then AnimIdsR15 = {} end
LocalAnimations.UploadedR15 = AnimIdsR15

local FOLDERS = {
	Player = function() return ReplicatedStorage:FindFirstChild("PlayerAnimSaves") or ReplicatedStorage:WaitForChild("PlayerAnimSaves", 5) end,
	Zombie = function()
		local zws = ReplicatedStorage:FindFirstChild("ZombieWaveSystemV1") or ReplicatedStorage:WaitForChild("ZombieWaveSystemV1", 5)
		return zws and (zws:FindFirstChild("AnimSaves") or game:GetService("RunService"):IsServer() and game:GetService("ServerStorage"):FindFirstChild("ZombieAnimSaves")) or nil -- only the server plays them: they do not travel to the players
	end,
	Weapon = function() return ReplicatedStorage:FindFirstChild("WeaponAnimSaves") or ReplicatedStorage:WaitForChild("WeaponAnimSaves", 5) end,
}

local FOLDERS_R15 = {
	Player = function() return ReplicatedStorage:FindFirstChild("PlayerAnimSavesR15") end,
	Weapon = function() return ReplicatedStorage:FindFirstChild("WeaponAnimSavesR15") end,
}

LocalAnimations.Remap = {
	["94226869585705"]  = "Player/Idle",
	["136437868986626"] = "Player/Walk Forward",
	["121663926330113"] = "Player/Walk Left",
	["104692756158893"] = "Player/Walk Right",
	["127608805495876"] = "Player/Sprint",
	["115108432026185"] = "Player/Healing",
	["111733759557100"] = "Player/Pickup",
	["78032042090460"]  = "Player/Sprint Hurt",
	["71317741538121"]  = "Player/Walk Forward Hurt",
	["93408942757589"]  = "Player/Walk Left Hurt",
	["130144087716127"] = "Player/Walk Right Hurt",
	["96873666448441"]  = "Player/Crouch (Idle)",
	["110703237984052"] = "Player/Crouch (Walk)",
	["139875934991845"] = "Player/Parry",
}

local R6_ID_TO_PATH = {}
for path, entry in pairs(AnimIds) do
	local idStr = type(entry) == "table" and entry.id or entry
	local num = type(idStr) == "string" and idStr:match("(%d+)%s*$")
	if num then R6_ID_TO_PATH[num] = path end
end

function LocalAnimations.isR15(rig)
	if rig == Enum.HumanoidRigType.R15 or rig == "R15" or rig == true then return true end
	if rig == Enum.HumanoidRigType.R6 or rig == "R6" or rig == false then return false end
	if typeof(rig) == "Instance" then
		if rig:IsA("Humanoid") then
			return rig.RigType == Enum.HumanoidRigType.R15
		elseif rig:IsA("Model") then
			local hum = rig:FindFirstChildOfClass("Humanoid")
			return hum ~= nil and hum.RigType == Enum.HumanoidRigType.R15
		end
	end
	if RunService:IsClient() then
		local lp = Players.LocalPlayer
		local char = lp and lp.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			return hum.RigType == Enum.HumanoidRigType.R15
		end
	end
	return false
end

local cache = {}

local function lookupUploaded(tbl, path)
	local uploaded = tbl[path]
	if type(uploaded) == "table" then uploaded = uploaded.id end
	if type(uploaded) == "string" and uploaded:match("%d+") then
		return uploaded
	end
	return nil
end

local function registerFromFolder(folderMap, path)
	local folderName, clipName = path:match("^(%w+)/(.+)$")
	local getFolder = folderName and folderMap[folderName]
	local folder = getFolder and getFolder()
	if not folder then return nil end
	local kfs = nil
	for _, child in ipairs(folder:GetChildren()) do
		if child.Name == clipName and child:IsA("AnimationClip") then
			kfs = child
			break
		end
	end
	if not kfs then return nil end
	local ok, result = pcall(function()
		return AnimationClipProvider:RegisterAnimationClip(kfs)
	end)
	if ok and result then return result end
	warn("[LocalAnimations] Could not register " .. path .. ": " .. tostring(result))
	return nil
end

function LocalAnimations.get(path, rig)
	if type(path) ~= "string" then return nil end
	local isZombie = (path:sub(1, 7) == "Zombie/")
	local wantR15 = (not isZombie) and LocalAnimations.isR15(rig)
	local ckey = (wantR15 and "R15:" or "R6:") .. path
	local cached = cache[ckey]
	if cached ~= nil then return cached or nil end

	if wantR15 then
		local r15Id = lookupUploaded(AnimIdsR15, path) or registerFromFolder(FOLDERS_R15, path)
		if r15Id then
			cache[ckey] = r15Id
			return r15Id
		end
	end

	local r6Id = lookupUploaded(AnimIds, path) or registerFromFolder(FOLDERS, path)
	if r6Id then
		cache[ckey] = r6Id
		return r6Id
	end

	warn("[LocalAnimations] Missing clip " .. path)
	cache[ckey] = false
	return nil
end

function LocalAnimations.getBoth(path)
	return LocalAnimations.get(path, "R6"), LocalAnimations.get(path, "R15")
end

function LocalAnimations.resolve(animId, rig)
	if type(animId) ~= "string" then return animId end
	if animId:sub(1, 6) == "local:" then
		return LocalAnimations.get(animId:sub(7), rig) or "rbxassetid://0"
	end
	local num = animId:match("(%d+)%s*$")
	if num then
		local remapPath = LocalAnimations.Remap[num]
		if remapPath then
			return LocalAnimations.get(remapPath, rig) or animId
		end
		if LocalAnimations.isR15(rig) then
			local r6Path = R6_ID_TO_PATH[num]
			if r6Path and r6Path:sub(1, 7) ~= "Zombie/" then
				return LocalAnimations.get(r6Path, "R15") or animId
			end
		end
	end
	return animId
end

return LocalAnimations
