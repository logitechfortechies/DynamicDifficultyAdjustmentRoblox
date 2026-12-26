-- AnomalyClips (dev tool, ServerStorage): the special anomalies' animation
-- clips, built with AnimAuthoring (same body terms: X pitch, + swings a limb
-- forward / - leans the torso forward, + tips the head back; Z + raises the
-- right limb outward; rootP in studs, +Y up, -Z forward). Written into
-- ReplicatedStorage.ZombieWaveSystemV1.AnimSaves; ZombieRoundDirector
-- registers them at runtime.
--   require(game.ServerStorage.AnomalyClips:Clone()).BuildAll()

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AA = require(game:GetService("ServerStorage"):WaitForChild("AnimAuthoring"):Clone())

local V = Vector3.new
local sin, abs, pi, max = math.sin, math.abs, math.pi, math.max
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
local function smooth(x) x = math.clamp(x, 0, 1) return x * x * (3 - 2 * x) end
local function keyed(t, keys)
	if t <= keys[1][1] then return keys[1][2] end
	for i = 1, #keys - 1 do
		local a, b = keys[i], keys[i + 1]
		if t <= b[1] then return mix(a[2], b[2], smooth((t - a[1]) / (b[1] - a[1]))) end
	end
	return keys[#keys][2]
end

local M = {}

----------------------------------------------------------------------------
-- Crawler (haiyori): prone on its belly, head craned up, dragging itself on
-- its arms; the leg stumps trail behind.
----------------------------------------------------------------------------
local PRONE = P{ rootR = V(-86, 0, 0), rootP = V(0, -2.42, -0.4), head = V(62, 0, 0),
                 ra = V(150, 0, 14), la = V(150, 0, -14), rl = V(-6, 0, 4), ll = V(-6, 0, -4) }

local function crawlIdle(t, dur)
	local s = sin(2 * pi * t / dur)
	local p = table.clone(PRONE)
	p.rootR = V(-86 + 1.5 * s, 0, 0)
	p.head = V(62 + 4 * s, 10 * sin(pi * t / dur), 0)
	p.ra = V(150 + 4 * s, 0, 14)
	p.la = V(150 - 4 * s, 0, -14)
	return p
end

local function crawl(t, dur)
	local s = sin(2 * pi * t / dur)
	return {
		rootR = V(-84, 8 * s, 6 * s),
		rootP = V(0.1 * s, -2.38 + 0.05 * abs(s), -0.4),
		head  = V(58, -6 * s, -4 * s),
		ra    = V(150 + 28 * s, 0, 12),
		la    = V(150 - 28 * s, 0, -12),
		rl    = V(-4 + 9 * s, 0, 5),
		ll    = V(-4 - 9 * s, 0, -5),
	}
end

-- strike lands at 0.42s (EnemyConfig AttackWindup)
local LUNGE = {
	{ 0.00, PRONE },
	{ 0.30, P{ rootR = V(-58, 0, 0), rootP = V(0, -1.95, 0.1), head = V(45, 0, 0), ra = V(176, 0, 25), la = V(170, 0, -25), rl = V(-10, 0, 4), ll = V(-10, 0, -4) } },
	{ 0.42, P{ rootR = V(-88, 0, 0), rootP = V(0, -2.42, -1.1), head = V(55, 0, 0), ra = V(112, 0, 6), la = V(118, 0, -6), rl = V(-4, 0, 4), ll = V(-4, 0, -4) } },
	{ 0.70, P{ rootR = V(-87, 0, 0), rootP = V(0, -2.42, -0.9), head = V(58, 0, 0), ra = V(118, 0, 8), la = V(122, 0, -8) } },
	{ 1.07, PRONE },
}
local HIT = {
	{ 0.00, PRONE },
	{ 0.07, P{ rootR = V(-74, 0, 6), rootP = V(0, -2.3, 0), head = V(80, 8, 0), ra = V(135, 0, 30), la = V(140, 0, -30) } },
	{ 0.50, PRONE },
}
local function crawlStagger(t)
	local s = sin(2 * pi * t)
	local sway = P{ rootR = V(-82, 6 * s, 22 * s), rootP = V(0.2 * s, -2.35, -0.3), head = V(40, 12 * s, 18 * s),
	                ra = V(130 + 15 * s, 0, 25), la = V(130 - 15 * s, 0, -25), rl = V(-6, 0, 6), ll = V(-6, 0, -6) }
	if t < 0.2 then return mix(PRONE, sway, smooth(t / 0.2)) end
	if t > 1.6 then return mix(sway, PRONE, smooth((t - 1.6) / 0.4)) end
	return sway
end
-- ankle grab: half-raised, both hands clamped forward, shaking
local function crawlGrab(t)
	local s = sin(2 * pi * t / 0.25)
	return {
		rootR = V(-70, 2 * s, 0),
		rootP = V(0, -2.15, -0.7),
		head  = V(50 + 3 * s, 0, 0),
		ra    = V(122 + 4 * s, 0, 8),
		la    = V(122 - 4 * s, 0, -8),
		rl    = V(-8, 0, 4),
		ll    = V(-8, 0, -4),
	}
end

----------------------------------------------------------------------------
-- Onryo shriek: rears back, arms flung out, head thrown back, trembling.
-- The scream itself starts at ~0.45s (EnemyConfig ShriekWindup).
----------------------------------------------------------------------------
local Z0 = P{ rootR = V(-8, 0, 0), head = V(-5, 0, 0), ra = V(75, 0, -4), la = V(75, 0, 4) }
local REAR = P{ rootR = V(14, 0, 0), rootP = V(0, 0, 0.25), head = V(42, 0, 0), ra = V(30, 0, 62), la = V(30, 0, -62),
                rl = V(-6, 0, 0), ll = V(6, 0, 0) }
local function shriek(t)
	if t < 0.35 then return mix(Z0, REAR, smooth(t / 0.35)) end
	if t < 1.9 then
		local q = sin(t * 45)
		local p = table.clone(REAR)
		p.head = V(42 + 3 * q, 3 * sin(t * 31), 2 * q)
		p.ra = V(30 + 4 * q, 0, 62 + 3 * q)
		p.la = V(30 - 4 * q, 0, -62 - 3 * q)
		p.rootR = V(14 + 1.5 * q, 0, 0)
		return p
	end
	return mix(REAR, Z0, smooth((t - 1.9) / 0.3))
end

----------------------------------------------------------------------------
-- Gaki spit: draws back, swells, heaves forward (glob released at 0.55s).
----------------------------------------------------------------------------
local SPIT = {
	{ 0.00, Z0 },
	{ 0.40, P{ rootR = V(18, 0, 0), rootP = V(0, 0.05, 0.25), head = V(35, 0, 0), ra = V(25, 0, 30), la = V(25, 0, -30) } },
	{ 0.55, P{ rootR = V(-34, 0, 0), rootP = V(0, -0.3, -0.45), head = V(-28, 0, 0), ra = V(40, 0, 12), la = V(40, 0, -12), rl = V(-12, 0, 0), ll = V(16, 0, 0) } },
	{ 0.80, P{ rootR = V(-28, 0, 0), rootP = V(0, -0.25, -0.35), head = V(-20, 0, 0), ra = V(45, 0, 10), la = V(45, 0, -10), rl = V(-10, 0, 0), ll = V(12, 0, 0) } },
	{ 1.10, Z0 },
}

----------------------------------------------------------------------------
-- Zombie locomotion (our own versions of the imported idle / walk / runner
-- clips; same names so ZombieRoundDirector keeps using them).
----------------------------------------------------------------------------
local function zIdle1(t, dur) -- swaying, arms half raised, head lolling
	local s, h = sin(2 * pi * t / dur), sin(pi * t / dur)
	return P{ rootR = V(-10 + 2 * s, 4 * h, 3 * s), rootP = V(0, 0.02 * s, 0), head = V(-8 + 4 * s, 10 * h, 6 * s),
		ra = V(58 + 6 * s, 0, -4), la = V(52 - 6 * s, 0, 4), rl = V(-4, 0, 4), ll = V(6, 0, -4) }
end
local function zIdle2(t, dur) -- arms hanging, head hanging to one side
	local s, h = sin(2 * pi * t / dur), sin(pi * t / dur)
	return P{ rootR = V(-16 + 2 * s, -3 * h, -4), rootP = V(0, -0.05 + 0.02 * s, 0), head = V(-20 + 6 * s, 15 * h, 14),
		ra = V(10 + 4 * s, 0, 6), la = V(8 - 4 * s, 0, -6), rl = V(4, 0, 3), ll = V(-3, 0, -3) }
end
local function zWalk(kind)
	return function(t, dur)
		local s = sin(2 * pi * t / dur)
		local sw = 22
		local ll, rl
		if kind == "left" then
			ll, rl = V(6 * s, 0, -14 * max(0, s)), V(-6 * s, 0, -9 * max(0, -s))
		elseif kind == "right" then
			ll, rl = V(6 * s, 0, 9 * max(0, -s)), V(-6 * s, 0, 14 * max(0, s))
		else
			ll, rl = V(sw * s, 0, 0), V(-sw * s * 0.8, 0, 2) -- the right leg drags a little
		end
		return P{ rootR = V(-12, 6 * s, 5 * s), rootP = V(0, -0.06 - 0.08 * abs(s) - 0.05 * max(0, -s), 0),
			head = V(-8 + 3 * abs(s), -8 * s, -6 * s), ra = V(72 + 6 * s, 0, -4), la = V(66 - 6 * s, 0, 4), ll = ll, rl = rl }
	end
end
local function shamblerIdle(t, dur) -- heavy, rocking on its feet
	local s, h = sin(2 * pi * t / dur), sin(4 * pi * t / dur)
	return P{ rootR = V(-14 + 3 * s, 0, 6 * s), rootP = V(0, -0.08 + 0.03 * h, 0), head = V(-12 + 5 * h, 12 * s, 10 * s),
		ra = V(30 + 8 * s, 0, 4), la = V(26 - 8 * s, 0, -4), rl = V(-4, 0, 6), ll = V(4, 0, -6) }
end
local function runnerIdle(t, dur) -- crouched and twitchy, ready to bolt
	local s = sin(2 * pi * t / dur)
	local tw = sin(2 * pi * t / dur * 7) * math.clamp(sin(2 * pi * t / dur * 1.5) * 3 - 2, 0, 1)
	return P{ rootR = V(-26 + 2 * s, 6 * tw, 0), rootP = V(0, -0.35 + 0.03 * s, 0), head = V(18 + 6 * tw, 14 * tw, 8 * tw),
		ra = V(-20 + 6 * s, 0, 12), la = V(-20 - 6 * s, 0, -12), rl = V(30, 0, 4), ll = V(10, 0, -4) }
end
local function runnerRun(t, dur) -- flat-out sprint, leaning hard, arms flailing
	local s = sin(2 * pi * t / dur)
	return P{ rootR = V(-32, 8 * s, 0), rootP = V(0, -0.15 - 0.18 * abs(s), -0.1), head = V(24, -6 * s, 0),
		ra = V(-50 * s - 10, 0, 18), la = V(50 * s - 10, 0, -18), ll = V(62 * s, 0, 0), rl = V(-62 * s, 0, 0) }
end

M.Clips = {
	{ name = "Zombie Idle 1",   duration = 2.05, loop = true, fn = zIdle1 },
	{ name = "Zombie Idle 2",   duration = 2.25, loop = true, fn = zIdle2 },
	{ name = "Zombie Walk 1",   duration = 0.8,  loop = true, fps = 30, fn = zWalk("fwd") },
	{ name = "Zombie Walk 2",   duration = 0.8,  loop = true, fps = 30, fn = function(t, d) return zWalk("fwd")(d - t, d) end },
	{ name = "Zombie Walk 3",   duration = 0.8,  loop = true, fps = 30, fn = zWalk("left") },
	{ name = "Zombie Walk 4",   duration = 0.8,  loop = true, fps = 30, fn = zWalk("right") },
	{ name = "Shambler Idle",   duration = 3.0,  loop = true, fn = shamblerIdle },
	{ name = "Runner Idle",     duration = 3.0,  loop = true, fps = 30, fn = runnerIdle },
	{ name = "Runner Run",      duration = 1.0,  loop = true, fps = 30, fn = runnerRun },
	{ name = "Crawler Idle",    duration = 2.4,  loop = true,  fn = crawlIdle },
	{ name = "Crawler Crawl",   duration = 1.2,  loop = true,  fn = crawl },
	{ name = "Crawler Lunge",   duration = 1.07, fn = function(t) return keyed(t, LUNGE) end },
	{ name = "Crawler Hit",     duration = 0.5,  fn = function(t) return keyed(t, HIT) end },
	{ name = "Crawler Stagger", duration = 2.0,  fn = crawlStagger },
	{ name = "Crawler Grab",    duration = 1.0,  loop = true,  fn = crawlGrab },
	{ name = "Screamer Shriek", duration = 2.2,  fn = shriek },
	{ name = "Gaki Spit",       duration = 1.1,  fn = function(t) return keyed(t, SPIT) end },
}

function M.BuildAll()
	local folder = (ReplicatedStorage.ZombieWaveSystemV1:FindFirstChild("AnimSaves") or game:GetService("ServerStorage"):FindFirstChild("ZombieAnimSaves"))
	local built = {}
	for _, def in ipairs(M.Clips) do
		local kfs = AA.build(def)
		kfs:SetAttribute("GeneratedBy", "AnimAuthoring (AnomalyClips)")
		local old = folder:FindFirstChild(def.name)
		if old then
			if tostring(old:GetAttribute("GeneratedBy") or ""):find("Anim") then
				old:Destroy()
			else
				-- an imported clip: keep it, out of the way (never uploaded)
				local unused = folder:FindFirstChild("Unused") or Instance.new("Folder")
				unused.Name = "Unused"
				unused.Parent = folder
				local prev = unused:FindFirstChild(def.name)
				if prev then prev:Destroy() end
				old.Parent = unused
			end
		end
		kfs.Parent = folder
		table.insert(built, def.name)
	end
	return built
end

return M
