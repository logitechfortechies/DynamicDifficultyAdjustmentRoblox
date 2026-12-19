-- AvatarService
--
-- Manages player avatar rig mode across BOTH R15 (modern 3D layered clothing + UGC bundles)
-- and Classic R6, with automatic R6 fallback whenever R15 cannot be loaded:
--   * Player setting `AvatarRigMode` (Settings -> AVATAR & RIG, persisted via TLN_Settings_v1):
--       0 = AUTO (R15 · R6 FALLBACK): uses player's native Roblox rig (R15 or R6)
--       1 = R15 (MODERN): ensures R15 rig, falling back cleanly to R6 if unavailable
--       2 = R6 (CLASSIC): spawns player as Classic R6 dressed with their Roblox avatar
--                         (falling back to ServerStorage.R6StarterCharacterBackup if offline)
--   * Experience-level override attribute on ReplicatedStorage.HorrorGame:
--       ForceRigMode = "R15" | "R6" | "AUTO" (optional Studio override for the developer)
--   * Strips heavy particles/lights/sounds and physics touch/collision from avatar accessories.

local Players          = game:GetService("Players")
local RS               = game:GetService("ReplicatedStorage")
local ServerStorage    = game:GetService("ServerStorage")
local StarterPlayer    = game:GetService("StarterPlayer")
local DataStoreService = game:GetService("DataStoreService")

local HG      = RS:WaitForChild("HorrorGame")
local Remotes = HG:WaitForChild("Remotes")
local Modules = HG:WaitForChild("Modules")

local IS_LOBBY = false
pcall(function()
	local pc = require(Modules:WaitForChild("PlaceConfig", 5))
	IS_LOBBY = pc.isLobby()
end)

local rigChangeRem = Remotes:FindFirstChild("AvatarRigChange")
if not rigChangeRem then
	rigChangeRem = Instance.new("RemoteEvent")
	rigChangeRem.Name = "AvatarRigChange"
	rigChangeRem.Parent = Remotes
end

local settingsStore = nil
pcall(function()
	settingsStore = DataStoreService:GetDataStore("TLN_Settings_v1")
end)

local BODY_PARTS   = { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
local DEFAULT_FACE = "rbxasset://textures/face.png"

local descriptions = {} -- player -> HumanoidDescription | false
local rigPref      = {} -- player -> 0 (Auto) | 1 (R15) | 2 (R6)
local swapping     = {} -- player -> boolean (re-entrancy guard)
local lastSwapAt   = {} -- player -> os.clock()

local function getDescription(player)
	local cached = descriptions[player]
	if cached ~= nil then return cached or nil end
	local desc = nil
	if player.UserId > 0 then
		local ok, result = pcall(function()
			return Players:GetHumanoidDescriptionFromUserId(player.UserId)
		end)
		if ok then
			desc = result
		else
			warn("[AvatarService] Could not load avatar for " .. player.Name .. ": " .. tostring(result))
		end
	end
	descriptions[player] = desc or false
	return desc
end

local function loadSavedRigPref(player)
	if rigPref[player] ~= nil then return rigPref[player] end
	local mode = 0
	if settingsStore and player.UserId > 0 then
		local ok, saved = pcall(function()
			return settingsStore:GetAsync("u_" .. player.UserId)
		end)
		if ok and type(saved) == "table" and type(saved.AvatarRigMode) == "number" then
			mode = math.clamp(math.floor(saved.AvatarRigMode + 0.5), 0, 2)
		end
	end
	rigPref[player] = mode
	player:SetAttribute("AvatarRigMode", mode)
	return mode
end

-- Returns desired HumanoidRigType ("R15" | "R6") or nil for AUTO (keep native Roblox spawn rig)
local function resolveDesiredRig(player)
	local forceAttr = tostring(HG:GetAttribute("ForceRigMode") or ""):upper()
	if forceAttr == "R6" then return Enum.HumanoidRigType.R6 end
	if forceAttr == "R15" then return Enum.HumanoidRigType.R15 end

	local pref = rigPref[player]
	if pref == nil then pref = loadSavedRigPref(player) end
	if pref == 2 then return Enum.HumanoidRigType.R6 end
	if pref == 1 then return Enum.HumanoidRigType.R15 end
	return nil -- AUTO: use native Roblox rig (R15 with 3D clothing, or R6 fallback)
end

-- Remove the survivor gear meshes welded inside R6 starter body parts.
local function stripGear(char)
	for _, name in ipairs(BODY_PARTS) do
		local part = char:FindFirstChild(name)
		if part then
			for _, child in ipairs(part:GetChildren()) do
				if child:IsA("BasePart") then child:Destroy() end
			end
		end
	end
end

-- Keep avatar accessories lightweight: strip particles/lights/sounds and disable physics touch/collision.
local function sanitizeAccessories(char)
	for _, obj in ipairs(char:GetChildren()) do
		if obj:IsA("Accoutrement") then
			for _, d in ipairs(obj:GetDescendants()) do
				if d:IsA("BasePart") then
					d.CanCollide = false
					d.CanTouch = false
					d.Massless = true
				elseif d:IsA("ParticleEmitter") or d:IsA("Fire") or d:IsA("Smoke") or d:IsA("Sparkles")
					or d:IsA("Light") or d:IsA("Sound") then
					d:Destroy()
				end
			end
		end
	end
end

local function ensureFace(char)
	local head = char:FindFirstChild("Head")
	if head and not head:FindFirstChildOfClass("Decal") then
		local face = Instance.new("Decal")
		face.Name = "face"
		face.Texture = DEFAULT_FACE
		face.Face = Enum.NormalId.Front
		face.Parent = head
	end
end

local function copyStarterCharacterScripts(char)
	local scs = StarterPlayer:FindFirstChild("StarterCharacterScripts")
	if not scs then return end
	for _, item in ipairs(scs:GetChildren()) do
		if not char:FindFirstChild(item.Name) then
			item:Clone().Parent = char
		end
	end
end

local function buildR6FallbackModel(player)
	local backup = ServerStorage:FindFirstChild("R6StarterCharacterBackup")
	if backup and backup:IsA("Model") then
		local m = backup:Clone()
		m.Name = player.Name
		m:SetAttribute("_TLNCustomStarter", true)
		return m
	end
	local blank = Instance.new("HumanoidDescription")
	local ok, m = pcall(function()
		return Players:CreateHumanoidModelFromDescription(blank, Enum.HumanoidRigType.R6)
	end)
	blank:Destroy()
	if ok and m then
		m.Name = player.Name
		return m
	end
	return nil
end

local function swapPlayerRig(player, wantRig, savedCF)
	if swapping[player] or not player.Parent then return false end
	swapping[player] = true

	local built = nil
	local appliedTag = nil
	local desc = getDescription(player)

	-- Attempt requested rig (R15 or R6) using player's HumanoidDescription
	if desc then
		local okM, mod = pcall(function()
			return Players:CreateHumanoidModelFromDescription(desc:Clone(), wantRig)
		end)
		if okM and mod then
			built = mod
			appliedTag = (wantRig == Enum.HumanoidRigType.R15) and "R15" or "R6"
		else
			warn(("[AvatarService] CreateHumanoidModelFromDescription(%s) failed for %s: %s — falling back to R6"):format(
				tostring(wantRig), player.Name, tostring(mod)
			))
		end
	end

	-- Guaranteed R6 fallback whenever R15 fails OR R6 description build fails (guests / offline Studio)
	if not built then
		built = buildR6FallbackModel(player)
		appliedTag = "R6"
	end

	if not built then
		swapping[player] = false
		return false
	end

	built.Name = player.Name
	built:SetAttribute("_TLNRigApplied", appliedTag)

	local hum = built:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = StarterPlayer.CharacterWalkSpeed
		hum.UseJumpPower = StarterPlayer.CharacterUseJumpPower
		if StarterPlayer.CharacterUseJumpPower then
			hum.JumpPower = StarterPlayer.CharacterJumpPower
		else
			hum.JumpHeight = StarterPlayer.CharacterJumpHeight
		end
	end

	copyStarterCharacterScripts(built)
	sanitizeAccessories(built)
	ensureFace(built)

	local oldChar = player.Character
	if not savedCF and oldChar then
		local oldHrp = oldChar:FindFirstChild("HumanoidRootPart")
		if oldHrp then savedCF = oldHrp.CFrame end
	end

	player.Character = built
	built.Parent = workspace
	if savedCF then
		built:PivotTo(savedCF + Vector3.new(0, 0.25, 0))
	end
	if oldChar and oldChar ~= built and oldChar.Parent then
		oldChar:Destroy()
	end

	-- If R6 backup starter was used and a description is available, apply clothes/face safely
	if built:GetAttribute("_TLNCustomStarter") == true and desc and hum then
		local okA = pcall(function() hum:ApplyDescription(desc:Clone()) end)
		if okA and built.Parent then
			stripGear(built)
			sanitizeAccessories(built)
			ensureFace(built)
		end
	end

	player:SetAttribute("ActiveRigType", appliedTag)
	task.delay(0.35, function()
		swapping[player] = false
	end)
	return true
end

local function dress(player, char)
	local hum = char:WaitForChild("Humanoid", 10)
	if not hum then return end
	if not char:IsDescendantOf(workspace) then
		char.AncestryChanged:Wait()
		if not char:IsDescendantOf(workspace) then return end
	end

	-- Check whether player's selected rig mode (or developer ForceRigMode) requires swapping rigs
	local wantRig = resolveDesiredRig(player)
	if wantRig and hum.RigType ~= wantRig and not char:GetAttribute("_TLNRigApplied") then
		local hrp = char:FindFirstChild("HumanoidRootPart")
		local cf = hrp and hrp.CFrame or nil
		if swapPlayerRig(player, wantRig, cf) then
			return
		end
		-- If swap failed completely, fall through and dress current character safely!
	end

	player:SetAttribute("ActiveRigType", hum.RigType == Enum.HumanoidRigType.R15 and "R15" or "R6")

	-- R15 players spawn with their full Roblox avatar (including 3D Layered Clothing & UGC bundles!);
	-- only apply description if a bare custom R15 StarterCharacter was used, then sanitize accessories.
	if hum.RigType == Enum.HumanoidRigType.R15 then
		if char:GetAttribute("_TLNCustomStarter") == true then
			local desc = getDescription(player)
			if desc then pcall(function() hum:ApplyDescription(desc:Clone()) end) end
		end
		if char.Parent then
			sanitizeAccessories(char)
			ensureFace(char)
		end
		return
	end

	-- Classic R6 rig dressing
	if char:GetAttribute("_TLNRigApplied") == "R6" and char:GetAttribute("_TLNCustomStarter") ~= true then
		sanitizeAccessories(char)
		ensureFace(char)
		return
	end

	local desc = getDescription(player)
	if not desc then return end -- keep built-in survivor gear fallback
	local ok, err = pcall(function()
		hum:ApplyDescription(desc:Clone())
	end)
	if not ok then
		warn("[AvatarService] ApplyDescription failed for " .. player.Name .. ": " .. tostring(err))
		return
	end
	if char.Parent then
		stripGear(char)
		sanitizeAccessories(char)
		ensureFace(char)
	end
end

-- Live rig switch from SettingsController ("Avatar Rig Type": 0=Auto, 1=R15, 2=R6)
rigChangeRem.OnServerEvent:Connect(function(player, modeRaw)
	if type(modeRaw) ~= "number" then return end
	local mode = math.clamp(math.floor(modeRaw + 0.5), 0, 2)
	local prev = rigPref[player]
	rigPref[player] = mode
	player:SetAttribute("AvatarRigMode", mode)
	if prev == mode then return end

	-- In Lobby, swap immediately in-place (unless inside Potion Roulette match); in Ward, apply on next spawn
	if not IS_LOBBY then return end
	if player:GetAttribute("InPotionRoulette") == true then return end
	local now = os.clock()
	if lastSwapAt[player] and now - lastSwapAt[player] < 1.25 then return end
	lastSwapAt[player] = now

	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 then return end
	local savedCF = hrp and hrp.CFrame or nil

	local wantRig = resolveDesiredRig(player)
	if wantRig == nil then
		-- AUTO selected: restore native Roblox rig via LoadCharacter + restore position
		if swapping[player] then return end
		swapping[player] = true
		pcall(function()
			player:LoadCharacter()
			local nc = player.Character
			if nc and savedCF then
				nc:WaitForChild("HumanoidRootPart", 5)
				nc:PivotTo(savedCF + Vector3.new(0, 0.25, 0))
			end
		end)
		task.delay(0.35, function() swapping[player] = false end)
	elseif hum.RigType ~= wantRig then
		swapPlayerRig(player, wantRig, savedCF)
	end
end)

local function onPlayerAdded(player)
	task.spawn(loadSavedRigPref, player)
	player.CharacterAdded:Connect(function(char)
		task.spawn(dress, player, char)
	end)
	if player.Character then task.spawn(dress, player, player.Character) end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in ipairs(Players:GetPlayers()) do onPlayerAdded(p) end
Players.PlayerRemoving:Connect(function(p)
	descriptions[p] = nil
	rigPref[p] = nil
	swapping[p] = nil
	lastSwapAt[p] = nil
end)

print("[AvatarService] Active (R15 / Classic R6 toggle + automatic R6 fallback).")
