local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player    = Players.LocalPlayer
local character = player.Character or player.CharacterAdded:Wait()
local humanoid  = character:WaitForChild("Humanoid", 10)
local animator  = humanoid:WaitForChild("Animator", 10)

local function killAnimate()
	for _, obj in ipairs(character:GetChildren()) do
		if obj.Name == "Animate" then obj:Destroy() end
	end
	for _, t in ipairs(animator:GetPlayingAnimationTracks()) do
		t:Stop(0)
	end
	-- That also stops our own idle/locomotion track; ask the Heartbeat loop
	-- below to re-apply the current animation so the player isn't left frozen.
	_G.WEAPON_ANIM_DIRTY = true
end
killAnimate()
task.delay(0.05, killAnimate)
task.delay(0.3,  killAnimate)
task.delay(1.0,  killAnimate)

character.ChildAdded:Connect(function(child)
	if child.Name == "Animate" then
		task.defer(function() child:Destroy() end)
	end
end)

_G.MOVE_SPEEDS = {
	Walk = 13, Sprint = 19, Crouch = 6,
	AnimWalkBase = 13, AnimSprintBase = 19, AnimCrouchBase = 6,
}
_G.SetMoveSpeeds = function(walk, sprint, crouch)
	if walk   then _G.MOVE_SPEEDS.Walk   = walk   end
	if sprint then _G.MOVE_SPEEDS.Sprint = sprint end
	if crouch then _G.MOVE_SPEEDS.Crouch = crouch end
end

local ANIM_IDS = {
	idle            = "rbxassetid://94226869585705",
	walkFwd         = "rbxassetid://136437868986626",
	walkBack        = "rbxassetid://136437868986626",
	strafeL         = "rbxassetid://121663926330113",
	strafeR         = "rbxassetid://104692756158893",
	sprint          = "rbxassetid://127608805495876",
	heal            = "rbxassetid://115108432026185",
	pickup          = "rbxassetid://111733759557100",
	injuredSprint   = "rbxassetid://78032042090460",
	injuredIdle     = "rbxassetid://94226869585705",
	injuredWalkFwd  = "rbxassetid://71317741538121",
	injuredWalkBack = "rbxassetid://71317741538121",
	injuredStrafeL  = "rbxassetid://93408942757589",
	injuredStrafeR  = "rbxassetid://130144087716127",
	crouchIdle      = "rbxassetid://96873666448441",
	crouchFwd       = "rbxassetid://110703237984052",
	crouchBack      = "rbxassetid://110703237984052",
	crouchL         = "rbxassetid://110703237984052",
	crouchR         = "rbxassetid://110703237984052",
	-- diagonals (no old upload: the walk is the fallback)
	walkFwdL        = "rbxassetid://136437868986626",
	walkFwdR        = "rbxassetid://136437868986626",
	walkBackL       = "rbxassetid://136437868986626",
	walkBackR       = "rbxassetid://136437868986626",
}

-- The uploaded IDs above belong to another account and won't load in this
-- experience. Each slot now plays a KeyframeSequence stored in
-- ReplicatedStorage.PlayerAnimSaves (see LocalAnimations); the IDs above are
-- only a fallback if a clip is missing.
local LocalAnimations = require(game:GetService("ReplicatedStorage")
	:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("LocalAnimations"))

local ANIM_CLIPS = {
	idle            = "Player/Idle",
	walkFwd         = "Player/Walk Forward",
	walkBack        = "Player/Walk Back",
	strafeL         = "Player/Walk Left",
	strafeR         = "Player/Walk Right",
	sprint          = "Player/Sprint",
	heal            = "Player/Healing",
	pickup          = "Player/Pickup",
	injuredSprint   = "Player/Sprint Hurt",
	injuredIdle     = "Player/Idle Hurt",
	injuredWalkFwd  = "Player/Walk Forward Hurt",
	injuredWalkBack = "Player/Walk Hurt Back",   -- generated (no hand-made clip)
	injuredStrafeL  = "Player/Walk Left Hurt",
	injuredStrafeR  = "Player/Walk Right Hurt",
	crouchIdle      = "Player/Crouch (Idle)",
	crouchFwd       = "Player/Crouch (Walk)",
	crouchBack      = "Player/Crouch Walk Back",
	crouchL         = "Player/Crouch Walk Left",
	crouchR         = "Player/Crouch Walk Right",
	walkFwdL        = "Player/Walk Forward Left",
	walkFwdR        = "Player/Walk Forward Right",
	walkBackL       = "Player/Walk Back Left",
	walkBackR       = "Player/Walk Back Right",
}

local ANIM_PRIORITY = {
	idle        = Enum.AnimationPriority.Idle,
	injuredIdle = Enum.AnimationPriority.Idle,
	crouchIdle  = Enum.AnimationPriority.Idle,
	heal        = Enum.AnimationPriority.Action4,
	pickup      = Enum.AnimationPriority.Action4,
}
local ANIM_LOOPED = { heal = false, pickup = false }

local function loadTrack(id, priority, looped)
	local anim  = Instance.new("Animation")
	anim.AnimationId = LocalAnimations.resolve(id)
	local track = animator:LoadAnimation(anim)
	track.Priority = priority
	track.Looped   = (looped ~= false)
	return track
end

local tracks = {}
for k, fallbackId in pairs(ANIM_IDS) do
	local id     = LocalAnimations.get(ANIM_CLIPS[k]) or fallbackId
	local pri    = ANIM_PRIORITY[k]    or Enum.AnimationPriority.Movement
	local looped = ANIM_LOOPED[k]
	tracks[k]    = loadTrack(id, pri, looped == nil and true or looped)
end

-- Jump / fall overlay. These clips only drive the legs and torso, so whatever
-- the arms are doing (holding a gun, aiming) carries on through the jump.
local jumpTrack = loadTrack(LocalAnimations.get("Player/Jump") or "rbxassetid://0", Enum.AnimationPriority.Action, false)
local fallTrack = loadTrack(LocalAnimations.get("Player/Fall") or "rbxassetid://0", Enum.AnimationPriority.Action, true)
-- landing from a real drop: knees give (legs + torso only)
local landId = LocalAnimations.get("Player/Land")
local landTrack = landId and loadTrack(landId, Enum.AnimationPriority.Action2, false) or nil
local fallSince = nil
humanoid.StateChanged:Connect(function(_, new)
	if new == Enum.HumanoidStateType.Jumping then
		fallTrack:Stop(0.1)
		jumpTrack:Play(0.05)
	elseif new == Enum.HumanoidStateType.Freefall then
		fallSince = fallSince or os.clock()
		task.delay(jumpTrack.IsPlaying and 0.25 or 0, function()
			if humanoid:GetState() == Enum.HumanoidStateType.Freefall and not fallTrack.IsPlaying then
				fallTrack:Play(0.25)
			end
		end)
	elseif new == Enum.HumanoidStateType.Landed or new == Enum.HumanoidStateType.Running
		or new == Enum.HumanoidStateType.RunningNoPhysics then
		jumpTrack:Stop(0.12)
		fallTrack:Stop(0.15)
		if fallSince and os.clock() - fallSince > 0.55 and landTrack and not humanoid.Sit then
			landTrack:Play(0.05)
		end
		fallSince = nil
	end
end)

-- hit flinch: torso + head jolt when you take a real hit (the arms keep
-- whatever they hold, the clip has no arm poses)
local flinchId = LocalAnimations.get("Player/Hit Flinch")
local flinchTrack = flinchId and loadTrack(flinchId, Enum.AnimationPriority.Action2, false) or nil
local lastHealth, lastFlinch = humanoid.Health, 0
humanoid.HealthChanged:Connect(function(h)
	local drop = lastHealth - h
	lastHealth = h
	if not flinchTrack or h <= 0 or drop < 4 then return end
	if _G.IS_GRABBED or _G.IS_PARRYING or _G.HEAT_ACTION or humanoid.Sit then return end
	if os.clock() - lastFlinch < 0.35 then return end
	lastFlinch = os.clock()
	flinchTrack:Play(0.04)
end)

local actionSet = { heal = true, pickup = true }
local locomotionTracks = {}
for name, t in pairs(tracks) do
	if not actionSet[name] then table.insert(locomotionTracks, t) end
end

local weaponAnimCache = weaponAnimCache or {}
	weaponAnimCache = {}

local function getOrLoadWeaponTrack(animId, looped, priority)
	if not animId or animId == "" or animId == "rbxassetid://0" or animId == "0" then return nil end
	
	if not animId:match("^rbxassetid://") and animId:match("^%d+$") then
		animId = "rbxassetid://" .. animId
	end
	weaponAnimCache = weaponAnimCache or {}
	if weaponAnimCache[animId] then return weaponAnimCache[animId] end
	local t = loadTrack(animId, priority or Enum.AnimationPriority.Idle, looped ~= false)
	weaponAnimCache[animId] = t
	return t
end

local function clearWeaponAnimCache()
	for _, t in pairs(weaponAnimCache or {}) do
		pcall(function() t:Stop(0) end)
		pcall(function() t:Destroy() end)
	end
	weaponAnimCache = weaponAnimCache or {}
	weaponAnimCache = {}
end

local BLEND_IN  = 0.22
local BLEND_OUT = 0.25

local currentTrack = nil

local function playAnim(track)
	if not track then return end
	if track == currentTrack and track.IsPlaying then return end

	local prev = currentTrack
	currentTrack = track

	if prev and prev ~= track and prev.IsPlaying then
		prev:Stop(BLEND_OUT)
	end

	for _, t in ipairs(locomotionTracks) do
		if t ~= track and t ~= prev and t.IsPlaying then
			t:Stop(BLEND_OUT)
		end
	end
	for _, t in pairs(weaponAnimCache or {}) do
		if t ~= track and t.IsPlaying
			and (t.Priority == Enum.AnimationPriority.Idle
			  or t.Priority == Enum.AnimationPriority.Movement) then
			t:Stop(BLEND_OUT)
		end
	end

	if not track.IsPlaying then
		track:Play(BLEND_IN)
	end
end

local actionTokens = {}

local function playAction(name)
	local t = tracks[name]
	if not t then return end

	local token = (actionTokens[name] or 0) + 1
	actionTokens[name] = token

	if t.IsPlaying then
		t:Stop(0.05)
	end
	t.TimePosition = 0
	t:Play(0.12, 1, 1)

	local duration = math.max(t.Length, 0.3)
	task.delay(duration, function()
		if actionTokens[name] == token and t.IsPlaying then
			t:Stop(0.18)
		end
	end)
end

_G.PlayHealAnim   = function() playAction("heal")   end
_G.PlayPickupAnim = function() playAction("pickup") end

local function getMoveDir()
	local w = UserInputService:IsKeyDown(Enum.KeyCode.W)
	local s = UserInputService:IsKeyDown(Enum.KeyCode.S)
	local a = UserInputService:IsKeyDown(Enum.KeyCode.A)
	local d = UserInputService:IsKeyDown(Enum.KeyCode.D)
	if not (w or s or a or d) then return "idle" end
	local side = (a and not d) and "L" or ((d and not a) and "R" or nil)
	if w and not s then return side and ("fwd" .. side) or "fwd" end
	if s and not w then return side and ("back" .. side) or "back" end
	if a and not d then return "left"  end
	if d and not a then return "right" end
	return "fwd"
end

local function getWeaponItem()
	if not _G.EQUIPPED_WEAPON_SLOT then return nil end
	return (_G.INVENTORY or {})[_G.EQUIPPED_WEAPON_SLOT]
end

local function firstAnimId(item, keys)
	if not item then return nil end
	for _, key in ipairs(keys) do
		local value = item[key]
		if value and value ~= "" and value ~= "0" and value ~= "rbxassetid://0" then
			return value
		end
	end
	return nil
end

local WEAPON_WALK_ANIM_KEYS = {
	fwd = {
		"WalkForwardAnimID", "WalkFowardAnimID", "walkForwardAnimId", "walkFowardAnimId", "weaponWalkForwardAnimId", "weaponWalkFowardAnimId", "weaponWalkFwdId",
	},
	back = {
		"WalkBackAnimID", "WalkBackwardAnimID", "walkBackAnimId", "walkBackwardAnimId", "weaponWalkBackAnimId", "weaponWalkBackwardAnimId", "weaponWalkBackId",
	},
	left = {
		"WalkLeftAnimID", "walkLeftAnimId", "weaponWalkLeftAnimId", "weaponWalkLeftId",
	},
	right = {
		"WalkRightAnimID", "walkRightAnimId", "weaponWalkRightAnimId", "weaponWalkRightId",
	},
}

local WEAPON_CROUCH_ANIM_KEYS = {
	idle = {
		"CrouchIdleAnimID", "crouchIdleAnimId", "weaponCrouchIdleAnimId",
	},
	fwd = {
		"CrouchForwardAnimID", "CrouchFowardAnimID", "crouchForwardAnimId", "crouchFowardAnimId", "weaponCrouchForwardAnimId", "weaponCrouchFowardAnimId", "weaponCrouchFwdId",
	},
	back = {
		"CrouchBackAnimID", "CrouchBackwardAnimID", "crouchBackAnimId", "crouchBackwardAnimId", "weaponCrouchBackAnimId", "weaponCrouchBackwardAnimId", "weaponCrouchBackId",
	},
	left = {
		"CrouchLeftAnimID", "crouchLeftAnimId", "weaponCrouchLeftAnimId", "weaponCrouchLeftId",
	},
	right = {
		"CrouchRightAnimID", "crouchRightAnimId", "weaponCrouchRightAnimId", "weaponCrouchRightId",
	},
}

-- diagonals keep their own walk; weapons, limping and crouching use the
-- straight forward / back clip (DIAG_BASE)
local DIAG_BASE = { fwdL = "fwd", fwdR = "fwd", backL = "back", backR = "back" }
local DIR_MAP = {
	fwdL  = { normal="walkFwdL",  injured="injuredWalkFwd",  crouch="crouchFwd"  },
	fwdR  = { normal="walkFwdR",  injured="injuredWalkFwd",  crouch="crouchFwd"  },
	backL = { normal="walkBackL", injured="injuredWalkBack", crouch="crouchBack" },
	backR = { normal="walkBackR", injured="injuredWalkBack", crouch="crouchBack" },
	fwd   = { normal="walkFwd",  injured="injuredWalkFwd",  crouch="crouchFwd"  },
	back  = { normal="walkBack", injured="injuredWalkBack", crouch="crouchBack" },
	left  = { normal="strafeL",  injured="injuredStrafeL",  crouch="crouchL"   },
	right = { normal="strafeR",  injured="injuredStrafeR",  crouch="crouchR"   },
}

local function getTargetTrack(dir, sprinting, injured)
	local crouching = _G.IS_CROUCHING == true
	local item      = getWeaponItem()
	-- holding a weapon, limping or crouching: diagonals use the straight clip
	if DIAG_BASE[dir] and (item or injured or crouching) then dir = DIAG_BASE[dir] end

	if crouching then
		if item then
			local keys = (dir == "idle") and WEAPON_CROUCH_ANIM_KEYS.idle or WEAPON_CROUCH_ANIM_KEYS[dir]
			local weaponCrouchId = firstAnimId(item, keys)
			local t = getOrLoadWeaponTrack(weaponCrouchId, true, (dir == "idle") and Enum.AnimationPriority.Idle or Enum.AnimationPriority.Movement)
			if t then return t end
		end

		if dir == "idle" then return tracks.crouchIdle end
		local row = DIR_MAP[dir]
		return tracks[row and row.crouch] or tracks.crouchIdle
	end

	if sprinting and dir ~= "idle" then
		if item then
			local t = getOrLoadWeaponTrack(item.weaponSprintId, true, Enum.AnimationPriority.Movement)
			if t then return t end
		end
		return injured and tracks.injuredSprint or tracks.sprint
	end

	if dir == "idle" then
		if item then
			local t = getOrLoadWeaponTrack(item.idleAnimId, true, Enum.AnimationPriority.Movement)
			if t then return t end
		end
		return injured and tracks.injuredIdle or tracks.idle
	end

	local row = DIR_MAP[dir]
	if item and injured then
		-- Limping while holding the weapon.
		local t = getOrLoadWeaponTrack(firstAnimId(item, { "WalkHurtAnimID" }), true, Enum.AnimationPriority.Movement)
		if t then return t end
	end
	if item then
		local weaponWalkId = firstAnimId(item, WEAPON_WALK_ANIM_KEYS[dir])
		local t = getOrLoadWeaponTrack(weaponWalkId, true, Enum.AnimationPriority.Movement)
		if not t then
			t = getOrLoadWeaponTrack(item.weaponWalkId, true, Enum.AnimationPriority.Movement)
		end
		if t then return t end
		
		if _G.IS_AIMING == true then
			local t = getOrLoadWeaponTrack(item.idleAnimId, true, Enum.AnimationPriority.Movement)
			if t then return t end
		end
		-- Sem walk anim e sem mira: para o idle da arma para não conflitar
		if item.idleAnimId and item.idleAnimId ~= "" then
			local key = item.idleAnimId
			-- Only bare numbers get the prefix; "local:" clip names are cached as-is.
			if key:match("^%d+$") then key = "rbxassetid://" .. key end
			local idleT = weaponAnimCache and weaponAnimCache[key]
			if idleT and idleT.IsPlaying then idleT:Stop(0.2) end
		end
	end

	if injured and row then return tracks[row.injured] or tracks.injuredIdle end
	if row then return tracks[row.normal] or tracks.idle end
	return tracks.idle
end

local lastEquippedSlot = nil
local lastDir       = ""
local lastCrouch    = false
local lastSprinting = false
local lastInjured   = false

-- Vehicle seats ------------------------------------------------------------
-- Seated characters get a seat pose instead of locomotion (W/A/S/D drive the
-- vehicle, not the legs). Roles come from the seat's "Role" attribute
-- (VehicleKit): drive / ride / gunner. Clips: PlayerAnimSaves Drive, Drive
-- Steer L/R (upper-body layers weighted by the steering input), Ride, Ride
-- Armed (legs only, so the weapon clip keeps the arms), Gunner.
local seatTracks = {}
local function seatTrack(name, priority)
	local t = seatTracks[name]
	if t == nil then
		local id = LocalAnimations.get("Player/" .. name)
		t = id and loadTrack(id, priority, true) or false
		seatTracks[name] = t
	end
	return t or nil
end
local seatedRole, seatedArmed = nil, nil
local steerW = 0
local function stopSeat(fade)
	for _, t in pairs(seatTracks) do
		if t and t.IsPlaying then t:Stop(fade or 0.25) end
	end
	seatedRole, seatedArmed, steerW = nil, nil, 0
end
local function seatUpdate(role, seat, dt, injured)
	local armed = getWeaponItem() ~= nil
	local dirty = _G.WEAPON_ANIM_DIRTY
	if dirty then _G.WEAPON_ANIM_DIRTY = false end
	if role ~= seatedRole or armed ~= seatedArmed then
		stopSeat(0.2)
		seatedRole, seatedArmed = role, armed
		jumpTrack:Stop(0.1)
		fallTrack:Stop(0.1)
		dirty = true
		if role == "drive" then
			local b = seatTrack("Drive", Enum.AnimationPriority.Action)
			if b then b:Play(0.3) end
			for _, n in ipairs({ "Drive Steer L", "Drive Steer R" }) do
				local t = seatTrack(n, Enum.AnimationPriority.Action2)
				if t then t:Play(0.3, 0.001) end
			end
		elseif role == "gunner" then
			-- armed: the weapon's own standing stance is already right for the hatch
			if not armed then
				local t = seatTrack("Gunner", Enum.AnimationPriority.Action)
				if t then t:Play(0.35) end
			end
		else
			local t = seatTrack(armed and "Ride Armed" or "Ride", Enum.AnimationPriority.Action)
			if t then t:Play(0.35) end
		end
	end
	if dirty then
		-- base layer: idle, or the equipped weapon's idle (which carries the gun arms)
		lastDir = "idle"
		playAnim(getTargetTrack("idle", false, injured))
	end
	if role == "drive" then
		local target = seat:IsA("VehicleSeat") and seat.SteerFloat or 0
		steerW += (target - steerW) * math.min(1, dt * 8)
		local L, R = seatTracks["Drive Steer L"], seatTracks["Drive Steer R"]
		if L then L:AdjustWeight(math.max(0.001, -steerW), 0.05) end
		if R then R:AdjustWeight(math.max(0.001, steerW), 0.05) end
	end
end


RunService.Heartbeat:Connect(function(dt)
	if not humanoid or not humanoid.Parent then return end

	local slot = _G.EQUIPPED_WEAPON_SLOT
	if slot ~= lastEquippedSlot then
		lastEquippedSlot = slot
		clearWeaponAnimCache()
		_G.WEAPON_ANIM_DIRTY = true
	end

	local seat = humanoid.Sit and humanoid.SeatPart
	if seat then
		seatUpdate(seat:GetAttribute("Role") or "ride", seat, dt or 1 / 60, _G.IS_INJURED == true)
		return
	elseif seatedRole then
		stopSeat(0.25)
		_G.WEAPON_ANIM_DIRTY = true
	end

	local dir       = getMoveDir()
	local sprinting = _G.IS_SPRINTING == true and _G.IS_AIMING ~= true
	local injured   = _G.IS_INJURED == true
	local crouching = _G.IS_CROUCHING == true

	local dirty = _G.WEAPON_ANIM_DIRTY
	if dirty then
		_G.WEAPON_ANIM_DIRTY = false
		lastDir = ""
	end

	if dir ~= lastDir or crouching ~= lastCrouch or sprinting ~= lastSprinting or injured ~= lastInjured or dirty then
		lastDir       = dir
		lastCrouch    = crouching
		lastSprinting = sprinting
		lastInjured   = injured
		playAnim(getTargetTrack(dir, sprinting, injured))
	end

	if currentTrack and currentTrack.IsPlaying and dir ~= "idle" then
		local speeds = _G.MOVE_SPEEDS or {}
		local base = crouching and (speeds.AnimCrouchBase or 6)
			or (sprinting and (speeds.AnimSprintBase or 19) or (speeds.AnimWalkBase or 13))
		if base > 0 then
			currentTrack:AdjustSpeed(humanoid.WalkSpeed / base)
		end
	end
end)

humanoid.Died:Connect(function()
	for _, t in ipairs(animator:GetPlayingAnimationTracks()) do t:Stop(0) end
end)
