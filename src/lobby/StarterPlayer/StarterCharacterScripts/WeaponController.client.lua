local Players = game:GetService("Players")
local Keybinds = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("Keybinds")) -- Settings > CONTROLS
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage2 = game:GetService("ReplicatedStorage")
local _ItemRegistry = nil
local function getItemRegistry()
	if _ItemRegistry then return _ItemRegistry end
	local ok, reg = pcall(require, ReplicatedStorage2:WaitForChild("HorrorGame", 10):WaitForChild("Modules", 10):WaitForChild("ItemRegistry", 10))
	if ok then _ItemRegistry = reg end
	return _ItemRegistry
end
-- gunsmith tune-ups (WeaponUpgrades): the same numbers WeaponServer uses
local _WeaponUpgrades = nil
local function getWeaponUpgrades()
	if _WeaponUpgrades then return _WeaponUpgrades end
	local mod = ReplicatedStorage2:WaitForChild("HorrorGame", 10):WaitForChild("Modules", 10):WaitForChild("WeaponUpgrades", 10)
	local ok, wu = pcall(require, mod)
	if ok then _WeaponUpgrades = wu end
	return _WeaponUpgrades
end
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("HorrorGame", 10):WaitForChild("Remotes", 10)
local fireWeaponEvent = remotes:WaitForChild("FireWeapon", 10)
if not fireWeaponEvent then
end
local equippedSlot = nil
local equippedModel = nil
local equippedHandle = nil
local aimTrack = nil
local shootAimTrack = nil
local reloadTrack = nil
local pumpTrack   = nil
local startReloadTrack = nil
local endReloadTrack = nil
local lastShotAt = 0
local isReloading = false
local reloadToken = 0
local reloadSessionSlot = nil  
local isHoldingFire = false
local blankPlayedThisPress = false
_G.WEAPON_HOTKEYS = _G.WEAPON_HOTKEYS or {}
_G.IS_AIMING = false
_G.IS_RELOADING = false
local soundPool = {}
local activeReloadSound = nil  
local soundPoolParent = nil
local function getSoundPoolParent()
	if soundPoolParent and soundPoolParent.Parent then return soundPoolParent end
	soundPoolParent = player:WaitForChild("PlayerGui", 10)
	return soundPoolParent
end
local function isValidSoundId(soundId)
	return soundId and soundId ~= "" and soundId ~= "rbxassetid://" and soundId ~= "rbxassetid://0"
end
local function prewarmSound(soundId)
	if not isValidSoundId(soundId) then return end
	if soundPool[soundId] then return end
	local s = Instance.new("Sound")
	s.SoundId  = soundId
	s.Volume   = 0
	s.Parent   = getSoundPoolParent()
	if not s.IsLoaded then
		s.Loaded:Wait()
	end
	s.Volume = 0
	soundPool[soundId] = s
end
_G.PrewarmWeaponSounds = function(item)
	if not item then return end
	task.spawn(function()
		local ids = {item.fireSoundId, item.emptySoundId, item.reloadSoundId, item.equipSoundId, item.startReloadSoundId, item.endReloadSoundId}
		for _, id in ipairs(ids) do
			if isValidSoundId(id) then
				pcall(prewarmSound, id)
			end
		end
	end)
end
local function playOneShot(parent, soundId, volume)
	if not isValidSoundId(soundId) then return end
	local sound = Instance.new("Sound")
	sound.SoundId  = soundId
	sound.Volume   = volume or 1
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.Parent = (parent and parent.Parent) and parent or getSoundPoolParent()
	sound:Play()
	task.delay(4, function()
		if sound.Parent then sound:Destroy() end
	end)
end
local function pushHUD(item)
	if _G.UpdateWeaponHUD then
		_G.UpdateWeaponHUD(item)
	end
end
local function clearHUD()
	if _G.UpdateWeaponHUD then
		_G.UpdateWeaponHUD(nil)
	end
end
local function getSelectedItem()
	local slot = _G.SelectedInventorySlot or 1
	local inv = _G.INVENTORY or {}
	return slot, inv[slot]
end
local function safeStop(track, fadeTime)
	if track and track.IsPlaying then
		track:Stop(fadeTime or 0.08)
	end
end
local function safeDestroy(track)
	if track then
		track:Destroy()
	end
end
-- Swaps blocked uploaded animation IDs for local clips (see LocalAnimations).
local LocalAnimations = require(game:GetService("ReplicatedStorage")
	:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("LocalAnimations"))

local function loadActionTrack(animator, animId, looped)
	if not animator or not animId or animId == "" or animId == "rbxassetid://0" then
		return nil
	end
	local anim = Instance.new("Animation")
	anim.AnimationId = LocalAnimations.resolve(animId)
	local track = animator:LoadAnimation(anim)
	track.Priority = Enum.AnimationPriority.Action2
	track.Looped = looped == true
	return track
end
local function prewarmWeaponAnims(item)
	if not item then return end
	local ids = {
		item.equipAnimId, item.aimingId, item.shootAimId,
		item.reloadAnimId, item.pumpAnimId, item.startReloadAnimId, item.endReloadAnimId,
		item.idleAnimId, item.weaponSprintId,

		item.WalkForwardAnimID, item.WalkFowardAnimID,
		item.WalkBackAnimID, item.WalkBackwardAnimID,
		item.WalkLeftAnimID, item.WalkRightAnimID,
		item.walkForwardAnimId, item.walkFowardAnimId,
		item.walkBackAnimId, item.walkBackwardAnimId,
		item.walkLeftAnimId, item.walkRightAnimId,
		item.weaponWalkFwdId, item.weaponWalkBackId,
		item.weaponWalkLeftId, item.weaponWalkRightId,

		item.CrouchIdleAnimID, item.CrouchForwardAnimID, item.CrouchFowardAnimID,
		item.CrouchBackAnimID, item.CrouchBackwardAnimID,
		item.CrouchLeftAnimID, item.CrouchRightAnimID,
		item.crouchIdleAnimId, item.crouchForwardAnimId, item.crouchFowardAnimId,
		item.crouchBackAnimId, item.crouchBackwardAnimId,
		item.crouchLeftAnimId, item.crouchRightAnimId,
		item.weaponCrouchIdleAnimId, item.weaponCrouchFwdId, item.weaponCrouchBackId,
		item.weaponCrouchLeftId, item.weaponCrouchRightId,
	}
	local anims = {}
	for _, id in ipairs(ids) do
		if id and id ~= "" and id ~= "rbxassetid://0" and id ~= "rbxassetid://" then
			local a = Instance.new("Animation")
			a.AnimationId = LocalAnimations.resolve(id)
			table.insert(anims, a)
		end
	end
	if #anims == 0 then return end

	ContentProvider:PreloadAsync(anims)
	for _, a in ipairs(anims) do a:Destroy() end
end
local WEAPON_REGISTRY_KEYS = {
	"ammoId", "shellReload", "reloadTime", "magazineSize",
	"fireSoundId", "reloadSoundId", "emptySoundId", "equipSoundId",
	"aimingId", "shootAimId", "reloadAnimId", "equipAnimId",
	"idleAnimId", "weaponSprintId",
	"WalkForwardAnimID", "WalkFowardAnimID", "WalkBackAnimID", "WalkBackwardAnimID", "WalkLeftAnimID", "WalkRightAnimID",
	"walkForwardAnimId", "walkFowardAnimId", "walkBackAnimId", "walkBackwardAnimId", "walkLeftAnimId", "walkRightAnimId",
	"weaponWalkForwardAnimId", "weaponWalkFowardAnimId", "weaponWalkFwdId", "weaponWalkBackAnimId", "weaponWalkBackwardAnimId", "weaponWalkBackId", "weaponWalkLeftAnimId", "weaponWalkLeftId", "weaponWalkRightAnimId", "weaponWalkRightId",
	"CrouchIdleAnimID", "CrouchForwardAnimID", "CrouchFowardAnimID", "CrouchBackAnimID", "CrouchBackwardAnimID", "CrouchLeftAnimID", "CrouchRightAnimID",
	"crouchIdleAnimId", "crouchForwardAnimId", "crouchFowardAnimId", "crouchBackAnimId", "crouchBackwardAnimId", "crouchLeftAnimId", "crouchRightAnimId",
	"weaponCrouchIdleAnimId", "weaponCrouchForwardAnimId", "weaponCrouchFowardAnimId", "weaponCrouchFwdId", "weaponCrouchBackAnimId", "weaponCrouchBackwardAnimId", "weaponCrouchBackId", "weaponCrouchLeftAnimId", "weaponCrouchLeftId", "weaponCrouchRightAnimId", "weaponCrouchRightId",
	"pumpSoundId", "pumpAnimId", "pumpAction", "startReloadAnimId", "endReloadAnimId", "startReloadSoundId", "endReloadSoundId", "pellets", "critZones", "spread", "fireMode", "critChance",
	"recoilPitch", "recoilYawMax", "recoilRollMax", "recoilBack", "walkAimZ",
	"ragdollForce",
	"icon", "hudIcon",
	"modelName", -- registry wins, so saved inventories pick up remodelled guns
	"scope", "adsZoom", "hipSpread", "adsSpread", "weaponClass", -- ADS / hipfire
}
local function isWeaponItem(item)
	return item and item.isWeapon == true
end
local isDead = false  -- setado true ao morrer, false ao respawnar

local function isWeaponActionBlocked()
	local character = player.Character
	return isDead == true
		or _G.IS_GRABBED == true
		or player:GetAttribute("IsGrabbed") == true
		or (character and character:GetAttribute("IsGrabbed") == true)
		or (character and character:GetAttribute("Downed") == true)
		or _G.IS_KICKING == true
		or _G.IS_MELEE == true -- mid melee swing / push (MeleeController)
end
local function syncWeaponDataFromRegistry(item)
	if not isWeaponItem(item) then return end
	local reg = getItemRegistry()
	local data = reg and reg.get(item.id or item.weaponId or item.name) or nil
	if not data then return end
	for _, key in ipairs(WEAPON_REGISTRY_KEYS) do
		if data[key] ~= nil then
			item[key] = data[key]
		end
	end
	-- stock stats + this player's tune-ups (never compounds: always from the registry)
	local WU = getWeaponUpgrades()
	if WU then
		local tuned = WU.forPlayer(player, item.id or item.weaponId, data)
		item.damage       = tuned.damage
		item.fireRate     = tuned.fireRate
		item.magazineSize = tuned.magazineSize
		item.reloadTime   = tuned.reloadTime
	end
end
local function getRightHand(character)
	return character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
end
local function destroyWeaponModel()
	local char = player.Character
	if char then
		local hand = getRightHand(char)
		if hand then
			local motor = hand:FindFirstChild("WeaponGrip")
			if motor then motor:Destroy() end
		end
		for _, child in ipairs(char:GetChildren()) do
			if child:GetAttribute("_TLNWeaponModel") == true then
				child:Destroy()
			end
		end
	end
	if equippedModel and equippedModel.Parent then
		equippedModel:Destroy()
	end
	equippedModel = nil
	equippedHandle = nil
end
local function createFallbackWeaponModel()
	local model = Instance.new("Model")
	model.Name = "WeaponModel"
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.25, 0.35, 1.2)
	handle.Color = Color3.fromRGB(35, 35, 40)
	handle.Material = Enum.Material.Metal
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = model
	local muzzle = Instance.new("Attachment")
	muzzle.Name = "Muzzle"
	muzzle.Position = Vector3.new(0, 0, -0.65)
	muzzle.Parent = handle
	return model, handle
end
local function mountWeaponModel(item)
	destroyWeaponModel()
	local character = player.Character
	if not character then return end
	local hand = getRightHand(character)
	if not hand then return end
	local sourceModel = nil
	local horrorGame = ReplicatedStorage:WaitForChild("HorrorGame", 10)
	local folder = horrorGame:FindFirstChild("WeaponModel") or horrorGame:FindFirstChild("WeaponModels")
	if folder and item.modelName then
		sourceModel = folder:FindFirstChild(item.modelName)
	end
	local model, handle
	if sourceModel and sourceModel:IsA("Model") then
		model = sourceModel:Clone()
		handle = model:FindFirstChild("Handle", true) or model:FindFirstChildWhichIsA("BasePart", true)
	elseif sourceModel and sourceModel:IsA("BasePart") then
		local part = sourceModel:Clone()
		local wrapper = Instance.new("Model")
		wrapper.Name = item.modelName or "WeaponModel"
		part.Name = "Handle"
		part.Parent = wrapper
		model = wrapper
		handle = part
	else
		model, handle = createFallbackWeaponModel()
	end
	if not model or not handle then return end
	for _, obj in ipairs(model:GetDescendants()) do
		if obj:IsA("BasePart") then
			obj.CanCollide = false
			obj.Massless = true
		end
	end
	local reg = getItemRegistry()
	local regData = reg and reg.get(item.id or item.weaponId or item.name) or {}
	local px = tonumber(regData.gripPosX) or tonumber(item.gripPosX) or 0
	local py = tonumber(regData.gripPosY) or tonumber(item.gripPosY) or 0
	local pz = tonumber(regData.gripPosZ) or tonumber(item.gripPosZ) or 0
	local rx = tonumber(regData.gripRotX) or tonumber(item.gripRotX) or 0
	local ry = tonumber(regData.gripRotY) or tonumber(item.gripRotY) or 0
	local rz = tonumber(regData.gripRotZ) or tonumber(item.gripRotZ) or 0
	local tweak = _G.WEAPON_GRIP_TWEAK or {}
	px += tonumber(tweak.posX) or 0
	py += tonumber(tweak.posY) or 0
	pz += tonumber(tweak.posZ) or 0
	rx += tonumber(tweak.rotX) or 0
	ry += tonumber(tweak.rotY) or 0
	rz += tonumber(tweak.rotZ) or 0
	handle.Anchored = false
	handle.CanCollide = false
	handle.Massless = true
	model:SetAttribute("_TLNWeaponModel", true)
	model.Parent = character
	local motor = Instance.new("Motor6D")
	motor.Name  = "WeaponGrip"
	motor.Part0 = hand
	motor.Part1 = handle
	motor.C0    = CFrame.new(px, py, pz) * CFrame.Angles(math.rad(rx), math.rad(ry), math.rad(rz))
	motor.C1    = CFrame.new()
	motor.Parent = hand
	equippedModel  = model
	equippedHandle = handle
end
local function ensureAmmoFields(item)
	item.magazineSize = math.max(1, tonumber(item.magazineSize) or 7)
	if item.currentAmmo == nil then
		item.currentAmmo = item.magazineSize
	else
		item.currentAmmo = math.clamp(tonumber(item.currentAmmo) or 0, 0, item.magazineSize)
	end
	item.reloadTime = math.max(0.4, tonumber(item.reloadTime) or 1.1)
	local sprintAnimId = "rbxassetid://127608805495876"
end
local function updateHudFromEquipped()
	if not equippedSlot then clearHUD(); return end
	local item = (_G.INVENTORY or {})[equippedSlot]
	if not isWeaponItem(item) then clearHUD(); return end
	ensureAmmoFields(item)
	pushHUD(item)
end
-- a tune-up bought at the gunsmith (Upg_<weaponId>, set by the server) applies
-- to the guns you carry straight away
player.AttributeChanged:Connect(function(name)
	if name:sub(1, 4) ~= "Upg_" then return end
	for _, it in pairs(_G.INVENTORY or {}) do
		if isWeaponItem(it) then
			syncWeaponDataFromRegistry(it)
			ensureAmmoFields(it)
		end
	end
	updateHudFromEquipped()
end)
local function autoAssignHotkey(inventorySlot)

	for hotkey, bound in pairs(_G.WEAPON_HOTKEYS) do
		if bound == inventorySlot then return end
	end

	if _G.AssignWeaponHotkey then
		for hotkey = 1, 8 do
			if not _G.WEAPON_HOTKEYS[hotkey] then
				_G.AssignWeaponHotkey(hotkey, inventorySlot)
				return
			end
		end
	else

		for hotkey = 1, 8 do
			if not _G.WEAPON_HOTKEYS[hotkey] then
				_G.WEAPON_HOTKEYS[hotkey] = inventorySlot
				print("[Weapon] Auto-hotkey: tecla " .. hotkey .. " -> slot " .. inventorySlot)
				return
			end
		end
	end
end
local equipAnimTrack = nil
local function equipSlot(slot)
	if isWeaponActionBlocked() then return end
	if isReloading then
		if _G.CancelReload then _G.CancelReload() end
	end
	if _G.IS_AIMING then
		_G.IS_AIMING = false
		safeStop(aimTrack, 0.08)
		safeStop(shootAimTrack, 0.05)
		_G.WEAPON_ANIM_DIRTY = true
	end
	local item = (_G.INVENTORY or {})[slot]
	if not isWeaponItem(item) then return end
	equippedSlot = slot
	_G.EQUIPPED_WEAPON_SLOT = slot
	_G.IS_SPRINTING = false
	ensureAmmoFields(item)

	syncWeaponDataFromRegistry(item)
	ensureAmmoFields(item)
	if not item._autoChambered and not item.isMelee and (item.currentAmmo or 0) <= 0 and item.ammoId then
		item._autoChambered = true
		local need = item.magazineSize or 7
		local taken = 0
		local inv = _G.INVENTORY or {}
		for i = 1, (_G.INVENTORY_SLOTS or 23) do
			local s = inv[i]
			if s and s.id == item.ammoId and (s.quantity or 0) > 0 and taken < need then
				local pull = math.min(s.quantity, need - taken)
				s.quantity -= pull
				taken += pull
				if s.quantity <= 0 then inv[i] = nil end
			end
		end
		if taken > 0 then
			item.currentAmmo = taken
			if _G.RefreshInventoryUI then pcall(_G.RefreshInventoryUI) end
		end
	end

	autoAssignHotkey(slot)
	mountWeaponModel(item)
	updateHudFromEquipped()

	local _equipSlot = slot
	local _equipItem = item
	task.spawn(function()
		prewarmWeaponAnims(_equipItem)  
		if equippedSlot ~= _equipSlot then return end  
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
		if not animator then return end
		shootAimTrack     = loadActionTrack(animator, _equipItem.shootAimId, false)
		reloadTrack       = loadActionTrack(animator, _equipItem.reloadAnimId, false)
		pumpTrack         = loadActionTrack(animator, _equipItem.pumpAnimId, false)
		startReloadTrack  = loadActionTrack(animator, _equipItem.startReloadAnimId, false)
		endReloadTrack    = loadActionTrack(animator, _equipItem.endReloadAnimId, false)
		do
			local aimAnimId = _equipItem.aimingId
			if aimAnimId and aimAnimId ~= "" and aimAnimId ~= "rbxassetid://0" then
				local aimAnim = Instance.new("Animation")
				aimAnim.AnimationId = LocalAnimations.resolve(aimAnimId)
				aimTrack = animator:LoadAnimation(aimAnim)
				aimTrack.Priority = Enum.AnimationPriority.Action
				aimTrack.Looped = true
			end
		end
		if _equipItem.equipAnimId and _equipItem.equipAnimId ~= "" and _equipItem.equipAnimId ~= "rbxassetid://0" then
			safeDestroy(equipAnimTrack)
			local equipAnim = Instance.new("Animation")
			equipAnim.AnimationId = LocalAnimations.resolve(_equipItem.equipAnimId)
			equipAnimTrack = animator:LoadAnimation(equipAnim)
			equipAnimTrack.Priority = Enum.AnimationPriority.Action3
			equipAnimTrack.Looped = false
			equipAnimTrack:Play(0.05, 1, 1)
		end
		if _equipItem.equipSoundId and _equipItem.equipSoundId ~= "" then
			playOneShot(
				(player.Character and player.Character:FindFirstChild("HumanoidRootPart")) or player:WaitForChild("PlayerGui"),
				_equipItem.equipSoundId, 0.75
			)
		end
		_G.WEAPON_ANIM_DIRTY = true
		print("[Weapon] Equipped: " .. tostring(_equipItem.name))
		if _G.PrewarmWeaponSounds then
			_G.PrewarmWeaponSounds(_equipItem)
		end
	end)
end
local function unequip()
	isReloading = false
	reloadToken = reloadToken + 1
	_G.IS_RELOADING = false
	reloadSessionSlot = nil
	equippedSlot = nil
	_G.EQUIPPED_WEAPON_SLOT = nil
	_G.IS_AIMING = false
	_G.WEAPON_ANIM_DIRTY = true
	safeStop(aimTrack, 0.06)
	safeStop(shootAimTrack, 0.03)
	safeStop(reloadTrack, 0.03)
	safeStop(pumpTrack,  0.03)
	safeStop(startReloadTrack, 0.03)
	safeStop(endReloadTrack, 0.03)
	safeStop(equipAnimTrack, 0.05)
	safeDestroy(aimTrack)
	safeDestroy(shootAimTrack)
	safeDestroy(reloadTrack)
	safeDestroy(pumpTrack)
	safeDestroy(startReloadTrack)
	safeDestroy(endReloadTrack)
	safeDestroy(equipAnimTrack)
	aimTrack = nil
	shootAimTrack = nil
	reloadTrack = nil
	pumpTrack   = nil
	startReloadTrack = nil
	endReloadTrack = nil
	equipAnimTrack = nil
	destroyWeaponModel()
	clearHUD()
end
-- Lets inventory sync (PickupClient) put the gun away when the server removes
-- the equipped weapon (death drop, stash move).
_G.UnequipWeapon = function() unequip() end
_G.RemapEquippedSlot = function(fromIdx, toIdx)
	if equippedSlot == fromIdx then
		equippedSlot = toIdx
		_G.EQUIPPED_WEAPON_SLOT = toIdx
		updateHudFromEquipped()
	elseif equippedSlot == toIdx then
		equippedSlot = fromIdx
		_G.EQUIPPED_WEAPON_SLOT = fromIdx
		updateHudFromEquipped()
	end
end

local function toggleEquipBySlot(slot)
	if isWeaponActionBlocked() then return end
	if equippedSlot == slot then
		unequip()
		return
	end
	local item = (_G.INVENTORY or {})[slot]
	if not isWeaponItem(item) then
		print("[Weapon] Slot " .. tostring(slot) .. " has no weapon")
		return
	end
	equipSlot(slot)
end
local function toggleEquipSelected()
	if isWeaponActionBlocked() then return end
	if equippedSlot then unequip(); return end
	local slot, item = getSelectedItem()
	if isWeaponItem(item) then equipSlot(slot); return end
	local inv = _G.INVENTORY or {}
	for i = 1, (_G.INVENTORY_SLOTS or 15) do
		if isWeaponItem(inv[i]) then equipSlot(i); return end
	end
	print("[Weapon] No weapon found in inventory")
end
_G.EquipWeaponSlot = toggleEquipBySlot
_G.RefreshWeaponGrip = function()
	if not equippedSlot then return end
	local item = (_G.INVENTORY or {})[equippedSlot]
	if not isWeaponItem(item) then return end
	mountWeaponModel(item)
end
local function getEquippedItem()
	if not equippedSlot then return nil end
	local item = (_G.INVENTORY or {})[equippedSlot]
	if not isWeaponItem(item) then unequip(); return nil end
	ensureAmmoFields(item)
	return item
end
local function getOrCreateMuzzle()
	if equippedModel then
		local endPart = equippedModel:FindFirstChild("End", true)
		if endPart then
			local att = endPart:FindFirstChild("MuzzleEnd")
			if not att then
				att = Instance.new("Attachment")
				att.Name = "MuzzleEnd"
				att.Position = Vector3.new(0, 0, 0)
				att.Parent = endPart
			end
			return att
		end
	end
	if not equippedHandle then return nil end
	local muzzle = equippedHandle:FindFirstChild("Muzzle")
	if not muzzle then
		muzzle = Instance.new("Attachment")
		muzzle.Name = "Muzzle"
		local z = equippedHandle.Size.Z > 0 and equippedHandle.Size.Z or 1
		muzzle.Position = Vector3.new(0, 0, -(z * 0.5) - 0.05)
		muzzle.Parent = equippedHandle
	end
	return muzzle
end
local function emitMuzzleFlash()
	local muzzle = getOrCreateMuzzle()
	if not muzzle then return end
	local flash = Instance.new("ParticleEmitter")
	flash.Texture      = "rbxasset://textures/particles/fire_main.dds"
	flash.LightEmission = 1
	flash.LightInfluence = 0
	flash.Rate         = 0
	flash.Rotation     = NumberRange.new(0, 360)
	flash.RotSpeed     = NumberRange.new(-180, 180)
	flash.Lifetime     = NumberRange.new(0.03, 0.06)
	flash.Speed        = NumberRange.new(18, 32)
	flash.SpreadAngle  = Vector2.new(6, 6)
	flash.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0,  0.32),
		NumberSequenceKeypoint.new(0.4,0.18),
		NumberSequenceKeypoint.new(1,  0),
	})
	flash.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0,   Color3.fromRGB(255, 255, 210)),
		ColorSequenceKeypoint.new(0.3, Color3.fromRGB(255, 190, 60)),
		ColorSequenceKeypoint.new(1,   Color3.fromRGB(220, 80, 20)),
	})
	flash.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0,   0),
		NumberSequenceKeypoint.new(0.6, 0.4),
		NumberSequenceKeypoint.new(1,   1),
	})
	flash.Parent = muzzle
	flash:Emit(10)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture      = "rbxasset://textures/particles/smoke_main.dds"
	smoke.LightEmission = 0
	smoke.LightInfluence = 1
	smoke.Rate         = 0
	smoke.Rotation     = NumberRange.new(0, 360)
	smoke.RotSpeed     = NumberRange.new(-30, 30)
	smoke.Lifetime     = NumberRange.new(0.18, 0.35)
	smoke.Speed        = NumberRange.new(1.5, 4)
	smoke.SpreadAngle  = Vector2.new(25, 25)
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0,   0.08),
		NumberSequenceKeypoint.new(0.5, 0.22),
		NumberSequenceKeypoint.new(1,   0.32),
	})
	smoke.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(210, 200, 180)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(140, 130, 120)),
	})
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0,   0.5),
		NumberSequenceKeypoint.new(0.5, 0.75),
		NumberSequenceKeypoint.new(1,   1),
	})
	smoke.Parent = muzzle
	smoke:Emit(5)
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture      = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.LightEmission = 1
	sparks.LightInfluence = 0
	sparks.Rate         = 0
	sparks.Lifetime     = NumberRange.new(0.05, 0.14)
	sparks.Speed        = NumberRange.new(8, 22)
	sparks.SpreadAngle  = Vector2.new(35, 35)
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.10),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 160)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 100, 20)),
	})
	sparks.Parent = muzzle
	sparks:Emit(8)
	local light = Instance.new("PointLight")
	light.Brightness = 1.8
	light.Range      = 12
	light.Color      = Color3.fromRGB(255, 210, 120)
	light.Shadows    = true
	-- Light the scene in front of the barrel, not the shooter: the flash light
	-- sits 3 studs ahead of the muzzle (a light right at the gun blew the
	-- player's own avatar out to pure white on every shot).
	local lightAtt = Instance.new("Attachment")
	lightAtt.Name = "MuzzleFlashLight"
	local cam = workspace.CurrentCamera
	lightAtt.WorldPosition = muzzle.WorldPosition + (cam and cam.CFrame.LookVector or Vector3.zero) * 3
	lightAtt.Parent = workspace.Terrain
	light.Parent     = lightAtt
	task.spawn(function()
		local steps = 5
		for i = 1, steps do
			task.wait(0.012)
			if light.Parent then
				light.Brightness = 1.8 * (1 - i/steps)
			end
		end
		lightAtt:Destroy()
	end)
	task.delay(0.40, function()
		if flash.Parent  then flash:Destroy()  end
		if smoke.Parent  then smoke:Destroy()  end
		if sparks.Parent then sparks:Destroy() end
	end)
end
-- On the Sanctuary range's firing line (RangeService sets InRange) guns are live
-- and reloads are free; the magazines go back to what they held on the way in.
local function onRange()
	return player:GetAttribute("InRange") == true and player:GetAttribute("InGame") ~= true
end
-- every inventory slot (was 1-8 only: ammo in slots 9-15 couldn't be loaded)
local function findAmmoStack(ammoId)
	for i = 1, (_G.INVENTORY_SLOTS or 15) do
		local s = (_G.INVENTORY or {})[i]
		if s and s.id == ammoId and (tonumber(s.quantity) or 0) > 0 then
			return i, s
		end
	end
	return nil, nil
end
local function consumeAmmoFromSlot(ammoSlot, amount)
	local ammoItem = ammoSlot and (_G.INVENTORY or {})[ammoSlot]
	if not ammoItem or (tonumber(ammoItem.quantity) or 0) <= 0 then return false end
	ammoItem.quantity -= amount
	if ammoItem.quantity <= 0 then
		(_G.INVENTORY or {})[ammoSlot] = nil
	end
	return true
end
local function playReloadStep(item)

	if item.startReloadSoundId and item.startReloadSoundId ~= "" and item.startReloadSoundId ~= "rbxassetid://0" then
		playOneShot(equippedHandle or player:WaitForChild("PlayerGui"), item.startReloadSoundId, 0.65)
	end

	if item.reloadSoundId and item.reloadSoundId ~= "" and item.reloadSoundId ~= "rbxassetid://0" then
		local snd = Instance.new("Sound")
		snd.SoundId = item.reloadSoundId
		snd.Volume = 0.65
		snd.RollOffMode = Enum.RollOffMode.InverseTapered
		snd.Parent = equippedHandle or player:WaitForChild("PlayerGui")
		snd:Play()
		activeReloadSound = snd
		task.delay(4, function() if snd.Parent then snd:Destroy() end end)
	end
	if reloadTrack then
		reloadTrack:Stop(0.02)
		reloadTrack.TimePosition = 0
		reloadTrack:Play(0.05, 1, 1)
	end
end
local function playPump(item)
	if not item then return end

	if item.pumpSoundId and item.pumpSoundId ~= "" and item.pumpSoundId ~= "rbxassetid://0" then
		playOneShot(equippedHandle or player:WaitForChild("PlayerGui"), item.pumpSoundId, 0.85)
	end

	if pumpTrack then
		pumpTrack:Stop(0)
		pumpTrack.TimePosition = 0
		pumpTrack:Play(0.03, 1, 1)
	end
end
local function reloadWeapon()
	if isWeaponActionBlocked() then return end
	if isReloading then return end
	local item = getEquippedItem()
	if not item then return end
	syncWeaponDataFromRegistry(item)
	ensureAmmoFields(item)
	if item.currentAmmo >= item.magazineSize then return end

	if not item.ammoId or item.ammoId == "" then
		return
	end
	local ammoSlot, ammoItem = findAmmoStack(item.ammoId)
	if not ammoItem and not onRange() then return end
	isReloading = true
	reloadToken = reloadToken + 1
	local myToken = reloadToken
	_G.IS_RELOADING = true
	_G.IS_AIMING = false
	_G.IS_ADS = false
	reloadSessionSlot = equippedSlot
	safeStop(aimTrack, 0.12)

	if startReloadTrack then
		startReloadTrack:Stop(0)
		startReloadTrack.TimePosition = 0
		startReloadTrack:Play(0.05, 1, 1)
		local startLen = startReloadTrack.Length
		if startLen > 0.05 then
			task.wait(startLen - 0.05)
		end

		if not isReloading or reloadToken ~= myToken then return end
		item = getEquippedItem()
		if not item then isReloading = false; _G.IS_RELOADING = false; return end
	end
	if item.shellReload == true then
		print("[Weapon] Shell reload start: " .. tostring(item.name) .. " " .. tostring(item.currentAmmo) .. "/" .. tostring(item.magazineSize))
		while isReloading do
			if equippedSlot ~= reloadSessionSlot then break end
			item = getEquippedItem()
			if _G.IS_KICKING or isWeaponActionBlocked() then break end
			if not item then break end
			if item.currentAmmo >= item.magazineSize then break end
			ammoSlot, ammoItem = findAmmoStack(item.ammoId)
			if not ammoItem and not onRange() then break end
			playReloadStep(item)
			task.wait(item.reloadTime)
			if not isReloading or isWeaponActionBlocked() then break end
			item = getEquippedItem()
			if not item then break end
			if item.currentAmmo >= item.magazineSize then break end
			ammoSlot, ammoItem = findAmmoStack(item.ammoId)
			if not ammoItem and not onRange() then break end
			item.currentAmmo += 1
			if not onRange() then consumeAmmoFromSlot(ammoSlot, 1) end
			print("[Weapon] Shell loaded: " .. tostring(item.currentAmmo) .. "/" .. tostring(item.magazineSize))
			updateHudFromEquipped()
			if _G.RefreshInventoryUI then _G.RefreshInventoryUI() end
		end
		isReloading = false
		_G.IS_RELOADING = false
		reloadSessionSlot = nil
		updateHudFromEquipped()
		if _G.RefreshInventoryUI then _G.RefreshInventoryUI() end

		if reloadToken ~= myToken then return end
		if endReloadTrack then
			endReloadTrack:Stop(0)
			endReloadTrack.TimePosition = 0
			endReloadTrack:Play(0.05, 1, 1)
		end

		if item and item.endReloadSoundId and item.endReloadSoundId ~= "" and item.endReloadSoundId ~= "rbxassetid://0" then
			playOneShot(equippedHandle or player:WaitForChild("PlayerGui"), item.endReloadSoundId, 0.65)
		end

		if item and item.pumpAction == true then
			playPump(item)
		end
		return
	end
	playReloadStep(item)
	task.wait(item.reloadTime)
	item = getEquippedItem()
	if not item or not isReloading or reloadToken ~= myToken or isWeaponActionBlocked() then isReloading = false; _G.IS_RELOADING = false; return end
	local free = onRange()
	ammoSlot, ammoItem = findAmmoStack(item.ammoId)
	if not ammoItem and not free then
		isReloading = false
		_G.IS_RELOADING = false
		reloadSessionSlot = nil
		updateHudFromEquipped()
		return
	end
	local need  = math.max(0, item.magazineSize - item.currentAmmo)
	local moved = free and need or math.min(need, ammoItem.quantity)
	item.currentAmmo += moved
	if not free then consumeAmmoFromSlot(ammoSlot, moved) end
	isReloading = false
	_G.IS_RELOADING = false
	reloadSessionSlot = nil
	updateHudFromEquipped()
	if _G.RefreshInventoryUI then _G.RefreshInventoryUI() end

	if reloadToken ~= myToken then return end
	if endReloadTrack then
		endReloadTrack:Stop(0)
		endReloadTrack.TimePosition = 0
		endReloadTrack:Play(0.05, 1, 1)
	end

	if item and item.endReloadSoundId and item.endReloadSoundId ~= "" and item.endReloadSoundId ~= "rbxassetid://0" then
		playOneShot(equippedHandle or player:WaitForChild("PlayerGui"), item.endReloadSoundId, 0.65)
	end
end
local autoAimActive = false
_G.CancelReload = function()
	isReloading = false
	reloadToken = reloadToken + 1
	_G.IS_RELOADING = false
	reloadSessionSlot = nil

	if reloadTrack and reloadTrack.IsPlaying then
		reloadTrack:Stop(0.08)
	end
	if pumpTrack and pumpTrack.IsPlaying then
		pumpTrack:Stop(0.08)
	end
	if startReloadTrack and startReloadTrack.IsPlaying then
		startReloadTrack:Stop(0.08)
	end
	if endReloadTrack and endReloadTrack.IsPlaying then
		endReloadTrack:Stop(0.08)
	end

	if activeReloadSound and activeReloadSound.Parent then
		activeReloadSound:Stop()
		activeReloadSound:Destroy()
		activeReloadSound = nil
	end
end
_G.HideEquippedWeapon = function()
	if not equippedModel then return end
	for _, obj in ipairs(equippedModel:GetDescendants()) do
		if obj:IsA("BasePart") or obj:IsA("MeshPart") or obj:IsA("UnionOperation") then
			obj.LocalTransparencyModifier = 1
		end
	end
	if equippedHandle then equippedHandle.LocalTransparencyModifier = 1 end
end
_G.ShowEquippedWeapon = function()
	if not equippedModel then return end
	for _, obj in ipairs(equippedModel:GetDescendants()) do
		if obj:IsA("BasePart") or obj:IsA("MeshPart") or obj:IsA("UnionOperation") then
			obj.LocalTransparencyModifier = 0
		end
	end
	if equippedHandle then equippedHandle.LocalTransparencyModifier = 0 end
end
-- ads = true: aim down sights (right mouse). Without it the gun only comes up
-- for a hipfire shot: IS_AIMING (pose) but not IS_ADS (camera / accuracy).
local function startAim(ads)
	if isWeaponActionBlocked() then return end
	_G.IS_AIMING = true
	if ads then _G.IS_ADS = true end
	_G.IS_SPRINTING = false
	if aimTrack and not aimTrack.IsPlaying then
		aimTrack:Play(0.1, 1, 1)
	end
end
local function stopAim()
	_G.IS_AIMING = false
	_G.IS_ADS = false
	safeStop(aimTrack, 0.12)
	safeStop(shootAimTrack, 0.08)
	_G.WEAPON_ANIM_DIRTY = true
end
_G.CancelWeaponActions = function()
	isHoldingFire = false
	blankPlayedThisPress = false
	autoAimActive = false
	if _G.CancelReload then _G.CancelReload() end
	stopAim()
end
local safeZoneHintAt = 0
local function showSafeZoneHint()
	if os.clock() - safeZoneHintAt < 2.5 then return end
	safeZoneHintAt = os.clock()
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then return end
	local g = Instance.new("ScreenGui"); g.Name = "SafeZoneHint"; g.ResetOnSpawn = false; g.DisplayOrder = 40; g.Parent = pg
	local t = Instance.new("TextLabel"); t.AnchorPoint = Vector2.new(0.5, 1); t.Position = UDim2.new(0.5, 0, 0.82, 0)
	t.Size = UDim2.fromOffset(520, 30); t.BackgroundTransparency = 1; t.TextSize = 20
	t.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Medium)
	t.TextColor3 = Color3.fromRGB(232, 224, 210); t.TextStrokeTransparency = 0.4
	t.Text = "THE SANCTUARY IS A SAFE ZONE  \u{00B7}  WEAPONS STAY HOLSTERED"; t.Parent = g
	game:GetService("TweenService"):Create(t, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.8), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	game:GetService("Debris"):AddItem(g, 2.6)
end
-- ── Hipfire / ADS accuracy ────────────────────────────────────────────────
-- Right mouse = ADS: RECameraController pulls the camera in and zooms
-- (_G.IS_ADS, _G.ADS_ZOOM), movement slows and the gun is accurate. Firing
-- without it is hipfire: the gun comes up for the shot but the camera stays
-- out and the bullet strays inside a cone. The cone grows with every shot
-- (bloom) and while moving, shrinks crouched; CrosshairController draws it
-- (_G.WEAPON_SPREAD_DEG). Degrees per weapon class; a registry entry can
-- override with hipSpread / adsSpread / adsZoom / weaponClass / scope.
local SPREAD_CLASS = {
	pistol  = { hip = 3.0, ads = 0.35, bloom = 0.9,  cap = 3.5, zoom = 1.2 },
	smg     = { hip = 4.0, ads = 1.1,  bloom = 0.45, cap = 3.0, zoom = 1.25 },
	rifle   = { hip = 4.5, ads = 0.4,  bloom = 0.45, cap = 2.5, zoom = 1.45 },
	shotgun = { hip = 2.0, ads = 0.6,  bloom = 1.0,  cap = 2.0, zoom = 1.15 },
	sniper  = { hip = 7.0, ads = 0.0,  bloom = 2.5,  cap = 4.0, zoom = 3.5 },
}
local BLOOM_RECOVER = 7 -- degrees per second
local bloom = 0
local function weaponClass(item)
	if item.weaponClass and SPREAD_CLASS[item.weaponClass] then return item.weaponClass end
	if item.scope == true then return "sniper" end
	if (tonumber(item.pellets) or 1) > 1 then return "shotgun" end
	if tostring(item.aimingId or ""):find("Rifle") then return "rifle" end
	if (item.fireMode or "semi") == "auto" then return "smg" end
	return "pistol"
end
local function currentSpreadDeg(item)
	local c = SPREAD_CLASS[weaponClass(item)]
	local ads = _G.IS_ADS == true
	local s = ads and (tonumber(item.adsSpread) or c.ads) or (tonumber(item.hipSpread) or c.hip)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum.MoveDirection.Magnitude > 0.1 then s *= ads and 1.3 or 1.5 end
	if _G.IS_CROUCHING == true then s *= 0.75 end
	return s + bloom
end
local function coneDirection(dir, deg)
	if deg <= 0 then return dir end
	local right = dir:Cross(Vector3.yAxis)
	if right.Magnitude < 0.01 then right = dir:Cross(Vector3.xAxis) end
	right = right.Unit
	local up = right:Cross(dir).Unit
	local r = math.rad(deg) * math.sqrt(math.random()) -- even over the disc
	local a = math.random() * math.pi * 2
	return (dir + (right * math.cos(a) + up * math.sin(a)) * math.tan(r)).Unit
end
RunService.Heartbeat:Connect(function(dt)
	bloom = math.max(0, bloom - BLOOM_RECOVER * dt)
	local item = equippedSlot and getEquippedItem()
	if item then
		_G.WEAPON_SPREAD_DEG = currentSpreadDeg(item)
		_G.ADS_ZOOM = tonumber(item.adsZoom) or SPREAD_CLASS[weaponClass(item)].zoom
		_G.WEAPON_SCOPE = item.scope == true
		-- still holding right mouse after a reload / melee / sprint: back into ADS
		if not _G.IS_ADS and not isReloading and not isWeaponActionBlocked()
			and _G.INVENTORY_OPEN ~= true and _G.CURSOR_UNLOCKED ~= true
			and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
			autoAimActive = false
			startAim(true)
		end
	else
		_G.WEAPON_SPREAD_DEG = nil
		_G.ADS_ZOOM = 1
		_G.WEAPON_SCOPE = false
		_G.IS_ADS = false
	end
end)

-- Range magazines: remember every gun's magazine when stepping onto the line and
-- put it back when stepping off, so free range reloads can't top up a gun.
-- Kept in _G so a respawn on the line can't skip the restore.
local function onRangeChanged()
	local on = onRange()
	if on and not _G.RANGE_MAGS then
		local mags = {}
		for i = 1, (_G.INVENTORY_SLOTS or 15) do
			local s = (_G.INVENTORY or {})[i]
			if type(s) == "table" and type(s.currentAmmo) == "number" then mags[s] = s.currentAmmo end
		end
		_G.RANGE_MAGS = mags
	elseif not on and _G.RANGE_MAGS then
		if isReloading and _G.CancelReload then _G.CancelReload() end
		for s, n in pairs(_G.RANGE_MAGS) do s.currentAmmo = n end
		_G.RANGE_MAGS = nil
		updateHudFromEquipped()
		if _G.RefreshInventoryUI then _G.RefreshInventoryUI() end
	end
end
player:GetAttributeChangedSignal("InRange"):Connect(onRangeChanged)
player:GetAttributeChangedSignal("InGame"):Connect(onRangeChanged)
task.defer(onRangeChanged)

local function shoot()
	-- The Sanctuary is a safe zone: no firing (the server ignores those shots,
	-- so they only wasted ammo), except on the range's firing line.
	if player:GetAttribute("InGame") ~= true and not onRange() then
		isHoldingFire = false
		showSafeZoneHint()
		return
	end
	if isWeaponActionBlocked() then
		isHoldingFire = false
		blankPlayedThisPress = false
		stopAim()
		return
	end
	if isReloading then return end
	if _G.INVENTORY_OPEN == true or _G.FORCE_MOUSE_DEFAULT == true then return end
	if _G.IS_SPRINTING == true then return end
	local item = getEquippedItem()
	if not item then return end
	local now = os.clock()
	local fireRate = math.max(0.1, tonumber(item.fireRate) or 3)
	local cooldown = 1 / fireRate
	if now - lastShotAt < cooldown then return end
	if item.currentAmmo <= 0 then
		local isAuto = (item.fireMode or "semi") == "auto"
		if not isAuto or not blankPlayedThisPress then
			blankPlayedThisPress = true
			playOneShot(equippedHandle or player:WaitForChild("PlayerGui"), item.emptySoundId, 0.8)
		end
		return
	end
	local wasAiming = _G.IS_AIMING

	if not wasAiming and not isHoldingFire then
		autoAimActive = true
		startAim()
	end
	lastShotAt = now
	item.currentAmmo -= 1
	local camera = workspace.CurrentCamera
	if not camera then return end
	local muzzle = getOrCreateMuzzle()
	local muzzleOrigin = muzzle and muzzle.WorldPosition or camera.CFrame.Position
	local range = tonumber(item.range) or 250

	local camPos  = camera.CFrame.Position
	-- hipfire strays, ADS is tight (see SPREAD_CLASS); every shot blooms the cone
	local dir = coneDirection(camera.CFrame.LookVector, currentSpreadDeg(item))
	local aimPoint = camPos + dir * range
	local cls = SPREAD_CLASS[weaponClass(item)]
	bloom = math.min(cls.cap, bloom + cls.bloom)
	fireWeaponEvent:FireServer({
		weaponId       = item.weaponId or item.id,
		critChance     = tonumber(item.critChance) or 0,
		damage         = tonumber(item.damage) or 20,
		range          = range,
		origin         = camPos,
		direction      = dir,
		aimPoint       = aimPoint,
		hitMultipliers = item.hitMultipliers,
		pellets        = tonumber(item.pellets) or 1,
		spread         = tonumber(item.spread) or 0,
		ragdollForce   = tonumber(item.ragdollForce) or 18,
	})
	emitMuzzleFlash()
	playOneShot(equippedHandle or player:WaitForChild("PlayerGui"), item.fireSoundId, 0.9)
	if _G.OnWeaponShot then _G.OnWeaponShot() end
	local shotTrack = shootAimTrack
	if shotTrack then
		shotTrack:Stop(0)
		shotTrack.TimePosition = 0
		shotTrack:Play(0.03, 1, 1.1)

		if (item.fireMode or "semi") ~= "auto" then
			task.spawn(function()
				local len = shotTrack.Length
				local waitTime = (len > 0.05) and (len - 0.05) or 0.12
				task.wait(waitTime)
				shotTrack:Stop(0.06)
				if equippedSlot then _G.WEAPON_ANIM_DIRTY = true end
			end)
		end
	end
	if _G.AddCameraRecoil then

		local rPitch   = tonumber(item.recoilPitch)   or 0.55
		local rYawMax  = tonumber(item.recoilYawMax)  or 0.45
		local rRollMax = tonumber(item.recoilRollMax) or 0.12
		local rBack    = tonumber(item.recoilBack)    or 0.03
		_G.AddCameraRecoil(
			math.rad(rPitch * 0.60),
			math.rad((math.random()-0.5) * rYawMax * 0.60),
			math.rad((math.random()-0.5) * rRollMax * 0.60),
			rBack * 0.60
		)
	end

	if autoAimActive and not isHoldingFire
		and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
		autoAimActive = false
		task.delay(0.08, function()
			if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
				stopAim()
				_G.WEAPON_ANIM_DIRTY = true
			end
		end)
	end

	local hasAmmo = onRange()
	for i = 1, (_G.INVENTORY_SLOTS or 15) do
		local s = (_G.INVENTORY or {})[i]
		if s and s.id == item.ammoId and s.quantity > 0 then hasAmmo = true; break end
	end
	if item.currentAmmo <= 0 and hasAmmo then
		task.spawn(reloadWeapon)
	end
	updateHudFromEquipped()

	if item.pumpAction == true then
		local pumpDelay = math.max(0.15, (1 / math.max(0.1, tonumber(item.fireRate) or 1)) * 0.45)
		task.delay(pumpDelay, function()
			if equippedSlot and item.currentAmmo > 0 and not isWeaponActionBlocked() then
				playPump(item)
			end
		end)
	end
end
local NUMBER_KEYS = {
	[Enum.KeyCode.One]   = 1,
	[Enum.KeyCode.Two]   = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four]  = 4,
	[Enum.KeyCode.Five]  = 5,
	[Enum.KeyCode.Six]   = 6,
	[Enum.KeyCode.Seven] = 7,
	[Enum.KeyCode.Eight] = 8,
}
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	local numVal = NUMBER_KEYS[input.KeyCode]
	if numVal and not _G.INVENTORY_OPEN then
		local boundSlot = _G.WEAPON_HOTKEYS[numVal]
		if boundSlot then
			local item = (_G.INVENTORY or {})[boundSlot]
			if isWeaponItem(item) then
				toggleEquipBySlot(boundSlot)
				return
			end
		end
	end
	if _G.INVENTORY_OPEN == true or _G.FORCE_MOUSE_DEFAULT == true then return end
	if isWeaponActionBlocked() then return end
	if Keybinds.is(input, "Reload") then
		if equippedSlot then task.spawn(reloadWeapon) end
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		if equippedSlot and not isReloading then
			autoAimActive = false
			startAim(true)
		end
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 and equippedSlot then
		local item = getEquippedItem()
		local mode = item and (item.fireMode or "semi") or "semi"
		if mode == "auto" then
			isHoldingFire = true
			if not _G.IS_AIMING then
				autoAimActive = true
				startAim()
			end
			shoot()
		else
			shoot()
		end
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		autoAimActive = false
		if not isReloading then stopAim() end
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		isHoldingFire = false
		blankPlayedThisPress = false

		if autoAimActive and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
			autoAimActive = false
			stopAim()
			_G.WEAPON_ANIM_DIRTY = true
		end
	end
end)
RunService.Heartbeat:Connect(function()
	if isWeaponActionBlocked() then
		if isHoldingFire then
			isHoldingFire = false
			blankPlayedThisPress = false
		end
		if _G.IS_AIMING then stopAim() end
		return
	end
	if isHoldingFire and equippedSlot then
		local item = getEquippedItem()
		if item and (item.fireMode or "semi") == "auto" then
			shoot()
		else
			isHoldingFire = false
		end
	end
end)
-- ── Bloqueio de arma na morte ─────────────────────────────────────────────
local remotes_death = game:GetService("ReplicatedStorage")
	:WaitForChild("HorrorGame", 10):WaitForChild("Remotes", 10)
local playerDiedEvent    = remotes_death:WaitForChild("PlayerDied", 10)
local playerRespawnEvent = remotes_death:WaitForChild("PlayerRespawned", 10)

playerDiedEvent.OnClientEvent:Connect(function()
	isDead = true
	-- Cancela tudo antes de desequipar
	if _G.CancelReload    then _G.CancelReload()        end
	if _G.CancelWeaponActions then _G.CancelWeaponActions() end
	isHoldingFire          = false
	blankPlayedThisPress   = false
	autoAimActive          = false
	-- Desequipa a arma
	if equippedSlot then
		unequip()
	end
end)

playerRespawnEvent.OnClientEvent:Connect(function()
	-- Ainda não respawnou fisicamente; fica bloqueado até CharacterAdded
end)

player.CharacterAdded:Connect(function()
	-- Novo personagem: limpa estado morto e qualquer resquício
	isDead = false
	isHoldingFire        = false
	blankPlayedThisPress = false
	autoAimActive        = false
	isReloading          = false
	reloadToken          = reloadToken + 1
	_G.IS_RELOADING      = false
	_G.IS_AIMING         = false
	_G.WEAPON_ANIM_DIRTY = true
	-- equippedSlot já foi nil pelo unequip() na morte;
	-- garante limpeza mesmo se unequip não chegou a rodar
	equippedSlot              = nil
	_G.EQUIPPED_WEAPON_SLOT   = nil
	equippedModel             = nil
	equippedHandle            = nil
	aimTrack                  = nil
	shootAimTrack             = nil
	reloadTrack               = nil
	pumpTrack                 = nil
	startReloadTrack          = nil
	endReloadTrack            = nil
	equipAnimTrack            = nil
	clearHUD()
end)
-- ─────────────────────────────────────────────────────────────────────────