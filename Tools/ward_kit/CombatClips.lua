-- CombatClips (dev tool, ServerStorage - never runs in game)
--
-- The rest of the shared move set from the KaryonLabs RE-framework reference,
-- for players AND allies (AllyService loads the same "Player/..." clips):
--   hand to hand   Fight Stance, Kick Roundhouse, Parry Counter
--   melee weapons  Melee 2H Light A / B (Fire Axe, Crowbar: both hands on the
--                  haft), Knife Heavy (one-handed lunge stab), Melee 1H Ready,
--                  Melee 2H Ready (weapon held between swings)
--   being grabbed  Grabbed Start, Grabbed Struggle, Grab Escape
--   reactions      Hit Flinch (torso + head only, so a held gun keeps its pose)
--   movement       Land, Walk Forward Left / Right, Walk Back Left / Right
-- Same body terms as AnimAuthoring: degrees in torso space, X + swings a limb
-- forward and - leans the torso forward, Y + turns left, Z + raises the right
-- limb outward / moves the left limb inward; rootP in studs, +Y up, -Z forward.
-- Contact times match MeleeServer: 2H light 0.18, knife heavy 0.45,
-- roundhouse 0.30, counter 0.20.
--   require(game.ServerStorage.CombatClips:Clone()).BuildAll()

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AA = require(game:GetService("ServerStorage"):WaitForChild("AnimAuthoring"):Clone())

local V = Vector3.new
local sin, abs, max, pi = math.sin, math.abs, math.max, math.pi
local FIELDS = { "rootR", "rootP", "head", "ra", "la", "rl", "ll" }

local function P(t)
	local out = {}
	for _, f in ipairs(FIELDS) do out[f] = t[f] or Vector3.zero end
	return out
end
local function mix(a, b, k)
	local out = {}
	for _, f in ipairs(FIELDS) do out[f] = a[f]:Lerp(b[f], k) end
	return out
end
local function with(a, o)
	local out = {}
	for _, f in ipairs(FIELDS) do out[f] = o[f] or a[f] end
	return out
end
local function smooth(x) x = math.clamp(x, 0, 1) return x * x * (3 - 2 * x) end
local function keyed(t, keys)
	if t <= keys[1][1] then return keys[1][2] end
	for i = 1, #keys - 1 do
		local a, b = keys[i], keys[i + 1]
		if t <= b[1] then return mix(a[2], b[2], smooth((t - a[1]) / (b[1] - a[1]))) end
	end
	return keys[#keys][2]
end
local function backwards(fn) return function(t, d) return fn(d - t, d) end end

local M = {}

----------------------------------------------------------------------------
-- Shared poses
----------------------------------------------------------------------------
local REST = P{ ra = V(3, 0, 4), la = V(3, 0, -4), rl = V(0, 0, 3), ll = V(0, 0, -3), head = V(-2, 0, 0), rootR = V(-2, 0, 0) }
-- boxer's guard (same as AnimAuthoring GUARD), plus a fighting stance for the legs
local GUARD = P{ rootR = V(-6, -10, 0), head = V(-4, 8, 0), ra = V(65, 0, -22), la = V(75, 0, 18) }
local STANCE = with(GUARD, { rootP = V(0, -0.1, 0), ll = V(14, 0, -6), rl = V(-10, 0, 6) })
-- weapon ready poses (between swings)
local READY_2H = P{ rootR = V(-6, -12, 0), head = V(-4, 10, 0), ra = V(55, 0, -28), la = V(62, 0, 30) }
local READY_1H = P{ rootR = V(-6, -8, 0), head = V(-4, 6, 0), ra = V(42, 0, 8), la = V(55, 0, 22) }

----------------------------------------------------------------------------
-- Hand to hand
----------------------------------------------------------------------------
-- Fight Stance (loop, torso + arms): fists up between punches; the legs keep
-- walking underneath.
local function fightStance(t, d)
	local b = sin(2 * pi * t / d)
	local b2 = sin(2 * pi * t / d + 0.9)
	return with(GUARD, {
		rootR = V(-6 + b, -10, 0), rootP = V(0, 0.02 * b, 0), head = V(-4 + b, 8, 0),
		ra = V(65 + 3 * b, 0, -22), la = V(75 + 3 * b2, 0, 18),
	})
end

-- Roundhouse (0.75s, contact 0.30): chamber the right knee, pivot on the left
-- foot, whip the shin across at waist height, recoil back to the guard.
local ROUNDHOUSE = {
	{ 0.00, STANCE },
	{ 0.12, P{ rootR = V(8, -22, 10), rootP = V(0, 0.05, 0.05), head = V(-4, 24, 0), ra = V(70, 0, -30), la = V(40, 0, -35),
	           ll = V(-4, 0, -8), rl = V(70, 0, 40) } },
	{ 0.30, P{ rootR = V(16, 55, 24), rootP = V(0, 0.12, 0), head = V(-8, -40, -10), ra = V(60, 0, -35), la = V(25, 0, -55),
	           ll = V(-6, 0, -10), rl = V(45, 0, 88) } },
	{ 0.42, P{ rootR = V(12, 75, 18), rootP = V(0, 0.08, 0), head = V(-6, -55, -8), ra = V(55, 0, -30), la = V(20, 0, -45),
	           ll = V(-4, 0, -8), rl = V(25, 0, 60) } },
	{ 0.58, P{ rootR = V(4, 30, 6), head = V(-4, -10, 0), ra = V(65, 0, -25), la = V(60, 0, 0), ll = V(4, 0, -6), rl = V(40, 0, 20) } },
	{ 0.75, STANCE },
}

-- Parry Counter (0.6s, contact 0.20): straight out of the parry, the left hand
-- pins, the hips turn through and the right palm drives into the face.
local COUNTER = {
	{ 0.00, P{ rootR = V(-6, -18, 0), rootP = V(0, -0.2, -0.15), head = V(-4, 12, 0), ra = V(98, -20, -40), la = V(70, 8, 20),
	           rl = V(-10, 0, 0), ll = V(12, 0, 0) } },
	{ 0.09, P{ rootR = V(-4, -34, 0), rootP = V(0, -0.18, 0.05), head = V(-4, 26, 0), ra = V(70, 0, 35), la = V(95, 0, 8),
	           ll = V(14, 0, -6), rl = V(-12, 0, 6) } },
	{ 0.20, P{ rootR = V(-18, 36, 0), rootP = V(0, -0.2, -0.75), head = V(-8, -30, 0), ra = V(102, 0, -6), la = V(55, 0, 30),
	           ll = V(30, 0, -4), rl = V(-24, 0, 4) } },
	{ 0.32, P{ rootR = V(-16, 34, 0), rootP = V(0, -0.2, -0.7), head = V(-8, -28, 0), ra = V(98, 0, -4), la = V(55, 0, 30),
	           ll = V(28, 0, -4), rl = V(-22, 0, 4) } },
	{ 0.60, STANCE },
}

----------------------------------------------------------------------------
-- Melee weapons
----------------------------------------------------------------------------
-- Two-handed (Fire Axe, Crowbar). A: forehand from over the right shoulder
-- down across to the left hip. B: the backhand back up to the right.
local LIGHT_2H_A = {
	{ 0.00, READY_2H },
	{ 0.10, P{ rootR = V(2, -40, 0), rootP = V(0, 0.02, 0.1), head = V(0, 30, 0), ra = V(150, 0, 18), la = V(140, 0, 42) } },
	{ 0.18, P{ rootR = V(-14, 38, 0), rootP = V(0, -0.12, -0.45), head = V(-6, -22, 0), ra = V(92, 0, -40), la = V(82, 0, 32) } },
	{ 0.30, P{ rootR = V(-18, 52, 0), rootP = V(0, -0.15, -0.45), head = V(-8, -30, 0), ra = V(48, 0, -48), la = V(40, 0, 34) } },
	{ 0.50, READY_2H },
}
local LIGHT_2H_B = {
	{ 0.00, READY_2H },
	{ 0.10, P{ rootR = V(-8, 42, 0), rootP = V(0, -0.08, 0.05), head = V(-4, -26, 0), ra = V(45, 0, -50), la = V(37, 0, 36) } },
	{ 0.18, P{ rootR = V(-10, -30, 0), rootP = V(0, -0.05, -0.4), head = V(-4, 24, 0), ra = V(105, 0, -8), la = V(100, 0, 44) } },
	{ 0.30, P{ rootR = V(-4, -44, 0), rootP = V(0, 0, -0.35), head = V(0, 32, 0), ra = V(140, 0, 12), la = V(132, 0, 42) } },
	{ 0.50, READY_2H },
}

-- Knife heavy (0.95s, contact 0.45): coil back, then a long lunging stab.
local KNIFE_HEAVY = {
	{ 0.00, READY_1H },
	{ 0.28, P{ rootR = V(6, -32, 0), rootP = V(0, -0.12, 0.25), head = V(-2, 26, 0), ra = V(25, 0, 28), la = V(80, 0, 10),
	           ll = V(16, 0, -6), rl = V(-14, 0, 6) } },
	{ 0.45, P{ rootR = V(-24, 22, 0), rootP = V(0, -0.4, -1.0), head = V(-10, -18, 0), ra = V(96, 0, -6), la = V(20, 0, -25),
	           ll = V(48, 0, -4), rl = V(-38, 0, 4) } },
	{ 0.62, P{ rootR = V(-22, 20, 0), rootP = V(0, -0.38, -0.95), head = V(-10, -16, 0), ra = V(92, 0, -6), la = V(22, 0, -25),
	           ll = V(46, 0, -4), rl = V(-36, 0, 4) } },
	{ 0.95, READY_1H },
}

local function readyLoop(pose)
	return function(t, d)
		local b = sin(2 * pi * t / d)
		return with(pose, { ra = pose.ra + V(2 * b, 0, 0), la = pose.la + V(2 * b, 0, 0), head = pose.head + V(b, 0, 0) })
	end
end

----------------------------------------------------------------------------
-- Being grabbed (EnemyConfig grabAnims: playerGrabStart / Loop / End)
----------------------------------------------------------------------------
local function struggle(t, d)
	local s = sin(2 * pi * t / d)
	local s2 = sin(4 * pi * t / d + 0.7)
	return P{
		rootR = V(10 + 3 * s, 6 * s, 3 * s2), rootP = V(0, -0.1, 0.25),
		head = V(16 + 4 * s2, -26 + 10 * s, 0),
		ra = V(90 + 6 * s2, 0, -18 + 5 * s), la = V(94 - 6 * s2, 0, 18 + 5 * s),
		rl = V(-16, 0, 6), ll = V(22, 0, -6),
	}
end
local GRAB_START = {
	{ 0.00, REST },
	{ 0.12, P{ rootR = V(14, 0, 0), rootP = V(0, 0, 0.3), head = V(20, 0, 0), ra = V(75, 0, -6), la = V(75, 0, 6), rl = V(-10, 0, 4), ll = V(14, 0, -4) } },
	{ 0.45, struggle(0, 0.9) },
}
-- shove it off, stumble back onto one knee, get up (KaryonLabs reference)
local KNEEL = P{ rootR = V(-16, 0, 0), rootP = V(0, -1.0, 0.2), head = V(-12, 0, 0), ra = V(20, 0, 8), la = V(55, 0, 10),
	ll = V(75, 0, -4), rl = V(-40, 0, 4) }
local GRAB_ESCAPE = {
	{ 0.00, struggle(0, 0.9) },
	{ 0.14, P{ rootR = V(-16, 0, 0), rootP = V(0, -0.1, -0.45), head = V(-8, 0, 0), ra = V(102, 0, -20), la = V(102, 0, 20), rl = V(-24, 0, 4), ll = V(30, 0, -4) } },
	{ 0.36, P{ rootR = V(14, 0, 0), rootP = V(0, -0.35, 0.45), head = V(12, 0, 0), ra = V(40, 0, 35), la = V(40, 0, -35), rl = V(30, 0, 6), ll = V(-10, 0, -6) } },
	{ 0.58, KNEEL },
	{ 0.82, with(KNEEL, { head = V(-6, 0, 0), rootR = V(-12, 0, 0) }) },
	{ 1.10, REST },
}

----------------------------------------------------------------------------
-- Reactions and movement
----------------------------------------------------------------------------
-- hit flinch: torso and head jolt back (the arm poses are stripped after the
-- build, so a held gun stays where it was)
local FLINCH = {
	{ 0.00, REST },
	{ 0.06, P{ rootR = V(14, 12, 6), rootP = V(0, 0, 0.18), head = V(22, 14, 0) } },
	{ 0.18, P{ rootR = V(6, 6, 3), rootP = V(0, 0, 0.08), head = V(10, 6, 0) } },
	{ 0.40, REST },
}
-- landing from a fall (legs + torso): knees give, then stand up
local LAND = {
	{ 0.00, P{ rootR = V(-10, 0, 0), rootP = V(0, -0.4, 0), ll = V(30, 0, -6), rl = V(-15, 0, 6) } },
	{ 0.12, P{ rootR = V(-14, 0, 0), rootP = V(0, -0.55, 0), ll = V(38, 0, -6), rl = V(-20, 0, 6) } },
	{ 0.40, P{ rootR = V(-2, 0, 0), ll = V(0, 0, -3), rl = V(0, 0, 3) } },
}

-- diagonal walking: the forward stride and the side step at once (same cycle
-- as PlayerClips walk / strafe, so they blend with the four straight ones)
local function diag(side) -- 1 = forward-left, -1 = forward-right
	return function(t, d)
		local s = sin(2 * pi * t / d)
		local lead, follow = 13 * max(0, s), 9 * max(0, -s)
		local llz, rlz
		if side == 1 then llz, rlz = -lead, -follow else rlz, llz = lead, follow end
		return P{
			rootR = V(-4, 3 * s + 6 * side, 0), rootP = V(0, -0.07 * abs(s), 0), head = V(-1, -3 * s - 6 * side, 0),
			ra = V(20 * s, 0, 5), la = V(-20 * s, 0, -5),
			ll = V(26 * s, 0, llz), rl = V(-26 * s, 0, rlz),
		}
	end
end

----------------------------------------------------------------------------
-- Clip list
----------------------------------------------------------------------------
local A = Enum.AnimationPriority
M.PlayerClips = {
	{ name = "Fight Stance",      duration = 1.6,  loop = true, fps = 20, priority = A.Action,  mask = "noLegs", fn = fightStance },
	{ name = "Kick Roundhouse",   duration = 0.75, fps = 30, priority = A.Action4, fn = function(t) return keyed(t, ROUNDHOUSE) end },
	{ name = "Parry Counter",     duration = 0.6,  fps = 30, priority = A.Action4, fn = function(t) return keyed(t, COUNTER) end },
	{ name = "Melee 2H Light A",  duration = 0.5,  fps = 30, priority = A.Action4, mask = "noLegs", fn = function(t) return keyed(t, LIGHT_2H_A) end },
	{ name = "Melee 2H Light B",  duration = 0.5,  fps = 30, priority = A.Action4, mask = "noLegs", fn = function(t) return keyed(t, LIGHT_2H_B) end },
	{ name = "Knife Heavy",       duration = 0.95, fps = 30, priority = A.Action4, fn = function(t) return keyed(t, KNIFE_HEAVY) end },
	{ name = "Melee 1H Ready",    duration = 2.0,  loop = true, fps = 15, priority = A.Action, mask = "upper", fn = readyLoop(READY_1H) },
	{ name = "Melee 2H Ready",    duration = 2.0,  loop = true, fps = 15, priority = A.Action, mask = "upper", fn = readyLoop(READY_2H) },
	{ name = "Grabbed Start",     duration = 0.45, fps = 30, priority = A.Action3, fn = function(t) return keyed(t, GRAB_START) end },
	{ name = "Grabbed Struggle",  duration = 0.9,  loop = true, fps = 30, priority = A.Action3, fn = struggle },
	{ name = "Grab Escape",       duration = 1.1,  fps = 30, priority = A.Action4, fn = function(t) return keyed(t, GRAB_ESCAPE) end },
	{ name = "Hit Flinch",        duration = 0.4,  fps = 30, priority = A.Action2, mask = "noLegs", torsoOnly = true, fn = function(t) return keyed(t, FLINCH) end },
	{ name = "Land",              duration = 0.4,  fps = 30, priority = A.Action2, mask = "lower", fn = function(t) return keyed(t, LAND) end },
	{ name = "Walk Forward Left", duration = 0.67, loop = true, fps = 30, priority = A.Movement, fn = diag(1) },
	{ name = "Walk Forward Right",duration = 0.67, loop = true, fps = 30, priority = A.Movement, fn = diag(-1) },
	-- a forward-right stride played backwards travels back and to the left
	{ name = "Walk Back Left",    duration = 0.67, loop = true, fps = 30, priority = A.Movement, fn = backwards(diag(-1)) },
	{ name = "Walk Back Right",   duration = 0.67, loop = true, fps = 30, priority = A.Movement, fn = backwards(diag(1)) },
}

function M.BuildAll()
	local pf = ReplicatedStorage:WaitForChild("PlayerAnimSaves")
	local built = {}
	for _, def in ipairs(M.PlayerClips) do
		local kfs = AA.build(def)
		kfs:SetAttribute("GeneratedBy", "AnimAuthoring (CombatClips)")
		if def.torsoOnly then
			for _, d in ipairs(kfs:GetDescendants()) do
				if d:IsA("Pose") and (d.Name == "Right Arm" or d.Name == "Left Arm") then d:Destroy() end
			end
		end
		local old = pf:FindFirstChild(def.name)
		if old then old:Destroy() end
		kfs.Parent = pf
		table.insert(built, "Player/" .. def.name)
	end
	return built
end

M.PoseAt = function(name, t)
	for _, def in ipairs(M.PlayerClips) do
		if def.name == name then return P(def.fn(t, def.duration)) end
	end
end

return M
