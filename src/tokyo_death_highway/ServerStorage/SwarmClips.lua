--!nocheck
-- SwarmClips (ServerStorage, Jan 2 2027, Alex: "zombie models and system+animations", "R6 animations. design choice"): R6 clips for the long arms with claws,
-- for the ones who run on all fours and for the swarm. Same terms as AnomalyClips (X + swings a limb forward / - leans the torso forward, Y + turns left,
-- Z + lifts the right limb outward; rootP in studs).   require(game.ServerStorage.SwarmClips:Clone()).BuildAll()
local RS = game:GetService("ReplicatedStorage")
local AA = require(game:GetService("ServerStorage"):WaitForChild("AnimAuthoring"):Clone())
local V, sin, cos, abs, pi, max, clamp = Vector3.new, math.sin, math.cos, math.abs, math.pi, math.max, math.clamp
local FIELDS = { "rootR", "rootP", "head", "ra", "la", "rl", "ll" }
local function P(t) local o = {} for _, f in ipairs(FIELDS) do o[f] = t[f] or Vector3.zero end return o end
local function flip(p) -- the same with the other hand
	local m = function(v) return V(v.X, -v.Y, -v.Z) end
	return P{ rootR = m(p.rootR), rootP = V(-p.rootP.X, p.rootP.Y, p.rootP.Z), head = m(p.head), ra = m(p.la), la = m(p.ra), rl = m(p.ll), ll = m(p.rl) }
end
local function mix(a, b, k) local o = {} for _, f in ipairs(FIELDS) do o[f] = a[f]:Lerp(b[f], k) end return o end
local function keyed(t, K, hard)
	if t <= K[1][1] then return K[1][2] end
	for i = 1, #K - 1 do local a, b = K[i], K[i + 1] if t <= b[1] then local x = (t - a[1]) / (b[1] - a[1]) if b[3] then x = x * x * x else x = x * x * (3 - 2 * x) end return mix(a[2], b[2], x) end end
	return K[#K][2]
end
local M = {}

-- standing with arms that are too long: bent over, the claws hang at the knees and open and close
local function clawIdle(t, d)
	local s, h = sin(2 * pi * t / d), sin(4 * pi * t / d + 0.7)
	return P{ rootR = V(-24 + 2 * s, 3 * h, 3 * s), rootP = V(0, -0.12 + 0.03 * s, 0.05), head = V(20 + 5 * h, 9 * s, 8 * h), ra = V(30 + 5 * s, 0, 7 + 3 * h), la = V(26 - 5 * s, 0, -7 - 3 * s), rl = V(28, 0, 5), ll = V(14, 0, -5) }
end
-- it drags itself forward shoulder by shoulder
local function clawWalk(t, d)
	local a = 2 * pi * t / d local s, c = sin(a), cos(a)
	return P{ rootR = V(-27 - 3 * abs(c), 13 * s, 9 * s), rootP = V(0.06 * s, -0.16 - 0.10 * abs(s), 0), head = V(23 - 3 * abs(c), -12 * s, -10 * s),
		ra = V(34 - 30 * s, 0, 8 + 4 * c), la = V(34 + 30 * s, 0, -8 + 4 * c), ll = V(20 - 27 * s, 0, -3), rl = V(20 + 27 * s, 0, 3) }
end
-- the swarm: falling forward more than running, both arms out for you
local function swarmRun(t, d)
	local a = 2 * pi * t / d local s, c = sin(a), cos(a)
	return P{ rootR = V(-38 + 4 * sin(2 * a), 12 * s, 7 * c), rootP = V(0, -0.22 - 0.20 * abs(s), -0.15), head = V(32 + 5 * sin(2 * a), -10 * s, -6 * c),
		ra = V(124 + 34 * s, 0, 10 + 8 * c), la = V(116 - 34 * s, 0, -10 + 8 * c), ll = V(30 - 62 * s, 0, -3), rl = V(30 + 62 * s, 0, 3) }
end
-- arms thrown back, head first
local function swarmRun2(t, d)
	local a = 2 * pi * t / d local s, c = sin(a), cos(a)
	return P{ rootR = V(-44, 10 * s, 5 * s), rootP = V(0, -0.28 - 0.18 * abs(s), -0.1), head = V(40, -8 * s, 9 * c), ra = V(-14 + 24 * c, 0, 24), la = V(-14 - 24 * c, 0, -24), ll = V(36 - 64 * s, 0, 0), rl = V(36 + 64 * s, 0, 0) }
end
-- on all fours: a dog's gallop. Hands land first, then the feet swing in under it
local function gallop(t, d)
	local a = 2 * pi * t / d
	return P{ rootR = V(-66 + 11 * sin(a + 0.4), 4 * sin(a), 5 * cos(a)), rootP = V(0, -0.62 + 0.24 * sin(a + 1.5), -0.1), head = V(56 - 8 * sin(a + 0.4), 0, 6 * sin(a)),
		ra = V(70 + 46 * sin(a), 0, 9), la = V(70 + 46 * sin(a - 0.75), 0, -9), rl = V(62 + 46 * sin(a + pi - 0.3), 0, 6), ll = V(62 + 46 * sin(a + pi + 0.45), 0, -6) }
end
local function prowl(t, d)
	local a = 2 * pi * t / d local s, c = sin(a), cos(a)
	return P{ rootR = V(-62 + 3 * sin(2 * a), 5 * s, 8 * s), rootP = V(0.08 * s, -0.66 + 0.05 * sin(2 * a), 0), head = V(50, -7 * s, -8 * s),
		ra = V(66 + 20 * s, 0, 10), la = V(66 - 20 * s, 0, -10), rl = V(60 - 22 * s, 0, 8), ll = V(60 + 22 * s, 0, -8) }
end
local function crouch(t, d) -- it sits over the ground and looks at you
	local s, h = sin(2 * pi * t / d), sin(6 * pi * t / d) * clamp(sin(2 * pi * t / d * 1.5) * 3 - 2, 0, 1)
	return P{ rootR = V(-58 + 2 * s, 0, 2 * s), rootP = V(0, -0.82 + 0.04 * s, 0.1), head = V(48 + 4 * s, 16 * h, 18 * h), ra = V(60 + 3 * s, 0, 14), la = V(60 - 3 * s, 0, -14), rl = V(86, 0, 14), ll = V(86, 0, -14) }
end

-- blows with claws. They land at 0.42 s (EnemyConfig AttackWindup)
local R0 = P{ rootR = V(-20, 0, 0), rootP = V(0, -0.1, 0), head = V(14, 0, 0), ra = V(45, 0, 6), la = V(45, 0, -6), rl = V(20, 0, 3), ll = V(12, 0, -3) }
local SLASH = { -- one arm, from far out, across the whole front
	{ 0.00, R0 },
	{ 0.28, P{ rootR = V(-4, -46, 8), rootP = V(0, 0, 0.2), head = V(8, 40, 0), ra = V(118, 0, 74), la = V(20, 0, -14), rl = V(-16, 0, 4), ll = V(22, 0, -4) } },
	{ 0.44, P{ rootR = V(-34, 52, -8), rootP = V(0, -0.28, -0.55), head = V(26, -44, 0), ra = V(84, 0, -38), la = V(-26, 0, -20), rl = V(30, 0, 4), ll = V(-14, 0, -4) }, true },
	{ 0.62, P{ rootR = V(-40, 60, -10), rootP = V(0, -0.34, -0.5), head = V(28, -46, 0), ra = V(40, 0, -48), la = V(-22, 0, -18), rl = V(34, 0, 4), ll = V(-10, 0, -4) } },
	{ 1.07, R0 },
}
local BACK = {} for i, k in ipairs(SLASH) do BACK[i] = { k[1], flip(k[2]), k[3] } end
local SLAM = { -- both arms up over the head and down
	{ 0.00, R0 },
	{ 0.30, P{ rootR = V(16, 0, 0), rootP = V(0, 0.08, 0.3), head = V(24, 0, 0), ra = V(182, 0, 16), la = V(182, 0, -16), rl = V(-12, 0, 3), ll = V(6, 0, -3) } },
	{ 0.43, P{ rootR = V(-52, 0, 0), rootP = V(0, -0.45, -0.6), head = V(36, 0, 0), ra = V(86, 0, -8), la = V(86, 0, 8), rl = V(40, 0, 3), ll = V(18, 0, -3) }, true },
	{ 0.66, P{ rootR = V(-58, 0, 0), rootP = V(0, -0.52, -0.55), head = V(40, 0, 0), ra = V(66, 0, -6), la = V(66, 0, 6), rl = V(44, 0, 3), ll = V(20, 0, -3) } },
	{ 1.07, R0 },
}
local Q0 = P{ rootR = V(-58, 0, 0), rootP = V(0, -0.7, 0), head = V(48, 0, 0), ra = V(60, 0, 12), la = V(60, 0, -12), rl = V(80, 0, 12), ll = V(80, 0, -12) }
local POUNCE = { -- from all fours: sinks, then jumps with both claws
	{ 0.00, Q0 },
	{ 0.28, P{ rootR = V(-40, 0, 0), rootP = V(0, -1.05, 0.5), head = V(44, 0, 0), ra = V(30, 0, 22), la = V(30, 0, -22), rl = V(104, 0, 14), ll = V(104, 0, -14) } },
	{ 0.43, P{ rootR = V(-30, 0, 0), rootP = V(0, 0.35, -1.3), head = V(30, 0, 0), ra = V(128, 0, -6), la = V(128, 0, 6), rl = V(-30, 0, 4), ll = V(-38, 0, -4) }, true },
	{ 0.64, P{ rootR = V(-62, 0, 0), rootP = V(0, -0.55, -0.8), head = V(50, 0, 0), ra = V(84, 0, 4), la = V(84, 0, -4), rl = V(58, 0, 8), ll = V(50, 0, -8) } },
	{ 1.07, Q0 },
}
-- up a wall, or up the others
local function climb(t, d)
	local s = sin(2 * pi * t / d)
	return P{ rootR = V(-10, 7 * s, 9 * s), rootP = V(0, 0.16 * abs(s), -0.25), head = V(34, -6 * s, -8 * s), ra = V(150 + 38 * s, 0, 12), la = V(150 - 38 * s, 0, -12), rl = V(38 - 40 * s, 0, 12), ll = V(38 + 40 * s, 0, -12) }
end
-- falls off a roof and does not care
local function tumble(t, d)
	local a = 2 * pi * t / d local s, c = sin(a), cos(a)
	return P{ rootR = V(-58 + 14 * s, 10 * c, 16 * c), head = V(30, 12 * s, 0), ra = V(120 + 50 * s, 0, 40), la = V(120 - 50 * c, 0, -40), rl = V(30 * s, 0, 14), ll = V(-34 * s, 0, -14) }
end
M.Clips = {
	{ name = "Claw Idle", duration = 2.6, loop = true, fn = clawIdle },
	{ name = "Claw Walk", duration = 1.0, loop = true, fps = 30, fn = clawWalk },
	{ name = "Claw Walk Back", duration = 1.0, loop = true, fps = 30, fn = function(t, d) return clawWalk(d - t, d) end },
	{ name = "Swarm Run", duration = 0.52, loop = true, fps = 30, fn = swarmRun },
	{ name = "Swarm Run 2", duration = 0.48, loop = true, fps = 30, fn = swarmRun2 },
	{ name = "Mukuro Gallop", duration = 0.5, loop = true, fps = 30, fn = gallop },
	{ name = "Mukuro Prowl", duration = 0.9, loop = true, fps = 30, fn = prowl },
	{ name = "Mukuro Crouch", duration = 3.0, loop = true, fn = crouch },
	{ name = "Claw Slash R", duration = 1.07, fps = 30, fn = function(t) return keyed(t, SLASH) end },
	{ name = "Claw Slash L", duration = 1.07, fps = 30, fn = function(t) return keyed(t, BACK) end },
	{ name = "Claw Slam", duration = 1.07, fps = 30, fn = function(t) return keyed(t, SLAM) end },
	{ name = "Mukuro Pounce", duration = 1.07, fps = 30, fn = function(t) return keyed(t, POUNCE) end },
	{ name = "Swarm Climb", duration = 0.6, loop = true, fps = 30, fn = climb },
	{ name = "Swarm Fall", duration = 0.7, loop = true, fps = 30, fn = tumble },
}
function M.BuildAll()
	local saves = (RS.ZombieWaveSystemV1:FindFirstChild("AnimSaves") or game:GetService("ServerStorage"):FindFirstChild("ZombieAnimSaves"))
	for _, c in ipairs(M.Clips) do
		local old = saves:FindFirstChild(c.name) if old then old:Destroy() end
		local k = AA.build({ name = c.name, duration = c.duration, loop = c.loop, fps = c.fps, fn = function(t, d) return c.fn(t, d) end, priority = c.loop and Enum.AnimationPriority.Movement or Enum.AnimationPriority.Action })
		k.Parent = saves
	end
	return #M.Clips
end
return M
