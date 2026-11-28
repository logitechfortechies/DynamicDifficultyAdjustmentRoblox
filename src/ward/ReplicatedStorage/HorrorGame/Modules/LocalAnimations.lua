-- LocalAnimations
--
-- Plays animations from KeyframeSequences stored in this place instead of
-- uploaded asset IDs. Many of the uploaded IDs this game used belong to other
-- accounts, so Roblox refuses to load them ("doesn't have access permission").
-- AnimationClipProvider:RegisterAnimationClip turns a local KeyframeSequence
-- into a session-valid AnimationId with no upload or permission check.
--
-- Usage:
--   LocalAnimations.get("Player/Idle")         -> AnimationId for a local clip
--   LocalAnimations.resolve("rbxassetid://123")  -> local clip if that ID is in
--                                                 Remap, otherwise unchanged
--   LocalAnimations.resolve("local:Weapon/Pistol Aim") -> that local clip
--     (ItemRegistryData uses the "local:" form for all weapon animations)

local AnimationClipProvider = game:GetService("AnimationClipProvider")
local ReplicatedStorage     = game:GetService("ReplicatedStorage")

local LocalAnimations = {}

-- uploaded copies of the clips (AnimIds): used first, so the live game works
local okIds, AnimIds = pcall(require, script.Parent:WaitForChild("AnimIds", 5))
if not okIds or type(AnimIds) ~= "table" then AnimIds = {} end
LocalAnimations.Uploaded = AnimIds

local FOLDERS = {
	Player = function() return ReplicatedStorage:WaitForChild("PlayerAnimSaves", 10) end,
	Zombie = function()
		local zws = ReplicatedStorage:WaitForChild("ZombieWaveSystemV1", 10)
		return zws and zws:WaitForChild("AnimSaves", 10)
	end,
	Weapon = function() return ReplicatedStorage:WaitForChild("WeaponAnimSaves", 10) end,
}

-- Old uploaded IDs that this experience can't load -> local clip to use instead.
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

local cache = {}

function LocalAnimations.get(path)
	if type(path) ~= "string" then return nil end
	local cached = cache[path]
	if cached ~= nil then return cached or nil end
	local uploaded = AnimIds[path]
	if type(uploaded) == "table" then uploaded = uploaded.id end
	if type(uploaded) == "string" and uploaded:match("%d+") then
		cache[path] = uploaded
		return uploaded
	end

	local folderName, clipName = path:match("^(%w+)/(.+)$")
	local getFolder = folderName and FOLDERS[folderName]
	local folder = getFolder and getFolder()
	-- Any AnimationClip works: KeyframeSequence or the newer CurveAnimation.
	local kfs = nil
	if folder then
		for _, child in ipairs(folder:GetChildren()) do
			if child.Name == clipName and child:IsA("AnimationClip") then
				kfs = child
				break
			end
		end
	end

	local id = false
	if kfs then
		local ok, result = pcall(function()
			return AnimationClipProvider:RegisterAnimationClip(kfs)
		end)
		if ok and result then
			id = result
		else
			warn("[LocalAnimations] Could not register " .. path .. ": " .. tostring(result))
		end
	else
		warn("[LocalAnimations] Missing clip " .. path)
	end
	cache[path] = id
	return id or nil
end

function LocalAnimations.resolve(animId)
	if type(animId) ~= "string" then return animId end
	if animId:sub(1, 6) == "local:" then
		return LocalAnimations.get(animId:sub(7)) or "rbxassetid://0"
	end
	local num = animId:match("(%d+)%s*$")
	local path = num and LocalAnimations.Remap[num]
	if path then
		return LocalAnimations.get(path) or animId
	end
	return animId
end

return LocalAnimations
