-- PlayerClips (dev tool, ServerStorage - never runs in game)
--
-- The player's own locomotion and action clips, authored with AnimAuthoring
-- (same body terms: degrees in torso space, X + swings a limb forward and
-- - leans the torso forward, Y + turns left, Z + raises the right limb
-- outward / moves the left limb inward; rootP in studs, +Y up, -Z forward).
-- They replace the imported clips in ReplicatedStorage.PlayerAnimSaves (the
-- old ones move to PlayerAnimSaves.Unused) and add the missing ones, so every
-- player animation is ours to upload. Weapon extras go to WeaponAnimSaves.
--   require(game.ServerStorage.PlayerClips:Clone()).BuildAll()

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AA = require(game:GetService("ServerStorage"):WaitForChild("AnimAuthoring"):Clone())

local V = Vector3.new
local sin, cos, abs, max, pi = math.sin, math.cos, math.abs, math.max, math.pi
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
local function add(a, d)
	local out = {}
	for _, f in ipairs(FIELDS) do out[f] = a[f] + (d[f] or Vector3.zero) end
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
-- Standing
----------------------------------------------------------------------------
local REST = P{ ra = V(3, 0, 4), la = V(3, 0, -4), rl = V(0, 0, 3), ll = V(0, 0, -3), head = V(-2, 0, 0), rootR = V(-2, 0, 0) }

local function idle(t, d)
	local b = sin(2 * pi * t / d)
	return add(REST, { rootR = V(0.8 * b, 0, 0), rootP = V(0, 0.02 * b, 0), head = V(1.2 * b, 2 * sin(pi * t / d), 0),
		ra = V(1.5 * b, 0, 0), la = V(1.5 * b, 0, 0) })
end

-- hurt: hunched, left hand pressed to the side, weight on the left leg
local CLUTCH = V(48, -15, 38)
local function idleHurt(t, d)
	local b = sin(2 * pi * t / d)
	return { rootR = V(-14 + 2.5 * b, 4, 0), rootP = V(0, -0.15 + 0.03 * b, 0), head = V(-10 + 3 * b, 4, 0),
		la = CLUTCH + V(2 * b, 0, 0), ra = V(8 + 2 * b, 0, 8), rl = V(-6, 0, 5), ll = V(8, 0, -4) }
end

----------------------------------------------------------------------------
-- Walking / running (one cycle = two steps)
----------------------------------------------------------------------------
local function walk(t, d)
	local s = sin(2 * pi * t / d)
	return { rootR = V(-4, 4 * s, 0), rootP = V(0, -0.07 * abs(s), 0), head = V(-1, -3 * s, 0),
		ra = V(24 * s, 0, 4), la = V(-24 * s, 0, -4), ll = V(30 * s, 0, 0), rl = V(-30 * s, 0, 0) }
end

local function strafe(side) -- 1 = to the left, -1 = to the right
	return function(t, d)
		local s = sin(2 * pi * t / d)
		local lead, follow = 18 * max(0, s), 12 * max(0, -s)
		local ll, rl
		if side == 1 then ll, rl = V(0, 0, -lead), V(0, 0, -follow) else rl, ll = V(0, 0, lead), V(0, 0, follow) end
		return { rootR = V(-3, 0, 0), rootP = V(0, -0.05 * abs(s), 0), head = V(-1, 0, 0),
			ra = V(4, 0, 6 + 3 * abs(s)), la = V(4, 0, -6 - 3 * abs(s)), ll = ll, rl = rl }
	end
end

local function sprint(t, d)
	local s = sin(2 * pi * t / d)
	return { rootR = V(-16, 6 * s, 0), rootP = V(0, -0.08 - 0.16 * abs(s), 0), head = V(8, -4 * s, 0),
		ra = V(55 * s, 0, 10), la = V(-55 * s, 0, -10), ll = V(58 * s, 0, 0), rl = V(-58 * s, 0, 0) }
end

-- hurt locomotion (right leg injured: short stiff stride, uneven dip)
local function hurtWalk(t, d)
	local s = sin(2 * pi * t / d)
	return { rootR = V(-14, 5 * s, 6 + 3 * s), rootP = V(0, -0.18 - 0.12 * abs(s) - 0.1 * max(0, -s), 0),
		head = V(-8 + 3 * abs(s), -4 * s, -3 * s), la = CLUTCH, ra = V(6 + 14 * s, 0, 6), ll = V(26 * s, 0, 0), rl = V(-15 * s, 0, 3) }
end
local function hurtStrafe(side)
	return function(t, d)
		local s = sin(2 * pi * t / d)
		local lead, follow = 16 * max(0, s), 10 * max(0, -s)
		local ll, rl
		if side == 1 then ll, rl = V(0, 0, -lead), V(0, 0, -follow) else rl, ll = V(0, 0, lead), V(0, 0, follow) end
		return { rootR = V(-13, 0, 6 + 3 * s * side), rootP = V(0, -0.18 - 0.1 * abs(s), 0), head = V(-8, 0, -2 * s),
			la = CLUTCH, ra = V(8, 0, 10 + 4 * s), ll = ll, rl = rl }
	end
end
local function hurtSprint(t, d)
	local s = sin(2 * pi * t / d)
	return { rootR = V(-18, 6 * s, 5), rootP = V(0, -0.15 - 0.15 * abs(s) - 0.1 * max(0, -s), 0), head = V(2, -4 * s, 0),
		la = CLUTCH + V(-10, 0, 0), ra = V(40 * s, 0, 10), ll = V(48 * s, 0, 0), rl = V(-30 * s, 0, 3) }
end

----------------------------------------------------------------------------
-- Crouching (hips low, one knee forward)
----------------------------------------------------------------------------
local CROUCH = P{ rootP = V(0, -0.9, 0), rootR = V(-14, 0, 0), head = V(4, 0, 0), ra = V(25, 0, -2), la = V(25, 0, 2),
	ll = V(70, 0, -4), rl = V(-20, 0, 6) }
local function crouchIdle(t, d)
	local b = sin(2 * pi * t / d)
	return add(CROUCH, { rootP = V(0, 0.02 * b, 0), head = V(1.5 * b, 0, 0), ra = V(1.5 * b, 0, 0), la = V(1.5 * b, 0, 0) })
end
local function crouchWalk(kind)
	return function(t, d)
		local s = sin(2 * pi * t / d)
		local ll, rl
		if kind == "fwd" then
			ll, rl = V(30 + 22 * s, 0, 0), V(30 - 22 * s, 0, 0)
		elseif kind == "left" then
			ll, rl = V(35, 0, -12 * max(0, s)), V(35, 0, -8 * max(0, -s))
		else
			ll, rl = V(35, 0, 8 * max(0, -s)), V(35, 0, 12 * max(0, s))
		end
		return with(CROUCH, { rootP = V(0, -0.75 - 0.05 * abs(s), 0), rootR = V(-18, kind == "fwd" and 3 * s or 0, 0),
			ra = V(25 + 8 * s, 0, -2), la = V(25 - 8 * s, 0, 2), ll = ll, rl = rl })
	end
end

----------------------------------------------------------------------------
-- Actions
----------------------------------------------------------------------------
-- heal (1.65s): bring both hands in front, press the herb / injector into the
-- left forearm, breathe out. Arms + torso only, so you can keep walking.
local HEAL_KEYS = {
	{ 0.00, REST },
	{ 0.30, P{ rootR = V(-8, 10, 0), head = V(-20, 15, 0), la = V(55, 0, -25), ra = V(60, -35, -35) } },
	{ 0.55, P{ rootR = V(-10, 12, 0), head = V(-24, 18, 0), la = V(60, 0, -28), ra = V(52, -40, -40) } },
	{ 1.10, P{ rootR = V(-10, 12, 0), head = V(-24, 18, 0), la = V(60, 0, -28), ra = V(56, -38, -38) } },
	{ 1.35, P{ rootR = V(-4, 4, 0), head = V(-8, 4, 0), la = V(25, 0, -10), ra = V(20, 0, 10) } },
	{ 1.65, REST },
}

-- pickup (0.55s): bend down and grab with the right hand
local PICKUP_LOW = P{ rootR = V(-45, 0, 0), rootP = V(0, -0.75, 0.3), head = V(-8, 0, 0), ra = V(78, 0, 4), la = V(25, 0, -10),
	rl = V(55, 0, 0), ll = V(35, 0, 0) }
local PICKUP_KEYS = {
	{ 0.00, REST },
	{ 0.20, PICKUP_LOW },
	{ 0.30, with(PICKUP_LOW, { ra = V(70, 0, 2) }) },
	{ 0.55, REST },
}

-- kick (0.7s): chamber, push-kick out (contact ~0.28s), recover
local KICK_KEYS = {
	{ 0.00, REST },
	{ 0.15, P{ rootR = V(8, 0, 0), rootP = V(0, 0.05, 0.1), rl = V(70, 0, 0), ll = V(-5, 0, 0), ra = V(-15, 0, 15), la = V(30, 0, -15), head = V(-4, 0, 0) } },
	{ 0.28, P{ rootR = V(18, 0, 0), rootP = V(0, 0.05, 0.25), rl = V(95, 0, 0), ll = V(-12, 0, 0), ra = V(-25, 0, 20), la = V(40, 0, -20), head = V(-12, 0, 0) } },
	{ 0.42, P{ rootR = V(14, 0, 0), rootP = V(0, 0.03, 0.2), rl = V(80, 0, 0), ll = V(-10, 0, 0), ra = V(-20, 0, 18), la = V(35, 0, -18), head = V(-10, 0, 0) } },
	{ 0.70, REST },
}

-- vault (0.6s): plant both hands, swing the legs up and over, land
local VAULT_KEYS = {
	{ 0.00, REST },
	{ 0.12, P{ rootR = V(-25, 0, 0), rootP = V(0, 0.2, -0.2), ra = V(55, 0, 6), la = V(55, 0, -6), head = V(10, 0, 0), ll = V(20, 0, 0), rl = V(10, 0, 0) } },
	{ 0.28, P{ rootR = V(-20, 0, -12), rootP = V(0, 1.1, -0.5), ra = V(20, 0, 10), la = V(25, 0, -10), head = V(12, 0, 0), ll = V(80, 0, -20), rl = V(70, 0, -20) } },
	{ 0.42, P{ rootR = V(-8, 0, -6), rootP = V(0, 0.6, -0.8), ra = V(10, 0, 30), la = V(30, 0, -20), head = V(4, 0, 0), ll = V(40, 0, -6), rl = V(20, 0, -6) } },
	{ 0.60, P{ rootR = V(-10, 0, 0), rootP = V(0, -0.2, 0), ra = V(10, 0, 12), la = V(10, 0, -12), ll = V(10, 0, 0), rl = V(-6, 0, 0) } },
}

----------------------------------------------------------------------------
-- Weapon extras
----------------------------------------------------------------------------
local RIFLE_READY = P{ rootR = V(-4, -10, 0), head = V(-6, 8, 0), ra = V(40, 0, -6), la = V(55, 0, 34) }
-- bolt action (0.5s): right hand up to the bolt, back, forward, down
local BOLT_KEYS = {
	{ 0.00, RIFLE_READY },
	{ 0.12, with(RIFLE_READY, { ra = V(62, 22, -28), head = V(-8, 10, 0) }) },
	{ 0.24, with(RIFLE_READY, { ra = V(52, 30, -36), head = V(-8, 10, 0) }) },
	{ 0.36, with(RIFLE_READY, { ra = V(62, 20, -26), head = V(-7, 9, 0) }) },
	{ 0.50, RIFLE_READY },
}

local A = Enum.AnimationPriority
M.PlayerClips = {
	{ name = "Idle",              duration = 2.4,  loop = true, priority = A.Idle, fn = idle },
	{ name = "Idle Hurt",         duration = 2.0,  loop = true, priority = A.Idle, fn = idleHurt },
	{ name = "Walk Forward",      duration = 0.67, loop = true, priority = A.Movement, fps = 30, fn = walk },
	{ name = "Walk Back",         duration = 0.67, loop = true, priority = A.Movement, fps = 30, fn = backwards(walk) },
	{ name = "Walk Left",         duration = 0.67, loop = true, priority = A.Movement, fps = 30, fn = strafe(1) },
	{ name = "Walk Right",        duration = 0.67, loop = true, priority = A.Movement, fps = 30, fn = strafe(-1) },
	{ name = "Sprint",            duration = 0.55, loop = true, priority = A.Movement, fps = 30, fn = sprint },
	{ name = "Sprint Hurt",       duration = 0.7,  loop = true, priority = A.Movement, fps = 30, fn = hurtSprint },
	{ name = "Walk Forward Hurt", duration = 1.1,  loop = true, priority = A.Movement, fn = hurtWalk },
	{ name = "Walk Left Hurt",    duration = 1.1,  loop = true, priority = A.Movement, fn = hurtStrafe(1) },
	{ name = "Walk Right Hurt",   duration = 1.1,  loop = true, priority = A.Movement, fn = hurtStrafe(-1) },
	{ name = "Crouch (Idle)",     duration = 2.0,  loop = true, priority = A.Idle, fn = crouchIdle },
	{ name = "Crouch (Walk)",     duration = 1.0,  loop = true, priority = A.Movement, fn = crouchWalk("fwd") },
	{ name = "Crouch Walk Back",  duration = 1.0,  loop = true, priority = A.Movement, fn = backwards(crouchWalk("fwd")) },
	{ name = "Crouch Walk Left",  duration = 1.0,  loop = true, priority = A.Movement, fn = crouchWalk("left") },
	{ name = "Crouch Walk Right", duration = 1.0,  loop = true, priority = A.Movement, fn = crouchWalk("right") },
	{ name = "Healing",           duration = 1.65, fps = 30, priority = A.Action4, mask = "noLegs", fn = function(t) return keyed(t, HEAL_KEYS) end },
	{ name = "Pickup",            duration = 0.55, fps = 30, priority = A.Action4, fn = function(t) return keyed(t, PICKUP_KEYS) end },
	{ name = "Kick",              duration = 0.7,  fps = 30, priority = A.Action3, fn = function(t) return keyed(t, KICK_KEYS) end },
	{ name = "Vault",             duration = 0.6,  fps = 30, priority = A.Action4, fn = function(t) return keyed(t, VAULT_KEYS) end },
}
M.WeaponClips = {
	{ name = "Rifle Bolt", duration = 0.5, fps = 30, priority = A.Action2, mask = "upper", fn = function(t) return keyed(t, BOLT_KEYS) end },
}

function M.BuildAll()
	local pf = ReplicatedStorage:WaitForChild("PlayerAnimSaves")
	local wf = ReplicatedStorage:WaitForChild("WeaponAnimSaves")
	local unused = pf:FindFirstChild("Unused") or Instance.new("Folder")
	unused.Name = "Unused"
	unused.Parent = pf
	local built = {}
	local function put(folder, def)
		local kfs = AA.build(def)
		kfs:SetAttribute("GeneratedBy", "AnimAuthoring (PlayerClips)")
		local old = folder:FindFirstChild(def.name)
		if old then
			local gen = tostring(old:GetAttribute("GeneratedBy") or "")
			if gen:find("AnimAuthoring") then
				old:Destroy()
			else
				-- an imported clip: keep it out of the way, never in the upload list
				local prev = unused:FindFirstChild(def.name)
				if prev then prev:Destroy() end
				old.Parent = unused
			end
		end
		kfs.Parent = folder
		table.insert(built, folder.Name .. "/" .. def.name)
	end
	for _, def in ipairs(M.PlayerClips) do put(pf, def) end
	for _, def in ipairs(M.WeaponClips) do put(wf, def) end
	return built
end

M.PoseAt = function(name, t)
	for _, list in ipairs({ M.PlayerClips, M.WeaponClips }) do
		for _, def in ipairs(list) do
			if def.name == name then return P(def.fn(t, def.duration)) end
		end
	end
end

return M
