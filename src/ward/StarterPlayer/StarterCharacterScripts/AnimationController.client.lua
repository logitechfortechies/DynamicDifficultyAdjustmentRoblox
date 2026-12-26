local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player    = Players.LocalPlayer
local character = player.Character or player.CharacterAdded:Wait()
local humanoid  = character:WaitForChild("Humanoid", 10)
local animator  = humanoid:WaitForChild("Animator", 10)

local function killAnimate()
	-- (Dec 14 2026) only clear the tracks when a stray Animate was actually removed: the
	-- delayed checks below used to stop every track a second after spawning, cutting off
	-- an equip or idle that had just started
	local found = false
	for _, obj in ipairs(character:GetChildren()) do
		if obj.Name == "Animate" then obj:Destroy(); found = true end
	end
	if not found then return end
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
local LocoBlend = require(game:GetService("ReplicatedStorage")
	:WaitForChild("HorrorGame"):WaitForChild("Modules"):WaitForChild("LocoBlend"))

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

local rigType = humanoid.RigType
local function loadTrack(id, priority, looped)
	local anim  = Instance.new("Animation")
	anim.AnimationId = LocalAnimations.resolve(id, rigType)
	local track = animator:LoadAnimation(anim)
	track.Priority = priority
	track.Looped   = (looped ~= false)
	return track
end

local tracks = {}
for k, fallbackId in pairs(ANIM_IDS) do
	local id     = LocalAnimations.get(ANIM_CLIPS[k], rigType) or fallbackId
	local pri    = ANIM_PRIORITY[k]    or Enum.AnimationPriority.Movement
	local looped = ANIM_LOOPED[k]
	tracks[k]    = loadTrack(id, pri, looped == nil and true or looped)
end

-- Jump / fall overlay. These clips only drive the legs and torso, so whatever
-- the arms are doing (holding a gun, aiming) carries on through the jump.
local jumpTrack = loadTrack(LocalAnimations.get("Player/Jump", rigType) or "rbxassetid://0", Enum.AnimationPriority.Action, false)
local fallTrack = loadTrack(LocalAnimations.get("Player/Fall", rigType) or "rbxassetid://0", Enum.AnimationPriority.Action, true)
-- landing from a real drop: knees give (legs + torso only)
local landId = LocalAnimations.get("Player/Land", rigType)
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
local flinchId = LocalAnimations.get("Player/Hit Flinch", rigType)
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
local currentStride = false   -- is currentTrack a stepping (moving) clip?

local function playAnim(track, stride)
	if not track then return end
	if track == currentTrack and track.IsPlaying then currentStride = stride; return end

	local prev = currentTrack
	-- stepping clip to stepping clip: the new one starts in step with the old one (LocoBlend)
	local phase = (stride and currentStride) and LocoBlend.phase(prev) or nil
	currentTrack = track
	currentStride = stride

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
		LocoBlend.start(track, phase, BLEND_IN)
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

_G.PlayHealAnim   = function() if not _G.HandWork then playAction("heal") end end -- HandWork does both with real hands
_G.PlayPickupAnim = function() if not _G.HandWork then playAction("pickup") end end

-- (Dec 14 2026) direction from where the body is actually going, not from the W/A/S/D keys:
-- with a key held during a menu, a grab, a kick, a Heat Action (WalkSpeed 0) or against a
-- wall, the old version kept playing the walk on a character standing still. Measured
-- against the body, and a sector only changes once the direction is 10 degrees past its
-- edge, so the clip can't flick back and forth while the body turns.
local SECTORS = { [0] = "fwd", "fwdR", "right", "backR", "back", "backL", "left", "fwdL" }
local curSector, stalledSince, stalled = nil, nil, false
local pendSector, pendSince = nil, 0
local function getMoveDir()
	local root = character:FindFirstChild("HumanoidRootPart")
	local md = humanoid.MoveDirection
	if not root or md.Magnitude < 0.1 then
		curSector, stalledSince, stalled = nil, nil, false
		return "idle"
	end
	-- pushing but not getting anywhere (wall, menu, grab, WalkSpeed 0): stand once it has
	-- lasted 0.15 s, and only walk again once really moving, so the jitter of a body pressed
	-- against a wall can't flick between the walk and the idle
	local v = root.AssemblyLinearVelocity
	local speed = math.sqrt(v.X * v.X + v.Z * v.Z)
	if stalled then
		if speed < math.max(1.2, math.min(3, humanoid.WalkSpeed * 0.5)) then return "idle" end
		stalled, stalledSince = false, nil
	elseif speed < 1 then
		stalledSince = stalledSince or os.clock()
		if os.clock() - stalledSince > 0.15 then
			stalled, curSector = true, nil
			return "idle"
		end
	else
		stalledSince = nil
	end
	local lv = root.CFrame:VectorToObjectSpace(md)
	local ang = math.deg(math.atan2(lv.X, -lv.Z)) % 360   -- 0 = ahead, 90 = right
	local sector = math.floor((ang + 22.5) / 45) % 8
	if not curSector then
		curSector, pendSector = sector, nil
		return SECTORS[curSector]
	end
	local off = (ang - curSector * 45 + 180) % 360 - 180
	if math.abs(off) <= 32.5 then
		pendSector = nil
		return SECTORS[curSector]
	end
	-- a new sector has to hold for 0.12 s: when the body swings round after a sprint the
	-- direction sweeps through the sectors in between, and those shouldn't each get a clip
	if pendSector ~= sector then pendSector, pendSince = sector, os.clock() end
	if os.clock() - pendSince >= 0.12 then curSector, pendSector = sector, nil end
	return SECTORS[curSector]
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
	local crouching = _G.IS_CROUCHING == true and rigType ~= Enum.HumanoidRigType.R15 -- (Dec 26 2026) R15: the legs are StanceClient's, above them everything goes on as if you stood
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
local strideRate    = 1
local runningNow    = false
local turnDir, turnUntil = nil, 0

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
		local id = LocalAnimations.get("Player/" .. name, rigType)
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
	if _G.STANCE == 2 then dir = "idle" end -- on the belly: no walking shoulders
	-- (Dec 23 2026) speeds build up now (MoveCore): the sprint clip waits until the body is really
	-- running, otherwise the first half second is a sprint in slow motion
	local sprinting = _G.IS_SPRINTING == true and _G.IS_AIMING ~= true
	do
		local r = character:FindFirstChild("HumanoidRootPart")
		local v = r and r.AssemblyLinearVelocity or Vector3.zero
		local spd = math.sqrt(v.X * v.X + v.Z * v.Z)
		if sprinting then
			runningNow = spd > (runningNow and 13.2 or 14.4)
		else
			runningNow = runningNow and spd > 15 and dir ~= "idle" and _G.IS_AIMING ~= true and _G.IS_CROUCHING ~= true
		end
		sprinting = runningNow
	end
	-- standing still while the body is turned (aiming round, squaring up): step round with it
	local turning = nil
	if dir == "idle" and (_G.STANCE or 0) == 0 and not humanoid.Sit and humanoid.FloorMaterial ~= Enum.Material.Air then
		local rate = _G.BODY_TURN_RATE or 0
		if math.abs(rate) > (turnDir and 0.5 or 1.3) or (turnDir and os.clock() < turnUntil) then
			if math.abs(rate) > 0.5 then
				turnDir = rate > 0 and "left" or "right"
				turnUntil = os.clock() + 0.16
			end
			turning = math.abs(rate)
			dir = turnDir
		else
			turnDir = nil
		end
	else
		turnDir = nil
	end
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
		playAnim(getTargetTrack(dir, sprinting, injured), dir ~= "idle")
	end

	if currentTrack and currentTrack.IsPlaying and dir ~= "idle" then
		local speeds = _G.MOVE_SPEEDS or {}
		local base = crouching and (rigType == Enum.HumanoidRigType.R15 and 10.1 or speeds.AnimCrouchBase or 6)
			or (sprinting and (speeds.AnimSprintBase or 19) or (speeds.AnimWalkBase or 13))
		if base > 0 then
			-- (Dec 14 2026) legs cycle at the speed the body really moves (smoothed), not the
			-- WalkSpeed it is allowed: no full-rate stepping against a wall or while slowing
			local root = character:FindFirstChild("HumanoidRootPart")
			local v = root and root.AssemblyLinearVelocity or Vector3.zero
			local want = math.clamp(Vector3.new(v.X, 0, v.Z).Magnitude / base, 0.15, 1.8)
			if turning then want = math.clamp(turning / 5, 0.45, 1.25) end
			strideRate = strideRate + (want - strideRate) * math.min((dt or 1 / 60) * 10, 1)
			currentTrack:AdjustSpeed(strideRate)
		end
	else
		strideRate = 1
	end
	-- where in the stride the legs are, for the camera's steps (RECameraController)
	_G.STRIDE_PHASE = (dir ~= "idle" and not turning) and LocoBlend.phase(currentTrack) or nil
end)

humanoid.Died:Connect(function()
	for _, t in ipairs(animator:GetPlayingAnimationTracks()) do t:Stop(0) end
end)

-- (stance 1) Dec 26 2026
