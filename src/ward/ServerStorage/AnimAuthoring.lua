-- AnimAuthoring (dev tool -- lives in ServerStorage, never runs in game)
--
-- Builds R6 KeyframeSequences from code. Each clip is a function of time that
-- returns joint rotations in plain body terms (degrees, torso space):
--     X = pitch (+ swings a limb FORWARD, - leans the torso FORWARD)
--     Y = yaw   (+ turns LEFT)
--     Z = roll  (+ raises the RIGHT limb outward / moves the LEFT limb inward)
-- plus an optional root offset in studs (+Y up, -Z forward).
-- The builder converts those into Motor6D joint space, samples the clip at a
-- fixed rate and writes linear keyframes.
--
-- To regenerate after tweaking a clip, run in the command bar:
--     require(game.ServerStorage.AnimAuthoring:Clone()).BuildAll()

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local M = {}
local rad, sin, cos, abs, max, pi = math.rad, math.sin, math.cos, math.abs, math.max, math.pi
local V = Vector3.new

-- Standard R6 Motor6D C0s (identical on the player and zombie rigs).
local C0 = {
	root = CFrame.new(0, 0, 0,   -1, 0, 0,  0, 0, 1,  0, 1, 0),
	head = CFrame.new(0, 1, 0,   -1, 0, 0,  0, 0, 1,  0, 1, 0),
	ra   = CFrame.new(1, 0.5, 0,  0, 0, 1,  0, 1, 0, -1, 0, 0),
	la   = CFrame.new(-1, 0.5, 0, 0, 0, -1, 0, 1, 0,  1, 0, 0),
	rl   = CFrame.new(1, -1, 0,   0, 0, 1,  0, 1, 0, -1, 0, 0),
	ll   = CFrame.new(-1, -1, 0,  0, 0, -1, 0, 1, 0,  1, 0, 0),
}
local POSE_NAME = { head = "Head", ra = "Right Arm", la = "Left Arm", rl = "Right Leg", ll = "Left Leg" }
local JOINTS = { "head", "ra", "la", "rl", "ll" }

-- Rotation Q (torso space, about the joint pivot) -> Motor6D.Transform
local function jointT(c0, deg, offset)
	local q = CFrame.Angles(rad(deg.X), rad(deg.Y), rad(deg.Z))
	local p = c0.Position
	return c0:Inverse() * CFrame.new(p + (offset or Vector3.zero)) * q * CFrame.new(-p) * c0
end

----------------------------------------------------------------------------
-- Pose helpers
----------------------------------------------------------------------------
-- A pose is a table: { rootR, rootP, head, ra, la, rl, ll } of Vector3s.
local FIELDS = { "rootR", "rootP", "head", "ra", "la", "rl", "ll" }

local function P(t)
	local out = {}
	for _, f in ipairs(FIELDS) do out[f] = t[f] or Vector3.zero end
	return out
end

local function mix(a, b, alpha)
	local out = {}
	for _, f in ipairs(FIELDS) do out[f] = a[f]:Lerp(b[f], alpha) end
	return out
end

local function smooth(x) x = math.clamp(x, 0, 1) return x * x * (3 - 2 * x) end

-- Interpolate a list of { time, pose } keys with smoothstep easing.
local function keyed(t, keys)
	if t <= keys[1][1] then return keys[1][2] end
	for i = 1, #keys - 1 do
		local a, b = keys[i], keys[i + 1]
		if t <= b[1] then
			return mix(a[2], b[2], smooth((t - a[1]) / (b[1] - a[1])))
		end
	end
	return keys[#keys][2]
end

----------------------------------------------------------------------------
-- Builder
----------------------------------------------------------------------------
local function newPose(name, cf, parent)
	local p = Instance.new("Pose")
	p.Name = name
	p.CFrame = cf
	p.Weight = 1
	p.EasingStyle = Enum.PoseEasingStyle.Linear
	p.EasingDirection = Enum.PoseEasingDirection.In
	p.Parent = parent
	return p
end

function M.build(def)
	local kfs = Instance.new("KeyframeSequence")
	kfs.Name = def.name
	kfs.Loop = def.loop == true
	kfs.Priority = def.priority or Enum.AnimationPriority.Action
	kfs:SetAttribute("GeneratedBy", "AnimAuthoring")

	local fps = def.fps or 20
	local n = math.max(2, math.floor(def.duration * fps + 0.5))
	for i = 0, n do
		local t = def.duration * i / n
		local pose = P(def.fn(t, def.duration))
		local kf = Instance.new("Keyframe")
		kf.Time = t
		local hrp = newPose("HumanoidRootPart", CFrame.identity, kf)
		hrp.Weight = 0
		-- Body masks: which joints this clip drives. Unkeyed joints fall
		-- through to lower-priority animations (e.g. walking legs while aiming).
		--   "upper"  : arms + head only (torso and legs left to locomotion)
		--   "noLegs" : torso + arms + head (melee swings)
		--   "lower"  : torso + legs only (jump / fall keep the weapon pose)
		local mask = def.mask
		local torso = newPose("Torso", jointT(C0.root, pose.rootR, pose.rootP), hrp)
		if mask == "upper" then torso.Weight = 0 end
		for _, j in ipairs(JOINTS) do
			local isLeg = (j == "ll" or j == "rl")
			local skip = ((mask == "upper" or mask == "noLegs") and isLeg) or (mask == "lower" and not isLeg)
			if not skip then newPose(POSE_NAME[j], jointT(C0[j], pose[j]), torso) end
		end
		kf.Parent = kfs
	end
	return kfs
end

-- Copy of a clip played backwards (e.g. a backward walk -> forward walk).
function M.timeReversed(source, newName)
	local copy = source:Clone()
	copy.Name = newName
	local len = 0
	for _, kf in ipairs(copy:GetKeyframes()) do len = max(len, kf.Time) end
	for _, kf in ipairs(copy:GetKeyframes()) do kf.Time = len - kf.Time end
	copy:SetAttribute("GeneratedBy", "AnimAuthoring (time-reversed " .. source.Name .. ")")
	return copy
end

----------------------------------------------------------------------------
-- PLAYER CLIPS
----------------------------------------------------------------------------
-- Hurt locomotion: hunched, right leg injured (short stiff stride), left arm
-- clutching the side, uneven bob that dips when weight lands on the bad leg.
local CLUTCH = V(48, -15, 38)

local function hurtWalk(t, dur)
	local ph = 2 * pi * t / dur
	local s = sin(ph)
	return {
		rootR = V(-14, 5 * s, 6 + 3 * s),
		rootP = V(0, -0.18 - 0.12 * abs(s) - 0.1 * max(0, -s), 0),
		head  = V(-8 + 3 * abs(s), -4 * s, -3 * s),
		la    = CLUTCH,
		ra    = V(6 + 14 * s, 0, 6),
		ll    = V(26 * s, 0, 0),
		rl    = V(-15 * s, 0, 3),
	}
end

local function hurtStrafe(side) -- side = 1 for left, -1 for right
	return function(t, dur)
		local ph = 2 * pi * t / dur
		local s = sin(ph)
		local lead = 16 * max(0, s)
		local follow = 10 * max(0, -s)
		local ll, rl
		if side == 1 then
			ll = V(0, 0, -lead)      -- left leg steps out to the left
			rl = V(0, 0, -follow)    -- right leg closes in behind it
		else
			rl = V(0, 0, lead)       -- right leg steps out to the right
			ll = V(0, 0, follow)     -- left leg closes in behind it
		end
		return {
			rootR = V(-13, 0, 6 + 3 * s * side),
			rootP = V(0, -0.18 - 0.1 * abs(s), 0),
			head  = V(-8, 0, -2 * s),
			la    = CLUTCH,
			ra    = V(8, 0, 10 + 4 * s),
			ll    = ll,
			rl    = rl,
		}
	end
end

-- Parry: quick forearm deflection. Strike lands ~0.16s in.
local PARRY_KEYS = {
	{ 0.00, P{ ra = V(10, 0, 0), la = V(10, 0, 0) } },
	{ 0.07, P{ rootR = V(0, 18, 0), rootP = V(0, -0.1, 0), ra = V(70, 0, 15), la = V(30, 0, -10), head = V(0, -10, 0) } },
	{ 0.16, P{ rootR = V(-8, -22, 0), rootP = V(0, -0.25, -0.2), ra = V(105, -25, -45), la = V(80, 10, 25),
	           head = V(-5, 15, 0), rl = V(-12, 0, 0), ll = V(15, 0, 0) } },
	{ 0.32, P{ rootR = V(-6, -18, 0), rootP = V(0, -0.2, -0.15), ra = V(98, -20, -40), la = V(70, 8, 20),
	           head = V(-4, 12, 0), rl = V(-10, 0, 0), ll = V(12, 0, 0) } },
	{ 0.55, P{ ra = V(10, 0, 0), la = V(10, 0, 0) } },
}

----------------------------------------------------------------------------
-- ZOMBIE CLIPS
----------------------------------------------------------------------------
-- Shared ready stance: slight hunch, arms reaching forward.
local Z0 = P{ rootR = V(-8, 0, 0), head = V(-5, 0, 0), ra = V(75, 0, -4), la = V(75, 0, 4) }

-- Attack: strike lands at 0.42s to match EnemyConfig AttackWindup.
local ATTACK_KEYS = {
	{ 0.00, Z0 },
	{ 0.30, P{ rootR = V(8, 15, 0), rootP = V(0, 0.05, 0.15), ra = V(155, 0, 20), la = V(140, 0, -15),
	           head = V(10, 10, 0), rl = V(-10, 0, 0), ll = V(12, 0, 0) } },
	{ 0.42, P{ rootR = V(-32, -12, 0), rootP = V(0, -0.25, -0.7), ra = V(55, 0, -15), la = V(70, 0, 10),
	           head = V(-18, -5, 0), ll = V(28, 0, 0), rl = V(-18, 0, 0) } },
	{ 0.60, P{ rootR = V(-28, -15, 0), rootP = V(0, -0.25, -0.6), ra = V(25, 0, -20), la = V(45, 0, 15),
	           head = V(-15, 0, 0), ll = V(25, 0, 0), rl = V(-15, 0, 0) } },
	{ 1.07, Z0 },
}

local HIT1_KEYS = { -- head snaps back
	{ 0.00, Z0 },
	{ 0.07, P{ rootR = V(20, 0, 0), rootP = V(0, 0, 0.35), head = V(30, 0, 0), ra = V(45, 0, 35), la = V(50, 0, -35),
	           ll = V(-8, 0, 0), rl = V(10, 0, 0) } },
	{ 0.22, P{ rootR = V(12, 0, 0), rootP = V(0, 0, 0.2), head = V(18, 0, 0), ra = V(55, 0, 20), la = V(55, 0, -20) } },
	{ 0.50, Z0 },
}
local HIT2_KEYS = { -- spun by a hit from the right
	{ 0.00, Z0 },
	{ 0.07, P{ rootR = V(5, 25, -14), rootP = V(0.25, 0, 0.1), head = V(5, 20, -18), ra = V(30, 0, 40), la = V(60, 0, -10),
	           ll = V(0, 0, -8), rl = V(0, 0, 4) } },
	{ 0.22, P{ rootR = V(2, 14, -8), rootP = V(0.12, 0, 0.05), head = V(0, 10, -10), ra = V(45, 0, 22), la = V(65, 0, -4) } },
	{ 0.50, Z0 },
}
local HIT3_KEYS = { -- doubled over by a gut shot
	{ 0.00, Z0 },
	{ 0.08, P{ rootR = V(-32, 0, 0), rootP = V(0, -0.35, 0.2), head = V(-20, 0, 0), ra = V(35, 0, -25), la = V(35, 0, 25),
	           ll = V(10, 0, 0), rl = V(-6, 0, 0) } },
	{ 0.25, P{ rootR = V(-24, 0, 0), rootP = V(0, -0.25, 0.1), head = V(-14, 0, 0), ra = V(45, 0, -20), la = V(45, 0, 20) } },
	{ 0.55, Z0 },
}

-- Stagger (2.0s = StaggerTime): reel back, dazed sway, recover.
local STAGGER_REEL = P{ rootR = V(22, 8, 6), rootP = V(0, 0, 0.4), head = V(28, 10, 0), ra = V(30, 0, 45), la = V(40, 0, -40),
                        rl = V(-15, 0, 0), ll = V(8, 0, 0) }
local function staggerSway(t)
	local w = 2 * pi / 1.2
	local s, s2 = sin(w * t), sin(w * t + 1)
	return P{
		rootR = V(-22, 6 * s, 10 * s),
		rootP = V(0.2 * s, -0.3, 0),
		head  = V(-30, 10 * sin(w * t + 0.5), 22 * s2),
		ra    = V(-5 + 12 * s, 0, 6),
		la    = V(-5 - 12 * s, 0, -6),
		ll    = V(10 * sin(2 * w * t), 0, 0),
		rl    = V(-10 * sin(2 * w * t), 0, 0),
	}
end
local function stagger(t)
	if t < 0.2 then return mix(Z0, STAGGER_REEL, smooth(t / 0.2)) end
	if t < 0.5 then return mix(STAGGER_REEL, staggerSway(t), smooth((t - 0.2) / 0.3)) end
	if t < 1.6 then return staggerSway(t) end
	return mix(staggerSway(t), Z0, smooth((t - 1.6) / 0.4))
end

-- Get up (starts face-down right after the kick ragdoll ends).
local GETUP_KEYS = {
	{ 0.00, P{ rootR = V(-88, 0, 0), rootP = V(0, -2.45, 0.3), ra = V(160, 0, 10), la = V(160, 0, -10), head = V(10, 0, 0) } },
	{ 0.35, P{ rootR = V(-70, 0, 0), rootP = V(0, -2.1, 0.3), ra = V(80, 0, 0), la = V(80, 0, 0), head = V(15, 0, 0) } },
	{ 0.75, P{ rootR = V(-25, 0, 0), rootP = V(0, -1.35, 0), ra = V(35, 0, -5), la = V(40, 0, 5), head = V(0, 0, 0),
	           ll = V(85, 0, 0), rl = V(-10, 0, 0) } },
	{ 1.15, P{ rootR = V(-12, 0, 0), rootP = V(0, -0.5, 0), ra = V(50, 0, -5), la = V(50, 0, 5), head = V(-5, 0, 0),
	           ll = V(30, 0, 0), rl = V(-5, 0, 0) } },
	{ 1.60, Z0 },
}

-- Grab: lunge with both arms (0.6s = GrabWindup), then a held, biting loop.
local GRABSTART_KEYS = {
	{ 0.00, Z0 },
	{ 0.35, P{ rootR = V(-24, 0, 0), rootP = V(0, -0.2, -0.9), ra = V(100, 0, -10), la = V(100, 0, 10), head = V(-5, 0, 0),
	           ll = V(25, 0, 0), rl = V(-20, 0, 0) } },
	{ 0.60, P{ rootR = V(-12, 0, 0), rootP = V(0, -0.1, -0.4), ra = V(80, 0, -30), la = V(80, 0, 30), head = V(-15, 0, 0) } },
}
local function grabLoop(t, dur)
	local ph = 2 * pi * t / dur
	local bite = max(0, sin(2 * ph))
	return {
		rootR = V(-12 - 6 * bite, 0, 4 * sin(ph)),
		rootP = V(0, -0.1, -0.4 - 0.15 * bite),
		head  = V(-15 - 14 * bite, 8 * sin(ph), 0),
		ra    = V(80, 0, -30 - 4 * sin(ph)),
		la    = V(80, 0, 30 + 4 * sin(ph)),
	}
end

----------------------------------------------------------------------------
-- WEAPON CLIPS (upper body holds the gun; legs come from shared cycles)
----------------------------------------------------------------------------
local function add(a, d)
	local out = {}
	for _, f in ipairs(FIELDS) do out[f] = a[f] + (d[f] or Vector3.zero) end
	return out
end
local function with(a, o) -- copy of pose a with some fields replaced
	local out = {}
	for _, f in ipairs(FIELDS) do out[f] = o[f] or a[f] end
	return out
end

-- Holding poses
local PISTOL_READY = P{ rootR = V(-4, 0, 0),   head = V(-6, 0, 0),    ra = V(35, 0, -10), la = V(40, 0, 22) }
local PISTOL_AIM   = P{ rootR = V(-3, 6, 0),   head = V(-3, -4, -3),  ra = V(90, -2, -12), la = V(88, -8, 26) }
local RIFLE_READY  = P{ rootR = V(-4, -10, 0), head = V(-6, 8, 0),    ra = V(40, 0, -6),  la = V(55, 0, 34) }
local RIFLE_AIM    = P{ rootR = V(-5, -14, 0), head = V(-6, 12, -8),  ra = V(80, 0, -4),  la = V(92, -5, 38) }

local function legsWalk(kind, s)
	if kind == "fwd" then
		return V(25 * s, 0, 0), V(-25 * s, 0, 0)
	elseif kind == "left" then
		return V(0, 0, -14 * max(0, s)), V(0, 0, -10 * max(0, -s))
	else -- right
		return V(0, 0, 10 * max(0, -s)), V(0, 0, 14 * max(0, s))
	end
end

local function holdIdle(hold)
	return function(t, dur)
		local b = sin(2 * pi * t / dur)
		return add(hold, { rootP = V(0, 0.03 * b, 0), ra = V(1.5 * b, 0, 0), la = V(1.5 * b, 0, 0), head = V(1 * b, 0, 0) })
	end
end

local function holdAim(hold)
	return function(t, dur)
		local ph = 2 * pi * t / dur
		local sway = V(1.2 * sin(ph), 0.8 * sin(2 * ph), 0)
		return add(hold, { ra = sway, la = sway, rootP = V(0, 0.02 * sin(ph), 0) })
	end
end

local function holdWalk(hold, kind)
	return function(t, dur)
		local s = sin(2 * pi * t / dur)
		local ll, rl = legsWalk(kind, s)
		return with(add(hold, {
			rootR = V(0, kind == "fwd" and 3 * s or 0, 0),
			rootP = V(0, -0.05 - 0.08 * abs(s), 0),
			ra = V(2 * abs(s), 0, 0), la = V(2 * abs(s), 0, 0),
		}), { ll = ll, rl = rl })
	end
end

local function backwards(fn) return function(t, d) return fn(d - t, d) end end

local function sprintWith(armsFn)
	return function(t, dur)
		local s = sin(2 * pi * t / dur)
		local ra, la, head = armsFn(s)
		return {
			rootR = V(-16, 4 * s, 0), rootP = V(0, -0.1 - 0.18 * abs(s), 0),
			head = head, ra = ra, la = la,
			ll = V(55 * s, 0, 0), rl = V(-55 * s, 0, 0),
		}
	end
end
local pistolSprintArms = function(s) return V(60 + 5 * abs(s), 0, -30), V(5 - 40 * s, 0, -4), V(-4, 0, 0) end
local rifleSprintArms  = function(s) return V(50 + 4 * abs(s), 0, -30), V(70 + 4 * abs(s), 0, 42), V(-4, 8, 0) end

local function shootKeys(aim, recoil, dur)
	return function(t) return keyed(t, { { 0, aim }, { 0.04, add(aim, recoil) }, { dur, aim } }) end
end

-- Pistol reload (2.08s = Handgun/USP reloadTime): drop mag, fetch, insert, rack slide.
local PISTOL_RELOAD_KEYS = {
	{ 0.00, PISTOL_READY },
	{ 0.25, with(PISTOL_READY, { ra = V(60, 0, -25), la = V(55, 0, 25), head = V(-15, 0, 0) }) },
	{ 0.45, with(PISTOL_READY, { ra = V(62, -15, -28), la = V(45, 0, 15), head = V(-15, 0, 0) }) },
	{ 0.75, with(PISTOL_READY, { ra = V(62, -15, -28), la = V(-10, 0, -8), head = V(-12, 0, 0) }) },
	{ 1.10, with(PISTOL_READY, { ra = V(62, -10, -26), la = V(50, 0, 30), head = V(-15, 0, 0) }) },
	{ 1.35, with(PISTOL_READY, { ra = V(60, 0, -25), la = V(62, 0, 27), head = V(-15, 0, 0) }) },
	{ 1.60, with(PISTOL_READY, { ra = V(60, 0, -25), la = V(70, -20, 15), head = V(-12, 0, 0) }) },
	{ 1.80, with(PISTOL_READY, { ra = V(62, 0, -25), la = V(55, 0, 20), head = V(-10, 0, 0) }) },
	{ 2.08, PISTOL_READY },
}

-- Revolver (Magnum): open cylinder, load one round (per round), close.
local REV_OPEN = with(PISTOL_READY, { ra = V(55, -30, -30), la = V(50, 0, 28), head = V(-15, 0, 0) })
local REVOLVER_OPEN_KEYS  = { { 0, PISTOL_READY }, { 0.25, with(REV_OPEN, { ra = V(58, 0, -28) }) }, { 0.5, REV_OPEN } }
local REVOLVER_LOAD_KEYS  = { { 0, REV_OPEN }, { 0.2, with(REV_OPEN, { la = V(-5, 0, -5) }) }, { 0.45, with(REV_OPEN, { la = V(55, 0, 30) }) }, { 0.5, REV_OPEN } }
local REVOLVER_CLOSE_KEYS = { { 0, REV_OPEN }, { 0.15, with(REV_OPEN, { ra = V(70, 10, -25) }) }, { 0.45, PISTOL_READY } }

local function equipKeys(ready, dur)
	return function(t) return keyed(t, {
		{ 0, with(ready, { ra = V(-10, 0, 5), la = V(0, 0, 0), head = V(-10, 0, 0) }) },
		{ dur * 0.45, with(ready, { ra = V(20, 0, -5), la = V(15, 0, 10) }) },
		{ dur, ready },
	}) end
end

-- Rifle mag reload (3.33s = M4 reloadTime).
local RIFLE_RELOAD_KEYS = {
	{ 0.00, RIFLE_READY },
	{ 0.35, with(RIFLE_READY, { ra = V(55, 20, -10), la = V(45, 0, 30), head = V(-14, 4, 0) }) },
	{ 0.70, with(RIFLE_READY, { ra = V(55, 20, -10), la = V(45, 0, 20), head = V(-14, 4, 0) }) },
	{ 1.30, with(RIFLE_READY, { ra = V(55, 20, -10), la = V(-10, 0, -10), head = V(-10, 4, 0) }) },
	{ 1.90, with(RIFLE_READY, { ra = V(55, 20, -10), la = V(40, 0, 25), head = V(-14, 4, 0) }) },
	{ 2.20, with(RIFLE_READY, { ra = V(57, 20, -10), la = V(48, 0, 28), head = V(-14, 4, 0) }) },
	{ 2.70, with(RIFLE_READY, { ra = V(55, 10, -8), la = V(70, 0, 45), head = V(-10, 6, 0) }) },
	{ 2.90, with(RIFLE_READY, { ra = V(55, 10, -8), la = V(60, 10, 30), head = V(-10, 6, 0) }) },
	{ 3.33, RIFLE_READY },
}
-- Shotgun: one shell per play (0.92s = reloadTime), then a separate pump.
local SHELL_KEYS = {
	{ 0.00, RIFLE_READY },
	{ 0.25, with(RIFLE_READY, { la = V(-5, 0, -15), head = V(-12, 6, 0) }) },
	{ 0.60, with(RIFLE_READY, { la = V(45, -10, 25), head = V(-14, 6, 0) }) },
	{ 0.92, RIFLE_READY },
}
local PUMP_KEYS = {
	{ 0.00, RIFLE_READY },
	{ 0.15, with(RIFLE_READY, { la = V(42, 0, 32), ra = V(43, 0, -6) }) },
	{ 0.35, with(RIFLE_READY, { la = V(56, 0, 35) }) },
	{ 0.40, RIFLE_READY },
}

local RIFLE_CROUCH = with(RIFLE_READY, { rootP = V(0, -0.9, 0), rootR = V(-14, -10, 0), ll = V(70, 0, -4), rl = V(-20, 0, 6) })
local function rifleCrouchWalk(t, dur)
	local s = sin(2 * pi * t / dur)
	return with(RIFLE_READY, {
		rootP = V(0, -0.75 - 0.05 * abs(s), 0), rootR = V(-18, -10, 0),
		ll = V(30 + 22 * s, 0, 0), rl = V(30 - 22 * s, 0, 0),
	})
end

-- Crouch locomotion with a weapon held, any direction
local PISTOL_CROUCH = with(PISTOL_READY, { rootP = V(0, -0.9, 0), rootR = V(-14, 0, 0), ll = V(70, 0, -4), rl = V(-20, 0, 6) })
local function crouchWalk(hold, kind)
	return function(t, dur)
		local s = sin(2 * pi * t / dur)
		local ll, rl
		if kind == "fwd" then
			ll, rl = V(30 + 22 * s, 0, 0), V(30 - 22 * s, 0, 0)
		elseif kind == "left" then
			ll, rl = V(35, 0, -12 * max(0, s)), V(35, 0, -8 * max(0, -s))
		else
			ll, rl = V(35, 0, 8 * max(0, -s)), V(35, 0, 12 * max(0, s))
		end
		return with(hold, { rootP = V(0, -0.75 - 0.05 * abs(s), 0), rootR = V(-18, hold.rootR.Y, 0), ll = ll, rl = rl })
	end
end

-- Hurt (limping) walk while holding a weapon
local function hurtWalkWith(hold)
	return function(t, dur)
		local b = hurtWalk(t, dur)
		b.ra = hold.ra + V(2, 0, 0)
		b.la = hold.la
		b.head = hold.head + V(-6, 0, 0)
		return b
	end
end

-- Jump / fall (legs + torso only, so the weapon pose stays on the arms)
local JUMP_KEYS = {
	{ 0.00, P{ rootR = V(-6, 0, 0), ll = V(10, 0, 0), rl = V(-6, 0, 0) } },
	{ 0.12, P{ rootR = V(-10, 0, 0), rootP = V(0, 0.15, 0), ll = V(55, 0, 0), rl = V(-20, 0, 0) } },
	{ 0.35, P{ rootR = V(-4, 0, 0), ll = V(35, 0, 0), rl = V(10, 0, 0) } },
}
local function fallLoop(t, dur)
	local s = sin(2 * pi * t / dur)
	return { rootR = V(4, 0, 2 * s), ll = V(18 + 8 * s, 0, -4), rl = V(8 - 8 * s, 0, 4) }
end

-- Melee: hits land at 0.18s (light), 0.45s (heavy), 0.20s (push) to match
-- MeleeServer's timings.
local MELEE_READY = P{ rootR = V(-6, 0, 0), ra = V(40, 0, 10), la = V(30, 0, -10), head = V(-4, 0, 0) }
local LIGHT_A = { -- forehand, right to left
	{ 0.00, MELEE_READY },
	{ 0.10, P{ rootR = V(-4, -28, 0), ra = V(95, 40, 70), la = V(40, 0, -15), head = V(0, 10, 0) } },
	{ 0.18, P{ rootR = V(-10, 22, 0), ra = V(90, -40, -30), la = V(30, 0, -20), head = V(-4, -6, 0) } },
	{ 0.30, P{ rootR = V(-10, 30, 0), ra = V(70, -60, -50), la = V(25, 0, -20), head = V(-4, -10, 0) } },
	{ 0.50, MELEE_READY },
}
local LIGHT_B = { -- backhand, left to right
	{ 0.00, MELEE_READY },
	{ 0.10, P{ rootR = V(-4, 26, 0), ra = V(85, -45, -55), la = V(35, 0, -10), head = V(0, -8, 0) } },
	{ 0.18, P{ rootR = V(-10, -24, 0), ra = V(95, 35, 60), la = V(30, 0, -15), head = V(-4, 8, 0) } },
	{ 0.30, P{ rootR = V(-10, -30, 0), ra = V(70, 50, 70), la = V(25, 0, -15), head = V(-4, 10, 0) } },
	{ 0.50, MELEE_READY },
}
local HEAVY = { -- two-handed overhead
	{ 0.00, MELEE_READY },
	{ 0.30, P{ rootR = V(10, 0, 0), rootP = V(0, 0.05, 0.15), ra = V(170, 0, -12), la = V(168, 0, 12), head = V(8, 0, 0) } },
	{ 0.45, P{ rootR = V(-30, 0, 0), rootP = V(0, -0.25, -0.5), ra = V(70, 0, -18), la = V(72, 0, 18), head = V(-16, 0, 0) } },
	{ 0.62, P{ rootR = V(-26, 0, 0), rootP = V(0, -0.25, -0.45), ra = V(45, 0, -15), la = V(48, 0, 15), head = V(-14, 0, 0) } },
	{ 0.95, MELEE_READY },
}
local PUSH = { -- two-handed shove
	{ 0.00, P{ ra = V(20, 0, 0), la = V(20, 0, 0) } },
	{ 0.10, P{ rootR = V(4, 0, 0), rootP = V(0, 0, 0.15), ra = V(70, 0, -10), la = V(70, 0, 10) } },
	{ 0.20, P{ rootR = V(-16, 0, 0), rootP = V(0, -0.1, -0.5), ra = V(95, 0, -22), la = V(95, 0, 22), head = V(-6, 0, 0) } },
	{ 0.34, P{ rootR = V(-12, 0, 0), rootP = V(0, -0.05, -0.4), ra = V(92, 0, -20), la = V(92, 0, 20), head = V(-4, 0, 0) } },
	{ 0.60, P{ ra = V(20, 0, 0), la = V(20, 0, 0) } },
}

-- Fists (Yakuza-style brawling). Boxer's guard: torso bladed a little to the
-- right so the left shoulder leads, fists up in front of the face. Hits land
-- at 0.12s (jab) and 0.15s (cross) to match MeleeServer.
local GUARD = P{ rootR = V(-6, -10, 0), head = V(-4, 8, 0), ra = V(65, 0, -22), la = V(75, 0, 18) }
local JAB = { -- quick lead-hand (left) straight; the body drives in behind it
	{ 0.00, GUARD },
	{ 0.04, P{ rootR = V(-6, -4, 0), head = V(-4, 4, 0), ra = V(65, 0, -22), la = V(70, 0, 22) } },
	{ 0.10, P{ rootR = V(-12, -34, 0), rootP = V(0, -0.05, -0.65), head = V(-6, 26, 0), ra = V(60, 0, -26), la = V(100, 0, 2) } },
	{ 0.18, P{ rootR = V(-12, -32, 0), rootP = V(0, -0.05, -0.6), head = V(-6, 24, 0), ra = V(60, 0, -26), la = V(98, 0, 4) } },
	{ 0.36, GUARD },
}
local CROSS = { -- rear-hand (right) power straight: hips and shoulders turn through, weight forward
	{ 0.00, GUARD },
	{ 0.06, P{ rootR = V(-4, -20, 0), head = V(-4, 16, 0), ra = V(55, 0, -16), la = V(72, 0, 20) } },
	{ 0.13, P{ rootR = V(-16, 42, 0), rootP = V(0, -0.12, -0.75), head = V(-8, -36, 0), ra = V(100, 0, 0), la = V(58, 0, 28) } },
	{ 0.22, P{ rootR = V(-16, 40, 0), rootP = V(0, -0.12, -0.7), head = V(-8, -34, 0), ra = V(97, 0, -2), la = V(58, 0, 28) } },
	{ 0.42, GUARD },
}
local HOOK = { -- lead (left) hook: load to the right, then the hips turn through and the arm sweeps level across
	{ 0.00, GUARD },
	{ 0.08, P{ rootR = V(-8, -28, 0), rootP = V(0, -0.1, -0.2), head = V(-4, 20, 0), ra = V(68, 0, -24), la = V(86, 0, -45) } },
	{ 0.16, P{ rootR = V(-14, 30, 0), rootP = V(0, -0.12, -0.55), head = V(-6, -24, 0), ra = V(66, 0, -26), la = V(92, 0, 32) } },
	{ 0.24, P{ rootR = V(-14, 34, 0), rootP = V(0, -0.12, -0.5), head = V(-6, -26, 0), ra = V(66, 0, -26), la = V(88, 0, 40) } },
	{ 0.44, GUARD },
}
-- Shoulder charge: crouched and coiled with the right shoulder leading (loops
-- while [Z] is held), then a driving run through the target.
local function chargeWindup(t, dur)
	local b = sin(2 * pi * t / dur)
	return {
		rootR = V(-22 + 2 * b, 32, 0), rootP = V(0, -0.35 - 0.03 * b, 0),
		head = V(10, -28, 0), ra = V(35, 0, -28), la = V(-15, 0, -12),
	}
end
local DASH_TOP = { rootR = V(-28, 36, 0), rootP = V(0, -0.3, -0.3), head = V(12, -30, 0), ra = V(30, 0, -30), la = V(-30, 0, -14) }
local CHARGE_DASH = {
	{ 0.00, P(with(DASH_TOP, { rootR = V(-22, 32, 0), rootP = V(0, -0.35, 0) })) },
	{ 0.08, P(with(DASH_TOP, { rl = V(40, 0, 0), ll = V(-35, 0, 0) })) },
	{ 0.20, P(with(DASH_TOP, { rl = V(-35, 0, 0), ll = V(42, 0, 0) })) },
	{ 0.32, P(with(DASH_TOP, { rootR = V(-30, 38, 0), rl = V(38, 0, 0), ll = V(-30, 0, 0) })) },
	{ 0.40, P(with(DASH_TOP, { rootR = V(-18, 26, 0), rootP = V(0, -0.2, -0.1), rl = V(12, 0, 0), ll = V(-8, 0, 0) })) },
	{ 0.55, P{ rootR = V(-6, 0, 0), ra = V(20, 0, 0), la = V(20, 0, 0) } },
}

-- Brawler extras (Yakuza-style). Hits land at: stomp 0.30, heat stomp 0.55,
-- throw release 0.32, uppercut 0.22 (MeleeServer / MeleeController timings).
local STOMP = { -- right foot driven down onto something on the ground
	{ 0.00, GUARD },
	{ 0.14, P{ rootR = V(8, -6, 0), rootP = V(0, 0.15, 0.1), head = V(-14, 4, 0), ra = V(40, 0, 30), la = V(50, 0, -25), rl = V(78, 0, 4), ll = V(-6, 0, 0) } },
	{ 0.30, P{ rootR = V(-16, -4, 0), rootP = V(0, -0.45, -0.45), head = V(-24, 2, 0), ra = V(20, 0, 40), la = V(30, 0, -35), rl = V(32, 0, 0), ll = V(-16, 0, 0) } },
	{ 0.42, P{ rootR = V(-14, -4, 0), rootP = V(0, -0.4, -0.4), head = V(-22, 2, 0), ra = V(22, 0, 38), la = V(32, 0, -32), rl = V(30, 0, 0), ll = V(-14, 0, 0) } },
	{ 0.65, GUARD },
}
local HEAT_STOMP = { -- crouch, jump, land with both feet
	{ 0.00, GUARD },
	{ 0.18, P{ rootR = V(4, 0, 0), rootP = V(0, -0.55, 0), head = V(-10, 0, 0), ra = V(-20, 0, 20), la = V(-20, 0, -20), rl = V(22, 0, 0), ll = V(22, 0, 0) } },
	{ 0.38, P{ rootR = V(10, 0, 0), rootP = V(0, 1.6, -0.6), head = V(-20, 0, 0), ra = V(150, 0, 25), la = V(150, 0, -25), rl = V(55, 0, 0), ll = V(48, 0, 0) } },
	{ 0.55, P{ rootR = V(-18, 0, 0), rootP = V(0, -0.6, -1.0), head = V(-30, 0, 0), ra = V(10, 0, 50), la = V(10, 0, -50), rl = V(14, 0, 4), ll = V(10, 0, -4) } },
	{ 0.75, P{ rootR = V(-16, 0, 0), rootP = V(0, -0.55, -0.9), head = V(-26, 0, 0), ra = V(14, 0, 46), la = V(14, 0, -46), rl = V(12, 0, 4), ll = V(8, 0, -4) } },
	{ 1.15, GUARD },
}
local function grabHold(t, dur) -- carrying an anomaly in front at chest height
	local b = sin(2 * pi * t / dur)
	return { rootR = V(6 + b, 0, 0), rootP = V(0, -0.1, 0), head = V(-6, 0, 0), ra = V(88 + 2 * b, 0, -14), la = V(88 + 2 * b, 0, 14) }
end
local THROW = { -- wind back to the right, heave forward
	{ 0.00, P{ rootR = V(6, 0, 0), ra = V(88, 0, -14), la = V(88, 0, 14), head = V(-6, 0, 0) } },
	{ 0.18, P{ rootR = V(12, -38, 0), rootP = V(0, -0.15, 0.25), head = V(-4, 20, 0), ra = V(70, 0, 30), la = V(95, 0, -5) } },
	{ 0.32, P{ rootR = V(-20, 34, 0), rootP = V(0, -0.2, -0.55), head = V(-12, -20, 0), ra = V(120, 0, -20), la = V(110, 0, 20) } },
	{ 0.46, P{ rootR = V(-18, 30, 0), rootP = V(0, -0.2, -0.5), head = V(-10, -18, 0), ra = V(95, 0, -10), la = V(90, 0, 15) } },
	{ 0.75, P{ rootR = V(-4, 0, 0), ra = V(20, 0, 0), la = V(20, 0, 0) } },
}
local UPPERCUT = { -- dip, then the rear hand rises through the chin
	{ 0.00, GUARD },
	{ 0.10, P{ rootR = V(-14, -16, 0), rootP = V(0, -0.45, 0), head = V(-8, 12, 0), ra = V(20, 0, -10), la = V(72, 0, 20) } },
	{ 0.22, P{ rootR = V(10, 26, 0), rootP = V(0, 0.25, -0.35), head = V(10, -20, 0), ra = V(165, 0, -8), la = V(60, 0, 24) } },
	{ 0.32, P{ rootR = V(10, 24, 0), rootP = V(0, 0.2, -0.3), head = V(8, -18, 0), ra = V(160, 0, -10), la = V(60, 0, 24) } },
	{ 0.55, GUARD },
}

----------------------------------------------------------------------------
-- Clip list
----------------------------------------------------------------------------
local A = Enum.AnimationPriority

-- Hurt forward/left/right walks already exist as hand-made CurveAnimations
-- ("Walk Forward Hurt", "Walk Left Hurt", "Walk Right Hurt"), so only the
-- missing backward one is generated. hurtStrafe is kept for future use.
-- Downed (co-op): slumped on the ground, propped on the left arm, right arm
-- clutching the side, slow laboured breathing.
local function downed(t, dur)
	local b = sin(2 * pi * t / dur)
	return {
		rootR = V(14 + 2 * b, 6, -8),
		rootP = V(0, -2.1, 0.2),
		head  = V(-18 + 3 * b, 12, 6),
		la    = V(-38, 0, -24),
		ra    = V(38 + 2 * b, 0, -36),
		ll    = V(84, 0, -8),
		rl    = V(72, 0, 12),
	}
end

M.PlayerClips = {
	{ name = "Jump",          duration = 0.35, fps = 30, priority = A.Action, mask = "lower", fn = function(t) return keyed(t, JUMP_KEYS) end },
	{ name = "Fall",          duration = 0.8, loop = true, priority = A.Action, mask = "lower", fn = fallLoop },
	{ name = "Melee Light A", duration = 0.5, fps = 30, priority = A.Action4, mask = "noLegs", fn = function(t) return keyed(t, LIGHT_A) end },
	{ name = "Melee Light B", duration = 0.5, fps = 30, priority = A.Action4, mask = "noLegs", fn = function(t) return keyed(t, LIGHT_B) end },
	{ name = "Melee Heavy",   duration = 0.95, fps = 30, priority = A.Action4, mask = "noLegs", fn = function(t) return keyed(t, HEAVY) end },
	{ name = "Push",          duration = 0.6, fps = 30, priority = A.Action4, mask = "noLegs", fn = function(t) return keyed(t, PUSH) end },
	{ name = "Punch Jab",     duration = 0.36, fps = 30, priority = A.Action4, mask = "noLegs", fn = function(t) return keyed(t, JAB) end },
	{ name = "Punch Cross",   duration = 0.42, fps = 30, priority = A.Action4, mask = "noLegs", fn = function(t) return keyed(t, CROSS) end },
	{ name = "Punch Hook",    duration = 0.44, fps = 30, priority = A.Action4, mask = "noLegs", fn = function(t) return keyed(t, HOOK) end },
	{ name = "Charge Windup", duration = 0.6, loop = true, fps = 30, priority = A.Action4, mask = "noLegs", fn = chargeWindup },
	{ name = "Charge Dash",   duration = 0.55, fps = 30, priority = A.Action4, fn = function(t) return keyed(t, CHARGE_DASH) end },
	{ name = "Stomp",         duration = 0.65, fps = 30, priority = A.Action4, fn = function(t) return keyed(t, STOMP) end },
	{ name = "Heat Stomp",    duration = 1.15, fps = 30, priority = A.Action4, fn = function(t) return keyed(t, HEAT_STOMP) end },
	{ name = "Grab Hold",     duration = 1.0, loop = true, fps = 30, priority = A.Action3, mask = "noLegs", fn = grabHold },
	{ name = "Throw",         duration = 0.75, fps = 30, priority = A.Action4, mask = "noLegs", fn = function(t) return keyed(t, THROW) end },
	{ name = "Uppercut",      duration = 0.55, fps = 30, priority = A.Action4, mask = "noLegs", fn = function(t) return keyed(t, UPPERCUT) end },
	{ name = "Downed",            duration = 1.8, loop = true, priority = A.Action4, fn = downed },
	{ name = "Walk Hurt Back",    duration = 1.1, loop = true, priority = A.Movement,
	  fn = function(t, d) return hurtWalk(d - t, d) end },
	{ name = "Parry",             duration = 0.55, loop = false, priority = A.Action4, fps = 30,
	  fn = function(t) return keyed(t, PARRY_KEYS) end },
}

M.ZombieClips = {
	{ name = "Zombie Attack",     duration = 1.07, fps = 30, fn = function(t) return keyed(t, ATTACK_KEYS) end },
	{ name = "Zombie Hit 1",      duration = 0.50, fps = 30, fn = function(t) return keyed(t, HIT1_KEYS) end },
	{ name = "Zombie Hit 2",      duration = 0.50, fps = 30, fn = function(t) return keyed(t, HIT2_KEYS) end },
	{ name = "Zombie Hit 3",      duration = 0.55, fps = 30, fn = function(t) return keyed(t, HIT3_KEYS) end },
	{ name = "Zombie Stagger",    duration = 2.00, fn = stagger },
	{ name = "Zombie Get Up",     duration = 1.60, fn = function(t) return keyed(t, GETUP_KEYS) end },
	{ name = "Zombie Grab Start", duration = 0.60, fps = 30, fn = function(t) return keyed(t, GRABSTART_KEYS) end },
	{ name = "Zombie Grab Loop",  duration = 1.20, loop = true, fn = grabLoop },
}

local AA = Enum.AnimationPriority
M.WeaponClips = {
	-- Pistol family (Handgun, USP, Magnum)
	{ name = "Pistol Idle",         duration = 2.0,  loop = true, priority = AA.Movement, fn = holdIdle(PISTOL_READY) },
	{ mask = "upper", name = "Pistol Aim",          duration = 2.0,  loop = true, priority = AA.Action,   fn = holdAim(PISTOL_AIM) },
	{ mask = "upper", name = "Pistol Shoot",        duration = 0.20, fps = 40, priority = AA.Action2, fn = shootKeys(PISTOL_AIM, P{ ra = V(14, 0, 0), la = V(12, 0, 0), head = V(3, 0, 0), rootR = V(2, 0, 0) }, 0.20) },
	{ mask = "upper", name = "Pistol Reload",       duration = 2.08, fps = 30, priority = AA.Action2, fn = function(t) return keyed(t, PISTOL_RELOAD_KEYS) end },
	{ mask = "upper", name = "Pistol Equip",        duration = 0.45, fps = 30, priority = AA.Action3, fn = equipKeys(PISTOL_READY, 0.45) },
	{ name = "Pistol Sprint",       duration = 0.67, loop = true, priority = AA.Movement, fn = sprintWith(pistolSprintArms) },
	{ name = "Pistol Walk Forward", duration = 0.8,  loop = true, priority = AA.Movement, fn = holdWalk(PISTOL_READY, "fwd") },
	{ name = "Pistol Walk Back",    duration = 0.8,  loop = true, priority = AA.Movement, fn = backwards(holdWalk(PISTOL_READY, "fwd")) },
	{ name = "Pistol Walk Left",    duration = 0.8,  loop = true, priority = AA.Movement, fn = holdWalk(PISTOL_READY, "left") },
	{ name = "Pistol Walk Right",   duration = 0.8,  loop = true, priority = AA.Movement, fn = holdWalk(PISTOL_READY, "right") },
	{ mask = "upper", name = "Revolver Open",       duration = 0.5,  fps = 30, priority = AA.Action2, fn = function(t) return keyed(t, REVOLVER_OPEN_KEYS) end },
	{ mask = "upper", name = "Revolver Load",       duration = 0.5,  fps = 30, priority = AA.Action2, fn = function(t) return keyed(t, REVOLVER_LOAD_KEYS) end },
	{ mask = "upper", name = "Revolver Close",      duration = 0.45, fps = 30, priority = AA.Action2, fn = function(t) return keyed(t, REVOLVER_CLOSE_KEYS) end },
	-- Long-gun family (Shotgun, M4)
	{ name = "Rifle Idle",          duration = 2.0,  loop = true, priority = AA.Movement, fn = holdIdle(RIFLE_READY) },
	{ mask = "upper", name = "Rifle Aim",           duration = 2.0,  loop = true, priority = AA.Action,   fn = holdAim(RIFLE_AIM) },
	{ mask = "upper", name = "Rifle Shoot",         duration = 0.18, fps = 40, priority = AA.Action2, fn = shootKeys(RIFLE_AIM, P{ ra = V(7, 0, 0), la = V(6, 0, 0), rootR = V(3, 0, 0), rootP = V(0, 0, 0.12) }, 0.18) },
	{ mask = "upper", name = "Rifle Reload",        duration = 3.33, fps = 30, priority = AA.Action2, fn = function(t) return keyed(t, RIFLE_RELOAD_KEYS) end },
	{ mask = "upper", name = "Shotgun Load Shell",  duration = 0.92, fps = 30, priority = AA.Action2, fn = function(t) return keyed(t, SHELL_KEYS) end },
	{ mask = "upper", name = "Shotgun Pump",        duration = 0.40, fps = 30, priority = AA.Action2, fn = function(t) return keyed(t, PUMP_KEYS) end },
	{ mask = "upper", name = "Rifle Equip",         duration = 0.5,  fps = 30, priority = AA.Action3, fn = equipKeys(RIFLE_READY, 0.5) },
	{ name = "Rifle Sprint",        duration = 0.67, loop = true, priority = AA.Movement, fn = sprintWith(rifleSprintArms) },
	{ name = "Rifle Walk Forward",  duration = 0.8,  loop = true, priority = AA.Movement, fn = holdWalk(RIFLE_READY, "fwd") },
	{ name = "Rifle Walk Back",     duration = 0.8,  loop = true, priority = AA.Movement, fn = backwards(holdWalk(RIFLE_READY, "fwd")) },
	{ name = "Rifle Walk Left",     duration = 0.8,  loop = true, priority = AA.Movement, fn = holdWalk(RIFLE_READY, "left") },
	{ name = "Rifle Walk Right",    duration = 0.8,  loop = true, priority = AA.Movement, fn = holdWalk(RIFLE_READY, "right") },
	{ name = "Rifle Crouch Idle",   duration = 2.0,  loop = true, priority = AA.Movement, fn = holdIdle(RIFLE_CROUCH) },
	{ name = "Rifle Crouch Walk",   duration = 1.0,  loop = true, priority = AA.Movement, fn = rifleCrouchWalk },
	{ name = "Rifle Crouch Walk Back",  duration = 1.0, loop = true, priority = AA.Movement, fn = backwards(rifleCrouchWalk) },
	{ name = "Rifle Crouch Walk Left",  duration = 1.0, loop = true, priority = AA.Movement, fn = crouchWalk(RIFLE_READY, "left") },
	{ name = "Rifle Crouch Walk Right", duration = 1.0, loop = true, priority = AA.Movement, fn = crouchWalk(RIFLE_READY, "right") },
	{ name = "Pistol Crouch Idle",       duration = 2.0, loop = true, priority = AA.Movement, fn = holdIdle(PISTOL_CROUCH) },
	{ name = "Pistol Crouch Walk",       duration = 1.0, loop = true, priority = AA.Movement, fn = crouchWalk(PISTOL_READY, "fwd") },
	{ name = "Pistol Crouch Walk Back",  duration = 1.0, loop = true, priority = AA.Movement, fn = backwards(crouchWalk(PISTOL_READY, "fwd")) },
	{ name = "Pistol Crouch Walk Left",  duration = 1.0, loop = true, priority = AA.Movement, fn = crouchWalk(PISTOL_READY, "left") },
	{ name = "Pistol Crouch Walk Right", duration = 1.0, loop = true, priority = AA.Movement, fn = crouchWalk(PISTOL_READY, "right") },
	{ name = "Pistol Walk Hurt", duration = 1.1, loop = true, priority = AA.Movement, fn = hurtWalkWith(PISTOL_READY) },
	{ name = "Rifle Walk Hurt",  duration = 1.1, loop = true, priority = AA.Movement, fn = hurtWalkWith(RIFLE_READY) },
}

----------------------------------------------------------------------------
-- VEHICLE SEATS (HMV): driver, passengers, hatch gunner
----------------------------------------------------------------------------
-- The seat weld holds an R6 torso 0.5 studs above the cushion, so legs swung
-- forward rest on it. Legs angle 20 degrees down so the feet clear the dash.
-- Driver: the steering wheel's ten-to-two points are ~1.5 studs ahead of and
-- 0.45 below the shoulders, so the arms reach almost straight out and in.
-- "Drive Steer L/R" are upper-body layers blended over "Drive" by the steering
-- input (StarterCharacterScripts.AnimationController).
local SEAT_LL, SEAT_RL = V(70, 0, -5), V(70, 0, 5)
local WHEEL_RA, WHEEL_LA = V(74, 0, -30), V(74, 0, 30)
local SEAT_DROP = V(0, -0.12, 0) -- keeps hats under the cab roof

local function driveBase(t, dur)
	local b = sin(2 * pi * t / dur)
	local b2 = sin(4 * pi * t / dur)
	return {
		rootR = V(2 + 0.6 * b, 0, 0),
		rootP = SEAT_DROP,
		head  = V(-3 + 1.2 * b2, 6 * sin(2 * pi * t / dur + 1.3), 0),
		ra    = WHEEL_RA + V(1.2 * b, 0, 0),
		la    = WHEEL_LA + V(1.2 * b, 0, 0),
		ll    = SEAT_LL,
		rl    = SEAT_RL + V(2 * b2, 0, 0),   -- right foot working the pedals
	}
end
local function steer(side) -- 1 = turning left (wheel anticlockwise), -1 = right
	return function()
		local hi, lo = V(92, 0, -38), V(58, 0, 22) -- right hand over the top, left hand down
		local ra, la = hi, V(lo.X, 0, lo.Z)
		if side < 0 then ra, la = V(58, 0, -22), V(92, 0, 38) end
		return {
			rootR = V(2, 7 * side, 3 * side),
			rootP = SEAT_DROP,
			head  = V(-2, 16 * side, 0),
			ra    = ra,
			la    = la,
		}
	end
end
local function ride(t, dur) -- passenger: hands on the knees, looking about
	local b = sin(2 * pi * t / dur)
	return {
		rootR = V(4 + 0.8 * b, 0, 0),
		rootP = SEAT_DROP,
		head  = V(-4 + 2 * sin(4 * pi * t / dur), 22 * sin(2 * pi * t / dur + 0.7), 0),
		ra    = V(38 + 1.5 * b, 0, -20),
		la    = V(38 + 1.5 * b, 0, 20),
		ll    = SEAT_LL,
		rl    = SEAT_RL,
	}
end
local function rideLegs(t, dur) -- passenger holding a gun: the weapon clip drives the arms
	local b = sin(2 * pi * t / dur)
	return { rootR = V(2 + 0.5 * b, 0, 0), rootP = SEAT_DROP, ll = SEAT_LL, rl = SEAT_RL }
end
local function gunner(t, dur) -- standing up through the roof hatch, forearms on the ring, scanning
	local s = sin(2 * pi * t / dur)
	return {
		rootR = V(-3, 10 * s, 0),
		head  = V(-2, 22 * s, 0),
		ra    = V(52, 0, 26),
		la    = V(52, 0, -26),
		ll    = V(0, 0, -3),
		rl    = V(0, 0, 3),
	}
end
for _, def in ipairs({
	{ name = "Drive",         duration = 4.0, loop = true, fps = 15, priority = Enum.AnimationPriority.Action,  fn = driveBase },
	{ name = "Drive Steer L", duration = 1.0, loop = true, fps = 2,  priority = Enum.AnimationPriority.Action2, mask = "noLegs", fn = steer(1) },
	{ name = "Drive Steer R", duration = 1.0, loop = true, fps = 2,  priority = Enum.AnimationPriority.Action2, mask = "noLegs", fn = steer(-1) },
	{ name = "Ride",          duration = 6.0, loop = true, fps = 10, priority = Enum.AnimationPriority.Action,  fn = ride },
	{ name = "Ride Armed",    duration = 4.0, loop = true, fps = 6,  priority = Enum.AnimationPriority.Action,  mask = "lower", fn = rideLegs },
	{ name = "Gunner",        duration = 7.0, loop = true, fps = 10, priority = Enum.AnimationPriority.Action,  fn = gunner },
}) do
	table.insert(M.PlayerClips, def)
end

----------------------------------------------------------------------------
-- KEGARE HARVEST: kneel over a body, left palm held flat over it, the right
-- hand draws the ichor up in slow pulls (HarvestClient plays it while [E] is
-- held; HarvestService draws the black stream into the right hand).
----------------------------------------------------------------------------
local function harvestLoop(t, dur)
	local ph = (t / dur) % 1
	-- pull: a slow rise for 70% of the cycle, then the hand dips back down
	local pull = ph < 0.7 and smooth(ph / 0.7) or (1 - smooth((ph - 0.7) / 0.3))
	local b = sin(2 * pi * t / dur)
	return {
		rootR = V(-26 - 3 * pull, 4, 2),
		rootP = V(0, -1.0, 0.15),
		head  = V(-22 + 10 * pull, 4 * b, 0),
		la    = V(28 + 2 * b, 0, 14),          -- palm over the body
		ra    = V(18 + 62 * pull, 0, -12 - 16 * pull), -- drawing up toward the chest
		ll    = V(62, 0, -6),                  -- forward knee
		rl    = V(-58, 0, 6),                  -- kneeling leg, shin along the ground
	}
end
table.insert(M.PlayerClips, { name = "Harvest", duration = 1.5, loop = true, fps = 20, priority = Enum.AnimationPriority.Action4, fn = harvestLoop })

----------------------------------------------------------------------------
-- ALLY GESTURES (AllySocial): a salute and an explaining gesture, upper body
-- only so the legs keep whatever they were doing.
----------------------------------------------------------------------------
local SALUTE = {
	{ 0.00, P{ head = V(0, 0, 0), ra = V(0, 0, 0) } },
	{ 0.22, P{ rootR = V(2, 0, 0), head = V(4, 0, 0), ra = V(150, 0, -55) } },
	{ 0.30, P{ rootR = V(2, 0, 0), head = V(4, 0, 0), ra = V(158, 0, -62) } },
	{ 0.95, P{ rootR = V(2, 0, 0), head = V(4, 0, 0), ra = V(156, 0, -60) } },
	{ 1.25, P{ head = V(0, 0, 0), ra = V(0, 0, 0) } },
}
local function talkGesture(t, dur)
	local s = sin(2 * pi * t / dur)
	local c = sin(4 * pi * t / dur + 0.8)
	return {
		rootR = V(1 + s, 3 * c, 0),
		head  = V(-2 + 3 * c, 8 * s, 4 * c),
		ra    = V(30 + 22 * max(0, s), 0, -18 - 10 * c),
		la    = V(18 + 18 * max(0, -s), 0, 14 + 8 * c),
	}
end
for _, def in ipairs({
	{ name = "Salute",       duration = 1.25, fps = 30, priority = Enum.AnimationPriority.Action4, mask = "noLegs", fn = function(t) return keyed(t, SALUTE) end },
	{ name = "Talk Gesture", duration = 2.4, loop = true, fps = 20, priority = Enum.AnimationPriority.Action2, mask = "upper", fn = talkGesture },
}) do
	table.insert(M.PlayerClips, def)
end

local function writeInto(folder, kfs)
	local old = folder:FindFirstChild(kfs.Name)
	if old then old:Destroy() end
	kfs.Parent = folder
end

-- Rebuild only the named player clips (leaves every other clip, and so its
-- published hash, untouched):  AA.BuildPlayer({ "Punch Jab", "Punch Cross" })
function M.BuildPlayer(names)
	local want, built = {}, {}
	for _, n in ipairs(names) do want[n] = true end
	local playerFolder = ReplicatedStorage:FindFirstChild("PlayerAnimSaves")
	for _, def in ipairs(M.PlayerClips) do
		if want[def.name] then writeInto(playerFolder, M.build(def)); table.insert(built, def.name) end
	end
	return built
end

function M.BuildAll()
	local playerFolder = ReplicatedStorage:FindFirstChild("PlayerAnimSaves")
	local zombieFolder = ReplicatedStorage.ZombieWaveSystemV1:FindFirstChild("AnimSaves")
	local built = {}
	for _, def in ipairs(M.PlayerClips) do
		writeInto(playerFolder, M.build(def)); table.insert(built, def.name)
	end
	for _, def in ipairs(M.ZombieClips) do
		writeInto(zombieFolder, M.build(def)); table.insert(built, def.name)
	end
	local weaponFolder = ReplicatedStorage:FindFirstChild("WeaponAnimSaves")
	if not weaponFolder then
		weaponFolder = Instance.new("Folder")
		weaponFolder.Name = "WeaponAnimSaves"
		weaponFolder.Parent = ReplicatedStorage
	end
	for _, def in ipairs(M.WeaponClips) do
		writeInto(weaponFolder, M.build(def)); table.insert(built, def.name)
	end
	local back = playerFolder:FindFirstChild("Walk Back")
	if back then
		writeInto(playerFolder, M.timeReversed(back, "Walk Forward")); table.insert(built, "Walk Forward")
	end
	return built
end

return M
