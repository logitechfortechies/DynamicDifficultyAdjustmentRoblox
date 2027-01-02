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
-- (Dec 11 2026) The gun in your hands is built by the SERVER so everyone sees it
-- (WeaponDisplayService); it used to exist on this client only. mountWeaponModel still shows our
-- own copy the instant you press the key, and when the server's copy replicates (its EquipSeq
-- matches) it takes over and ours goes (the adopt step below RefreshWeaponGrip).
local equipWeaponEvent = nil
local equipSeq, adoptSeq, adoptUntil, liveSeq, staleUntil = 0, nil, 0, nil, 0
local equippedGripC0 = nil
local weaponHidden = false
local function equipRemote()
	equipWeaponEvent = equipWeaponEvent or (remotes and remotes:FindFirstChild("EquipWeapon"))
	return equipWeaponEvent
end
local function sendEquip(id)
	equipSeq += 1
	adoptSeq = id and equipSeq or nil
	adoptUntil = os.clock() + 6
	liveSeq = nil
	staleUntil = os.clock() + 4
	weaponHidden = false
	local r = equipRemote()
	if r then r:FireServer(id, equipSeq) end
end
local function setWeaponHidden(h)
	if weaponHidden == h then return end
	weaponHidden = h
	local r = equipRemote()
	if r then r:FireServer("hide", h) end
end
local equippedSlot = nil
local Holster = require(ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("HolsterClient")) -- onto the back / the hip and out again
local Feel = require(ReplicatedStorage.HorrorGame.Modules:WaitForChild("WeaponFeel")) -- how long things take with this kind of weapon
_G.GUN_FEEL = nil
local heldId = nil
_G.WEAPON_HIDDEN = function() return weaponHidden end
local equippedModel = nil
local equippedHandle = nil
_G.HANDS_WAIT = Holster.wait -- getting down on the ground and up again (RECameraController)
local Stance = require(ReplicatedStorage.HorrorGame.Modules:WaitForChild("Stance"))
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
	"perk", "reticle", "name", "description", "breakOpen", "launcher", "twoHanded",
	"spinUp", "heavy", "silent", "fxClass", "fireVolume", "cycleSoundId", "spinSoundId", -- (arms patch)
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
		or _G.IS_WORKING == true -- both hands are on something else (HandWork)
		or _G.IS_MELEE == true -- mid melee swing / push (MeleeController)
		or _G.MOUNTED_GUN ~= nil -- on a turret / door gun or flying (MountedGunClient, GunshipClient): hands are busy
end
local Attach = require(game:GetService("ReplicatedStorage"):WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("WeaponAttachments"))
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
			-- every grip: ours and the server's can both be there for a moment
			for _, motor in ipairs(hand:GetChildren()) do
				if motor.Name == "WeaponGrip" and motor:IsA("Motor6D") then motor:Destroy() end
			end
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
	local weaponId = item.weaponId or item.id
	local okCos, cosCat = pcall(function() return require(horrorGame.Modules:FindFirstChild("CosmeticCatalog")) end)
	if okCos and cosCat and cosCat.resolveWeaponSource and weaponId then
		sourceModel = cosCat.resolveWeaponSource(player, weaponId, item.modelName)
	end
	if not sourceModel and folder and item.modelName then
		sourceModel = folder:FindFirstChild(item.modelName)
	end
	local model, handle
	if sourceModel and sourceModel:IsA("Model") then
		model = sourceModel:Clone()
		Attach.apply(model, weaponId, player) -- the parts you fitted (real weapons)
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
	model:SetAttribute("_TLNLocalWeapon", true) -- our instant copy until the server's arrives
	model.Parent = character
	local motor = Instance.new("Motor6D")
	motor.Name  = "WeaponGrip"
	motor.Part0 = hand
	motor.Part1 = handle
	motor.C0    = CFrame.new(px, py, pz) * CFrame.Angles(math.rad(rx), math.rad(ry), math.rad(rz))
	if hand.Name == "RightHand" then
		-- (Dec 17 2026) R15: the R6 grip relative to the hand's own RightGripAttachment (whole CFrame), the same
		-- as WeaponDisplayService.gripC0 and AllyService.r15Grip; the R15 hold clips are solved for it
		local att = hand:FindFirstChild("RightGripAttachment")
		local base = att and att.CFrame or (CFrame.new(0, -0.15, 0) * CFrame.Angles(math.rad(-90), 0, 0))
		motor.C0 = base * (CFrame.new(0, -1, 0) * CFrame.Angles(math.rad(-90), 0, 0)):Inverse() * motor.C0
	end
	motor.C1    = CFrame.new()
	motor.Parent = hand
	equippedModel  = model
	equippedHandle = handle
	equippedGripC0 = motor.C0
	sendEquip(item.weaponId or item.id)
end

_G.RefreshEquippedWeaponSkin = function(changedWeaponId)
	local _, item = getSelectedItem()
	if not item or not isWeaponItem(item) or not equippedModel then return end
	local wId = item.weaponId or item.id
	if changedWeaponId and changedWeaponId ~= wId then return end
	mountWeaponModel(item)
end
-- (Dec 23 2026) a gun fed by a magazine keeps the round in the chamber when you change it: 7 + 1.
-- Revolvers, the pump gun and the bolt rifle hold what they hold.
local function chambers(item)
	return item.shellReload ~= true and item.pumpAction ~= true and item.breakOpen ~= true
end
local function fullLoad(item) -- what a reload fills it to, right now
	return item.magazineSize + ((chambers(item) and (tonumber(item.currentAmmo) or 0) > 0) and 1 or 0)
end
local function ensureAmmoFields(item)
	item.magazineSize = math.max(1, tonumber(item.magazineSize) or 7)
	if item.currentAmmo == nil then
		item.currentAmmo = item.magazineSize
	else
		item.currentAmmo = math.clamp(tonumber(item.currentAmmo) or 0, 0, item.magazineSize + (chambers(item) and 1 or 0))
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
-- stop and free the current gun's clips (switching straight from one gun to another never did,
-- so the old clips piled up on the Animator)
local function releaseTracks()
	safeStop(aimTrack, 0.06)
	safeStop(shootAimTrack, 0.03)
	safeStop(reloadTrack, 0.03)
	safeStop(pumpTrack, 0.03)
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
	aimTrack, shootAimTrack, reloadTrack, pumpTrack = nil, nil, nil, nil
	startReloadTrack, endReloadTrack, equipAnimTrack = nil, nil, nil
end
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
	local newId, free = item.weaponId or item.id, 0
	if equippedModel and heldId and heldId ~= newId then free = Holster.leave(equippedModel, heldId) end
	releaseTracks()
	local again = heldId == newId and equippedModel ~= nil
	mountWeaponModel(item)
	heldId = newId
	_G.GUN_FEEL = Feel.of(newId, item) -- RECameraController, SightView
	local drawn = again or Holster.enter(function() return equippedModel end, newId, free)
	updateHudFromEquipped()

	local _equipSlot = slot
	local _equipItem = item
	-- (Dec 11 2026) the clips load straight away and stream in; they used to wait for
	-- PreloadAsync first, so right mouse did nothing for a moment after every equip
	task.spawn(prewarmWeaponAnims, _equipItem)
	task.spawn(function()  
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
		if not drawn and _equipItem.equipAnimId and _equipItem.equipAnimId ~= "" and _equipItem.equipAnimId ~= "rbxassetid://0" then
			safeDestroy(equipAnimTrack)
			local equipAnim = Instance.new("Animation")
			equipAnim.AnimationId = LocalAnimations.resolve(_equipItem.equipAnimId)
			equipAnimTrack = animator:LoadAnimation(equipAnim)
			equipAnimTrack.Priority = Enum.AnimationPriority.Action3
			equipAnimTrack.Looped = false
			equipAnimTrack:Play(0.05, 1, _equipItem.perk and _equipItem.perk.draw or 1)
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
	if equippedModel and heldId and not isDead then Holster.leave(equippedModel, heldId) end
	heldId = nil
	_G.GUN_FEEL = nil
	destroyWeaponModel()
	sendEquip(nil)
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
-- adopt step: the server's gun (WeaponDisplayService) replaces our instant copy as soon as both
-- its model and its grip have replicated. An older server gun still in the hand after a fast swap
-- is hidden here until the server takes it away. No server gun within 6 s (it isn't in the
-- server's inventory): ours simply stays.
RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if not adoptSeq and now > staleUntil then return end
	local char = player.Character
	if not char then return end
	local hand = getRightHand(char)
	for _, c in ipairs(char:GetChildren()) do
		if c:GetAttribute("_TLNServerWeapon") == true then
			local seq = c:GetAttribute("EquipSeq")
			if adoptSeq and seq == adoptSeq and hand then
				local handle = c:FindFirstChild("Handle", true) or c:FindFirstChildWhichIsA("BasePart", true)
				local srv = nil
				if handle then
					for _, m in ipairs(hand:GetChildren()) do
						if m:IsA("Motor6D") and m.Name == "WeaponGrip" and m.Part1 == handle then srv = m break end
					end
				end
				if srv then
					liveSeq, adoptSeq = adoptSeq, nil
					if equippedGripC0 then srv.C0 = equippedGripC0 end
					for _, m in ipairs(hand:GetChildren()) do
						if m ~= srv and m:IsA("Motor6D") and m.Name == "WeaponGrip" then m:Destroy() end
					end
					if equippedModel and equippedModel ~= c then equippedModel:Destroy() end
					equippedModel, equippedHandle = c, handle
					if weaponHidden then
						for _, d in ipairs(c:GetDescendants()) do
							if d:IsA("BasePart") then d.LocalTransparencyModifier = 1 end
						end
						local r = equipRemote()
						if r then r:FireServer("hide", true) end
					end
				end
			elseif seq ~= liveSeq and seq ~= adoptSeq and not c:GetAttribute("_StaleHidden") then
				c:SetAttribute("_StaleHidden", true) -- local to this client
				for _, d in ipairs(c:GetDescendants()) do
					if d:IsA("BasePart") then d.LocalTransparencyModifier = 1 end
				end
			end
		end
	end
	if adoptSeq and now > adoptUntil then adoptSeq = nil end
end)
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
	if _G.OnGunAction then _G.OnGunAction(item, pumpTrack and pumpTrack.Length > 0.1 and pumpTrack.Length or 0.45) end
end
local function weaponIsLong(item)
	return item.twoHanded == true or ({ M4 = true, SMG = true, HuntingRifle = true, Shotgun = true, Type20 = true, ASVAL = true, VSS = true, SIG552 = true, M16 = true, RPG7 = true, AK12M = true, M95 = true, Gustaf = true })[item.id] == true
end
local function reloadWeapon()
	if Holster.busy() then return end -- the gun is not in the hands yet
	if isWeaponActionBlocked() then return end
	if isReloading then return end
	local item = getEquippedItem()
	if not item then return end
	syncWeaponDataFromRegistry(item)
	ensureAmmoFields(item)
	if item.currentAmmo >= fullLoad(item) then return end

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
	local dry = item.currentAmmo <= 0
	if item.shellReload == true and _G.OnReloadBegin then
		_G.OnReloadBegin(item, startReloadTrack and startReloadTrack.Length > 0.05 and startReloadTrack.Length or 0.3, dry, startReloadTrack)
	end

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
			if _G.OnRoundLoad then _G.OnRoundLoad(item, item.reloadTime * (_G.RELOAD_SHARE or 1) * (_G.ARM_HURT and 1.3 or 1)) end
			task.wait(item.reloadTime * (_G.RELOAD_SHARE or 1) * (_G.ARM_HURT and 1.3 or 1))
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
		if _G.OnReloadFinish then _G.OnReloadFinish(item) end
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

		if item and item.pumpAction == true and dry then
			playPump(item) -- only an empty gun needs a round pumped in
		end
		return
	end
	-- the clip is stretched to the gun's own reload time (it used to run at its own speed, so the hand was
	-- still at the belt when the SMG was ready). With a round still chambered you are done once the new
	-- magazine is in; an empty gun also has to be racked.
	playReloadStep(item)
	local whole = item.reloadTime * (_G.RELOAD_SHARE or 1) * (_G.ARM_HURT and 1.3 or 1)
	if item.launcher and _G.HandWork then
		if reloadTrack then reloadTrack:Stop(0) end
		_G.HandWork(item.id == "RPG7" and "rocket7" or "shell84", nil, whole)
	end
	if reloadTrack and reloadTrack.Length > 0.1 then reloadTrack:AdjustSpeed(reloadTrack.Length / whole) end
	if _G.OnReloadBegin then _G.OnReloadBegin(item, whole, dry, reloadTrack) end
	local marks = _G.GUN_RELOAD_MARKS and ((item.id == "HuntingRifle" or item.id == "M95") and _G.GUN_RELOAD_MARKS.bolt or _G.GUN_RELOAD_MARKS.pistol)
	local wait = whole
	if not dry and chambers(item) then wait = whole * ((weaponIsLong(item) and 0.585 or (marks and marks.seat or 0.55)) + 0.07) end
	task.wait(wait)
	if not dry and wait < whole and reloadTrack and reloadToken == myToken then reloadTrack:Stop(0.25) end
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
	local need  = math.max(0, fullLoad(item) - item.currentAmmo)
	local moved = free and need or math.min(need, ammoItem.quantity)
	item.currentAmmo += moved
	if not free then consumeAmmoFromSlot(ammoSlot, moved) end
	isReloading = false
	_G.IS_RELOADING = false
	reloadSessionSlot = nil
	if _G.OnReloadFinish then _G.OnReloadFinish(item) end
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
	if isReloading and _G.OnReloadStop then _G.OnReloadStop() end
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
	setWeaponHidden(true) -- for everyone else too (WeaponDisplayService)
	for _, obj in ipairs(equippedModel:GetDescendants()) do
		if obj:IsA("BasePart") or obj:IsA("MeshPart") or obj:IsA("UnionOperation") then
			obj.LocalTransparencyModifier = 1
		end
	end
	if equippedHandle then equippedHandle.LocalTransparencyModifier = 1 end
end
_G.ShowEquippedWeapon = function()
	if not equippedModel then return end
	setWeaponHidden(false)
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
	if Holster.busy() then return end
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
	if _G.STANCE ~= 2 then safeStop(aimTrack, 0.12) end -- lying down the gun stays at the shoulder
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
	t.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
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
	heavy   = { hip = 3.4, ads = 1.7,  bloom = 0.10, cap = 2.0, zoom = 1.2 },
}
local BLOOM_RECOVER = 7 -- degrees per second
local bloom = 0
-- Camera recoil by class (Dec 11 2026): the share of the registry kick that moves the VIEW; the gun
-- model takes the rest (WeaponJuice). Full auto used to throw the view ~5 deg a shot and climb ~9 deg
-- a second on the M4. ADS and crouching steady it further (see shoot).
local CAM_RECOIL = { pistol = 0.6, smg = 0.24, rifle = 0.26, shotgun = 0.5, sniper = 0.55, heavy = 0.12 }
-- sideways drift over a string of shots: a short pattern you can learn and pull against (x recoilYawMax)
local YAW_PATTERN = { 0.35, 0.55, 0.3, -0.15, -0.45, -0.35, 0.05, 0.4 }
local recoilShot, lastRecoilAt = 0, 0
-- where a round really goes: from the gun line to the point under the crosshair (shared with
-- CrosshairController, which marks a blocked gun)
local AimLine = require(ReplicatedStorage:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("AimLine"))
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
	local up = ads and math.clamp(tonumber(_G.ADS_ALPHA) or 1, 0, 1) or 0 -- how far the sights are up
	local s = (tonumber(item.hipSpread) or c.hip) * (1 - up) + (tonumber(item.adsSpread) or c.ads) * up
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum.MoveDirection.Magnitude > 0.1 then s *= 1.5 - 0.2 * up end
	s *= Stance.SPREAD[_G.STANCE or 0] or 1
	-- (Dec 11 2026) a single-shot gun's own spread is part of the cone the crosshair shows (the server
	-- used to add it on top, unseen)
	if (tonumber(item.pellets) or 1) <= 1 then s += tonumber(item.spread) or 0 end
	local mods = Attach.mods(player, item.weaponId or item.id)
	if mods then s *= mods.hip + (mods.ads - mods.hip) * up end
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
		local wid = item.weaponId or item.id
		local scoped, reticle, zoom = Attach.sight(player, wid, item)
		local mods = Attach.mods(player, wid)
		_G.ADS_ZOOM = tonumber(zoom) or tonumber(item.adsZoom) or SPREAD_CLASS[weaponClass(item)].zoom
		_G.WEAPON_SCOPE, _G.WEAPON_RETICLE = scoped == true, reticle
		local on = scoped ~= true and Attach.gun(wid) and Attach.fitted(Attach.setFor(player, wid), "sight") or nil
		-- a sight without a tube: first person, through the glass (SightView). In the WAR a bare gun too, through its iron sights
		local first = workspace:GetAttribute("MatchMode") == "War" or not _G.TLN_SETTINGS or _G.TLN_SETTINGS.AimFirst ~= false
		if not first then on = nil elseif not on and scoped ~= true and _G.TLN_IRON and _G.TLN_IRON[wid] then on = "IRON" end
		_G.WEAPON_SIGHT = on
		_G.WEAPON_ADSWALK = (item.perk and item.perk.freeMove) and 2 or (mods and mods.adsWalk or 1)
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
		_G.WEAPON_SCOPE, _G.WEAPON_SIGHT = false, nil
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

-- a round that meets something on our screen: draw the hit and the body's jolt at once. The server decides
-- the damage as before; its echo of the same hit is skipped (HitEffectClient, HitReactions).
local Body = require(game:GetService("ReplicatedStorage").HorrorGame.Modules:WaitForChild("BodyHealth"))
local function hitPower(damage, pellets) return math.clamp(0.45 + Body.feel(damage, pellets) * 0.036, 0.5, 2.1) end
local function predictHit(item, hit, dir)
	if not hit or (tonumber(item.pellets) or 1) > 1 or not _G.TLN_PredictImpact then return end
	local part = hit.Instance
	if not part or part:GetAttribute("SpellShootable") then return end
	local model = part:FindFirstAncestorOfClass("Model")
	local hum = model and model:FindFirstChildOfClass("Humanoid")
	local body = hum ~= nil and not part:GetAttribute("BulletShield")
	if body and (hum.Health <= 0 or model:GetAttribute("Ally") == true or Players:GetPlayerFromCharacter(model)) then return end
	if body and player:GetAttribute("InGame") ~= true and not onRange() then return end
	local head = part.Name == "Head" or (part.Name == "Handle" and part.Position.Y > hit.Position.Y - 1 and model:FindFirstChild("Head") and (part.Position - model.Head.Position).Magnitude < 1.5)
	local power = hitPower(item.damage, item.pellets)
	_G.TLN_PredictImpact({ position = hit.Position, normal = hit.Normal, hitPart = part, isHumanoid = body, dir = dir, power = power, zone = head and "head" or nil,
		skinId = tostring(player:GetAttribute("WeaponSkin_" .. tostring(item.weaponId or item.id)) or "Standard") })
	if body and _G.TLN_PredictHit then _G.TLN_PredictHit(part, hit.Position, dir, power * (head and 1.2 or 1)) end
end

-- (Dec 23 2026) the minigun: the barrels have to be up to speed before the first round goes. Pulling the trigger or
-- aiming spins them; a heavy gun also slows you down (RECameraController reads _G.GUN_SLOW). BULLET STORM skips the wait
-- and the ammunition.
_G.GUN_SPIN = 0
local function storming(item)
	return item ~= nil and item.spinUp ~= nil and (tonumber(player:GetAttribute("StormUntil")) or 0) > workspace:GetServerTimeNow()
end
local spinSound, spinShown = nil, 0
RunService.Heartbeat:Connect(function(dt)
	local item = equippedSlot and getEquippedItem() or nil
	local up = item and tonumber(item.spinUp)
	local slow = item and tonumber(item.heavy) or nil
	if slow and (_G.GUN_SPIN or 0) > 0.3 then slow *= 0.82 end
	if _G.GUN_SLOW ~= slow then _G.GUN_SLOW = slow end
	local want = up and not isReloading and not isWeaponActionBlocked() and (isHoldingFire or _G.IS_ADS == true) and ((item.currentAmmo or 0) > 0 or storming(item))
	local spin = _G.GUN_SPIN or 0
	if not up then spin = 0
	elseif storming(item) then spin = 1
	elseif want then spin = math.min(1, spin + dt / up)
	else spin = math.max(0, spin - dt / 1.1) end
	_G.GUN_SPIN = spin
	-- the motor, rising with it
	if spin > 0.02 and equippedHandle and equippedHandle.Parent and item and item.spinSoundId then
		if not spinSound or spinSound.Parent ~= equippedHandle then
			if spinSound then spinSound:Destroy() end
			spinSound = Instance.new("Sound")
			spinSound.Name, spinSound.SoundId, spinSound.Looped, spinSound.Volume = "BarrelMotor", item.spinSoundId, true, 0
			spinSound.Parent = equippedHandle
			spinSound:Play()
		end
		spinSound.Volume = 0.28 * spin
		spinSound.PlaybackSpeed = 0.55 + 0.75 * spin
	elseif spinSound then
		spinSound:Destroy()
		spinSound = nil
	end
end)

local queuedShot = 0 -- os.clock() of a shot that is waiting for the gun to come up / be ready
local function shoot()
	if Holster.busy() then return end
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
	if queuedShot > os.clock() then return end -- on its way up already
	if isReloading then
		-- feeding rounds in one by one: the trigger stops you there and the gun comes up (Dec 23 2026)
		local it = getEquippedItem()
		if it and it.shellReload == true and it.currentAmmo > 0 and _G.CancelReload then
			_G.CancelReload()
			queuedShot = os.clock() + 0.22
			startAim()
			autoAimActive = true
		end
		return
	end
	if _G.INVENTORY_OPEN == true or _G.FORCE_MOUSE_DEFAULT == true then return end
	if _G.IS_SPRINTING == true then
		-- out of a run: the gun has to come up first (this press used to do nothing at all)
		if queuedShot == 0 then
			queuedShot = os.clock() + (_G.GUN_FEEL and _G.GUN_FEEL.raise or 0.2)
			if not _G.IS_AIMING then autoAimActive = true end
			startAim()
		end
		return
	end
	local item = getEquippedItem()
	if not item then return end
	local now = os.clock()
	local fireRate = math.max(0.1, tonumber(item.fireRate) or 3)
	local cooldown = 1 / fireRate
	if now - lastShotAt < cooldown then
		-- a press a moment too early still counts
		if not isHoldingFire and cooldown - (now - lastShotAt) < 0.16 then queuedShot = lastShotAt + cooldown end
		return
	end
	queuedShot = 0
	if item.spinUp and (_G.GUN_SPIN or 0) < 1 and item.currentAmmo > 0 and not storming(item) then return end -- not up to speed yet
	if item.currentAmmo <= 0 and not storming(item) then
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
	-- (Dec 11 2026) full auto keeps its real cadence: the leftover time carries over instead of
	-- every shot waiting for the next frame (a 12/s gun fired 10/s at 60 fps)
	if isHoldingFire and now - lastShotAt < cooldown * 1.5 then
		lastShotAt += cooldown
	else
		lastShotAt = now
	end
	if not storming(item) then item.currentAmmo -= 1 end
	local camera = workspace.CurrentCamera
	if not camera then return end
	local muzzle = getOrCreateMuzzle()
	local muzzleOrigin = muzzle and muzzle.WorldPosition or camera.CFrame.Position
	local range = tonumber(item.range) or 250

	local camPos  = camera.CFrame.Position
	-- hipfire strays, ADS is tight (see SPREAD_CLASS); every shot blooms the cone
	local mark = _G.SIGHT_VIEW == true and _G.SIGHT_AIM or _G.SCOPE_VIEW == true and _G.SCOPE_AIM or nil -- through a sight: where its mark is, kick and all
	local camDir = coneDirection(mark and (camera.CFrame * CFrame.Angles(mark.X, mark.Y, 0)).LookVector or camera.CFrame.LookVector, currentSpreadDeg(item))
	-- (Dec 11 2026) the round leaves from the gun, not the camera (AimLine), toward the point under the
	-- crosshair, so it meets cover the gun is behind. What it hits on OUR screen goes with the shot
	-- (WeaponServer favours the shooter) and the tracer flies there (WeaponJuice: LAST_SHOT_END).
	local shotOrigin, dir, clientHit, aimPoint = AimLine.solve(player.Character, camera.CFrame, camDir, range)
	_G.LAST_SHOT_END = clientHit and clientHit.Position or aimPoint
	local cls = SPREAD_CLASS[weaponClass(item)]
	bloom = math.min(cls.cap, bloom + cls.bloom)
	fireWeaponEvent:FireServer({
		weaponId       = item.weaponId or item.id,
		critChance     = tonumber(item.critChance) or 0,
		damage         = tonumber(item.damage) or 20,
		range          = range,
		origin         = shotOrigin,
		direction      = dir,
		aimPoint       = aimPoint,
		hitMultipliers = item.hitMultipliers,
		pellets        = tonumber(item.pellets) or 1,
		spread         = tonumber(item.spread) or 0,
		ragdollForce   = tonumber(item.ragdollForce) or 18,
		hitPart        = clientHit and clientHit.Instance or nil,
		hitPos         = clientHit and clientHit.Position or nil,
	})
	do
		local m = Attach.mods(player, item.weaponId or item.id)
		local can = m and m.quiet and item.silent ~= true -- a silencer on it
		playOneShot(equippedHandle or player:WaitForChild("PlayerGui"), can and "rbxassetid://9119135228" or item.fireSoundId, can and 0.6 or tonumber(item.fireVolume) or 0.9)
	end
	if item.cycleSoundId then playOneShot(equippedHandle, item.cycleSoundId, 0.3) end -- the bolt is louder than the shot
	if _G.OnWeaponShot then _G.OnWeaponShot() end
	if _G.OnGunShot then _G.OnGunShot(item) end -- WeaponJuice: flash, recoil, brass, slide
	predictHit(item, clientHit, dir) -- what it hits shows now, not a round trip later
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
	if _G.TriggerCameraShake and (cls == SPREAD_CLASS.shotgun or cls == SPREAD_CLASS.sniper or (tonumber(item.recoilPitch) or 0) >= 18) then
		_G.TriggerCameraShake(0.22, 0.14)
	end
	if _G.AddCameraRecoil then
		local rPitch   = tonumber(item.recoilPitch)   or 0.55
		local rYawMax  = tonumber(item.recoilYawMax)  or 0.45
		local rRollMax = tonumber(item.recoilRollMax) or 0.12
		local rBack    = tonumber(item.recoilBack)    or 0.03
		local camK = CAM_RECOIL[weaponClass(item)] or 0.6
		if _G.ARM_HURT then camK /= _G.ARM_HURT end -- a broken arm (BodyHud)
		local mods = Attach.mods(player, item.weaponId or item.id)
		if _G.IS_ADS == true then camK *= 0.7 * (item.perk and item.perk.adsRecoil or 1) end
		if (_G.STANCE or 0) > 0 then
			local cl = weaponClass(item)
			camK *= ((cl == "heavy" or cl == "sniper") and Stance.KICK_HEAVY or Stance.KICK)[_G.STANCE] * (mods and mods.crouchKick or 1)
		end
		if mods then camK *= mods.kick rYawMax *= mods.yaw end
		if _G.SIGHT_VIEW == true and _G.SIGHT_KICK then _G.SIGHT_KICK(math.clamp(rPitch / 12, 0.4, 1.6) * (mods and mods.kick or 1) * (item.perk and item.perk.adsRecoil or 1)) end
		if _G.SCOPE_VIEW == true and _G.SCOPE_KICK then _G.SCOPE_KICK(math.clamp(rPitch / 16, 0.25, 1.4) * (mods and mods.kick or 1)) end
		recoilShot = (now - lastRecoilAt < 0.45) and recoilShot + 1 or 1
		lastRecoilAt = now
		local drift = YAW_PATTERN[(recoilShot - 1) % #YAW_PATTERN + 1] + (math.random() - 0.5) * 0.5
		_G.AddCameraRecoil(
			math.rad(rPitch * camK),
			math.rad(drift * rYawMax * camK),
			math.rad((math.random() - 0.5) * rRollMax * camK),
			rBack * camK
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
RunService.Heartbeat:Connect(function()
	if queuedShot > 0 and os.clock() >= queuedShot then
		queuedShot = 0
		if equippedSlot and not isReloading and not isWeaponActionBlocked() and _G.IS_SPRINTING ~= true then shoot() end
	end
end)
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
local lyingAim = false
RunService.Heartbeat:Connect(function()
	-- lying down the gun is up all the time; on the feet again it comes down
	local lies = _G.STANCE == 2 and equippedSlot ~= nil and aimTrack ~= nil
	if lies and not aimTrack.IsPlaying then aimTrack:Play(0.25, 1, 1)
	elseif lyingAim and not lies and aimTrack and aimTrack.IsPlaying and _G.IS_AIMING ~= true then safeStop(aimTrack, 0.25) _G.WEAPON_ANIM_DIRTY = true end
	lyingAim = lies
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
-- (real weapons 5) Dec 24 2026

-- (reload share) Dec 25 2026

-- (holster 1) Dec 25 2026

-- (body 1) Dec 25 2026

-- (pace 1) Dec 25 2026

-- (sight 1) Dec 25 2026

-- (aim 1) Dec 25 2026

-- (feel 1) Dec 26 2026

-- (stance 1) Dec 26 2026

-- (shell 1) Jan 1 2027

-- (recoil 1) Jan 1 2027

-- (silencer 1) Jan 1 2027

-- (exclusive 1) Jan 1 2027

-- (guns 5) Jan 2 2027

-- (ak12m 1) Jan 2 2027
