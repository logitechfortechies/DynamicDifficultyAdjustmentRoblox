--!nocheck
-- HandWork (LocalScript, StarterPlayerScripts, all places: keep identical) - Dec 23 2026
-- Everything you do with your hands is really done with your hands. You step up to the thing, look at it,
-- bend or squat to its height, and the hands do the job for the 1 to 2 seconds it takes:
--   search, unlock, pick up, press, pull a lever, pour fuel, turn a wrench, load, bring someone back,
--   dress a wound, use an injector, chew a herb, pray, point, go through your bag, work at a bench.
-- It only says WHERE each hand has to be (_G.BODY_WORK[character]); BodyMotion bends the arms, back and
-- knees to get there (R15 and R6). HandWorkServer passes it on, so everybody sees everybody work.
-- NEON: sounds are in SND below.
--
-- For other scripts:
--   _G.HandHeal(item, done)        dress a wound, done() when it is finished (never when interrupted)
--   _G.HandWork(kind, target, sec) any job from KIND at a part or a position
--   _G.HandWorkStop()
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local PPS = game:GetService("ProximityPromptService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local HG = RS:WaitForChild("HorrorGame")
local remote = HG:WaitForChild("Remotes"):WaitForChild("HandWork", 20)
local rnd = Random.new()
local rad, sin, cos, clamp = math.rad, math.sin, math.cos, math.clamp
local UP = Vector3.yAxis
local STUDIO = RunService:IsStudio()

local WORK = _G.BODY_WORK or setmetatable({}, { __mode = "k" })
_G.BODY_WORK = WORK

-- sounds: { ids, volume, seconds between two of them }   (Pro Sound Effects, Roblox's own licensed library)
local SND = {
	rummage = { { 9113241598, 9113241463, 9113242237, 9113242188, 9113241615, 9113242688 }, 0.55, 0.34 },
	tools   = { { 9120189603, 9120190040 }, 0.4, 0.55 },
	cloth   = { { 9113824230, 9113823418, 9113823745, 9113822732 }, 0.35, 0.5 },
	zip     = { { 9113260699 }, 0.35 },
	key     = { { 9116171586, 9116176337 }, 0.5 },
	bandage = { { 9113836270, 9113836182, 9113828248 }, 0.4, 0.55 },
	lever   = { { 9125626478 }, 0.7 },
	press   = { { 9119717523, 9119717529 }, 0.5 },
	clap    = { { 9114763105 }, 0.45 },
	pour    = { { 9117865590 }, 0.6 },
	wrench  = { { 9118046636 }, 0.5, 0.75 },
	take    = { { 9113823745, 9113241463 }, 0.4 },
	press2  = { { 9113824230 }, 0.4, 0.55 },
}
local function sound(name, at, char)
	local s = SND[name]
	if not s or not at then return end
	local a = Instance.new("Attachment")
	a.WorldPosition = Vector3.zero
	a.Parent = workspace.Terrain
	a.WorldPosition = at
	local x = Instance.new("Sound")
	x.SoundId = "rbxassetid://" .. s[1][rnd:NextInteger(1, #s[1])]
	x.Volume = s[2]
	x.PlaybackSpeed = rnd:NextNumber(0.93, 1.07)
	x.RollOffMinDistance, x.RollOffMaxDistance = 6, 55
	x.Parent = a
	x:Play()
	Debris:AddItem(a, 6)
end

---------------------------------------------------------------------------- the jobs
-- c = { cf (root), pos, to (flat, toward the job), side, T (the spot), t, k (0..1), dur, free (which hand is free) }
-- o = what BodyMotion reads: r, l (where each hand goes), look, lean, drop, twist
local function posture(c, o, extra)
	local h = c.T.Y - c.pos.Y -- over (+) or under (-) your belt
	local far = clamp((Vector3.new(c.T.X - c.pos.X, 0, c.T.Z - c.pos.Z)).Magnitude - 1.3, 0, 2)
	o.drop = clamp((h + 0.55) * 0.72, -1.45, 0) + (extra and extra.drop or 0)
	o.lean = clamp(rad(5) - h * rad(11) + far * rad(9), rad(2), rad(40)) + (extra and extra.lean or 0)
end
local function one(c, o, p) if c.free == "L" then o.l = p else o.r = p end end

local KIND = {}
KIND.search = { hold = 1.3, both = true, lock = true, loop = "rummage", start = "zip", f = function(c, o)
	local s = c.t * 6.4
	o.r = c.T + c.side * (0.4 + 0.24 * sin(s)) + UP * (0.05 + 0.14 * sin(s * 1.7)) + c.to * (0.15 + 0.2 * sin(s * 0.9 + 1))
	o.l = c.T - c.side * (0.4 + 0.24 * sin(s + 2.4)) + UP * (0.05 + 0.14 * sin(s * 1.5 + 1)) + c.to * (0.15 + 0.2 * sin(s * 0.8))
	o.look = c.T + c.side * 0.25 * sin(c.t * 3)
	posture(c, o)
	o.twist = rad(5) * sin(s * 0.5)
end }
KIND.unlock = { hold = 1.1, lock = true, start = "key", f = function(c, o)
	local turn = clamp((c.k - 0.45) / 0.3, 0, 1)
	one(c, o, c.T - c.to * 0.08 + c.side * 0.05 * cos(turn * 3) + UP * 0.06 * sin(turn * 3 + c.t * 14 * (1 - turn) * 0.5))
	o.look = c.T
	posture(c, o)
end }
KIND.press = { hold = 0.5, quick = 0.55, stop = "press", stopAt = 0.6, f = function(c, o)
	local push = c.k > 0.55 and 0.12 or -0.28 + 0.2 * c.k
	one(c, o, c.T + c.to * push)
	o.look = c.T
	posture(c, o)
	o.lean *= 0.6
end }
KIND.lever = { hold = 1.2, both = true, lock = true, stop = "lever", stopAt = 0.75, f = function(c, o)
	local pull = clamp((c.k - 0.35) / 0.45, 0, 1)
	pull = pull * pull * (3 - 2 * pull)
	local y = 0.45 - 0.95 * pull
	o.r = c.T + UP * y + c.side * 0.16
	o.l = c.T + UP * (y - 0.1) - c.side * 0.16
	o.look = c.T
	posture(c, o, { lean = rad(10) * pull, drop = -0.35 * pull })
end }
KIND.revive = { hold = 2, both = true, lock = true, loop = "press2", f = function(c, o)
	local y = 0.1 + 0.2 * math.max(0, cos(c.t * 11.5))
	o.r = c.T + UP * y
	o.l = c.T + UP * (y + 0.16) + c.side * 0.05
	o.look = c.T
	o.drop, o.lean = -1.42, rad(34) + rad(5) * (0.3 - y)
end }
local function tipped(c, m, k) -- the can you carried: lifted, tipped into the filler neck, emptied
	local up = clamp(k / 0.22, 0, 1)
	up = up * up * (3 - 2 * up)
	local tip = clamp((k - 0.18) / 0.25, 0, 1) - clamp((k - 0.9) / 0.1, 0, 1) * 0.4
	local at = c.T - c.to * (1.15 - 0.2 * tip) + UP * (0.1 + 0.55 * up + 0.02 * sin(c.t * 11) * tip)
	return CFrame.fromMatrix(at, c.to, UP) * CFrame.Angles(0, 0, -rad(82) * tip - rad(4) * sin(c.t * 7) * tip)
end
KIND.pour = { hold = 1.6, both = true, lock = true, start = "pour", cargo = true, f = function(c, o)
	local m = c.job.prop
	if m then
		o.prop = tipped(c, m, c.k)
		local _, size = m:GetBoundingBox()
		o.r = (o.prop * CFrame.new(-0.05, size.Y * 0.42, 0)).Position
		o.l = (o.prop * CFrame.new(-size.X * 0.3, -size.Y * 0.44, 0)).Position
		o.look = c.T
		posture(c, o)
		o.lean *= 0.5
		o.twist = rad(6)
		return
	end
	o.r = c.T + UP * (0.75 + 0.03 * sin(c.t * 9)) - c.to * 0.35 + c.side * 0.1
	o.l = c.T + UP * 0.42 - c.to * 0.6 - c.side * 0.25
	o.look = c.T
	posture(c, o)
	o.lean *= 0.7
	o.twist = rad(8)
end }
KIND.wrench = { hold = 1.6, both = true, lock = true, loop = "wrench", cargo = true, f = function(c, o)
	if c.job.prop then -- the tool box stands open beside you
		local _, size = c.job.prop:GetBoundingBox()
		local set = clamp(c.k / 0.18, 0, 1)
		local down = c.pos + c.to * 0.95 - c.side * 1.35 - UP * (2.92 - size.Y * 0.5)
		o.prop = CFrame.fromMatrix((c.pos + c.to * 1.2 - UP * 0.45):Lerp(down, set * set * (3 - 2 * set)), c.side, UP)
	end
	local a = sin(c.t * 7.5)
	o.r = c.T + UP * (0.28 * a) + c.side * 0.42 - c.to * 0.06
	o.l = c.T - c.side * 0.26 - UP * 0.1
	o.look = c.T
	posture(c, o)
	o.twist = rad(6) * a
end }
KIND.mount = { hold = 1.8, both = true, lock = true, loop = "wrench", cargo = true, f = function(c, o)
	-- a plate: held against the side with one hand, bolted with the other
	local a = sin(c.t * 7.5)
	local set = clamp(c.k / 0.25, 0, 1)
	set = set * set * (3 - 2 * set)
	local at = (c.pos + c.to * 1.1 - UP * 0.35):Lerp(c.T - c.to * 0.12 + UP * 0.1, set)
	if c.job.prop then o.prop = CFrame.fromMatrix(at, c.side, UP) end
	o.l = at - c.side * 0.95 - UP * 0.35 - c.to * 0.08
	o.r = set < 1 and at + c.side * 0.95 - UP * 0.35 - c.to * 0.08 or at + c.side * 0.62 + UP * (0.45 + 0.16 * a) - c.to * 0.18
	o.look = at
	posture(c, o)
	o.lean *= 0.7
	o.twist = rad(5) * a * set
end }
KIND.load = { hold = 0.9, both = true, lock = true, start = "take", cargo = true, f = function(c, o)
	local g = clamp(c.k * 1.4, 0, 1)
	g = g * g * (3 - 2 * g)
	local chest = c.pos + c.to * 1.1 + UP * 0.2
	local p = chest:Lerp(c.T + UP * 0.2, g)
	local wide = 0.5
	if c.job.prop then
		local _, size = c.job.prop:GetBoundingBox()
		o.prop = CFrame.fromMatrix(p + c.to * size.Z * 0.3, c.side, UP)
		wide = size.X * 0.5 - 0.03
	end
	o.r, o.l = p + c.side * wide, p - c.side * wide
	o.look = p
	posture(c, o)
	o.lean *= g
end }
KIND.take = { hold = 0.5, quick = 0.62, take = 0.2, f = function(c, o)
	if c.t < 0.24 then
		one(c, o, c.T + UP * 0.06)
		o.look = c.T
		posture(c, o)
	else
		-- into the bag on the hip
		local s = c.free == "L" and -1 or 1
		one(c, o, c.cf * Vector3.new(0.82 * s, -0.55, 0.28))
		o.look = c.T:Lerp(c.pos + c.to * 6 + UP * 1.5, clamp((c.t - 0.24) * 4, 0, 1))
		o.lean, o.drop = rad(4), 0
	end
	o.fast = true
end }
KIND.heal = { hold = 1.4, both = true, heal = true, loop = "bandage", f = function(c, o)
	-- the left forearm comes up in front, the right hand winds the dressing round it
	local fore = c.cf * Vector3.new(-0.15, 0.32, -1.2)
	local a = c.t * 8.5
	o.l = fore + c.cf.RightVector * 0.15
	o.r = fore + c.cf.RightVector * (0.02 + 0.1 * c.k) + UP * 0.3 * sin(a) + c.cf.LookVector * 0.26 * cos(a)
	o.look = fore
	o.lean, o.drop = rad(7), -0.12
end }
KIND.inject = { hold = 1.2, heal = true, start = "cloth", stop = "press", stopAt = 0.42, f = function(c, o)
	local see = c.cf * Vector3.new(0.35, 0.65, -1.15)
	local arm = c.cf * Vector3.new(-1.15, 0.45, -0.42)
	local out = c.cf * Vector3.new(0.1, 0.2, -1.1)
	o.r = c.k < 0.3 and see or (c.k < 0.85 and arm or out)
	o.l = c.cf * Vector3.new(-1.0, -0.15, -0.95)
	o.look = c.k < 0.3 and see or arm
	o.lean, o.drop = rad(5), -0.05
	o.twist = c.k > 0.3 and c.k < 0.85 and rad(9) or 0
end }
KIND.eat = { hold = 1.3, heal = true, loop = "cloth", f = function(c, o)
	local mouth = c.head and c.head.CFrame * Vector3.new(0.14, -0.34, -c.head.Size.Z * 0.5 - 0.3) or c.cf * Vector3.new(0.16, 1.1, -1)
	o.r = c.k > 0.2 and mouth + c.cf.LookVector * (0.12 + 0.16 * sin(c.t * 9)) or c.cf * Vector3.new(0.4, 0.4, -1.1)
	o.l = c.cf * Vector3.new(-0.55, 0.05, -0.9)
	o.look = c.k > 0.25 and (c.pos + c.cf.LookVector * 8 + UP * 1.2) or o.r
	o.lean, o.drop = rad(3), 0
end }
KIND.glass = { open = true, both = true, hide = true, item = true, f = function(c, o)
	-- both hands hold the glasses to the eyes
	local h = c.head and c.head.CFrame or c.cf * CFrame.new(0, 1.5, 0)
	local look = c.job.own and workspace.CurrentCamera.CFrame.LookVector or c.cf.LookVector
	local up = clamp(c.t / 0.25, 0, 1)
	local at = h.Position + look * ((c.head and c.head.Size.Z or 1.1) * 0.5 + 0.38) - UP * (0.02 + 1.1 * (1 - up))
	o.item = CFrame.lookAt(at, at + look)
	o.r, o.l = o.item * Vector3.new(0.45, -0.14, 0.08), o.item * Vector3.new(-0.45, -0.14, 0.08)
	o.look = at + look * 20
	o.lean, o.drop = rad(3), 0
end }
KIND.treat = { hold = 1.5, both = true, item = true, loop = "bandage", f = function(c, o)
	-- a dressing wound round somebody else
	local a = c.t * 8.5
	o.l = c.T - c.side * 0.42 - c.to * 0.45
	o.r = c.T + c.side * (0.30 + 0.12 * cos(a)) - c.to * 0.5 + UP * 0.32 * sin(a)
	o.look = c.T
	posture(c, o)
	o.lean *= 0.7
end }
KIND.setdown = { quick = 0.95, both = true, hide = true, item = true, start = "take", f = function(c, o)
	-- from the chest down to the ground, then the hands come back empty
	local g = clamp(c.t / 0.55, 0, 1)
	g = g * g * (3 - 2 * g)
	local p = (c.pos + c.to * 1.15 + UP * 0.25):Lerp(c.T + UP * 0.35, g)
	if c.t < 0.6 then o.item = CFrame.fromMatrix(p, c.side, UP) end
	local w = 0.55
	o.r, o.l = p + c.side * w, p - c.side * w
	o.look = p
	o.drop, o.lean = -1.35 * g, rad(30) * g
end }
KIND.hammer = { hold = 1.4, both = true, item = true, loop = "wrench", f = function(c, o)
	local s = c.t * 9
	local lift = math.max(0, sin(s))
	o.r = c.T - c.to * (0.30 + 0.35 * lift) + UP * (0.15 + 0.75 * lift) + c.side * 0.25
	o.l = c.T - c.side * 0.42 - c.to * 0.12 - UP * 0.1
	o.look = c.T
	posture(c, o)
	o.twist = rad(6) * lift
end }
KIND.pray = { hold = 1.4, quick = 1.5, both = true, lock = true, f = function(c, o)
	-- a bow, two claps, a bow: how it is done at a shrine
	local t = c.t
	local bow = (t < 0.42 and sin(t / 0.42 * math.pi)) or (t > 1.0 and sin(clamp((t - 1.0) / 0.5, 0, 1) * math.pi)) or 0
	local gap = 0.02
	for _, at in ipairs({ 0.62, 0.86 }) do
		local d = math.abs(t - at)
		if d < 0.12 then gap = math.max(gap, 0.36 * d / 0.12 * (t < at and 1 or 0.6)) end
		if t >= at and c.job["clap" .. at] == nil then
			c.job["clap" .. at] = true
			sound("clap", c.pos + c.to)
		end
	end
	local m = c.cf * Vector3.new(0, 0.45, -0.98)
	o.r, o.l = m + c.cf.RightVector * (gap * 0.5 + 0.06), m - c.cf.RightVector * (gap * 0.5 + 0.06)
	o.look = bow > 0.2 and (c.pos + c.to * 5 - UP * 1.6) or c.T
	o.lean, o.drop = rad(3) + rad(30) * bow, 0
	o.fast = true
end }
KIND.point = { quick = 0.9, f = function(c, o)
	local dir = (c.T - (c.pos + UP * 0.8)).Unit
	one(c, o, c.pos + UP * 0.85 + dir * 2.4 + c.side * 0.35 * (c.free == "L" and -1 or 1))
	o.look = c.T
	o.lean, o.drop = rad(2), 0
	o.fast = true
end }
-- (Dec 26 2026) a thing from the wheel (ItemHands): out of the pouch on the hip, held in front of you, back into the pouch
local WIDE = { AmmoBox = true, Medkit = true } -- these take both hands
local function smooth(x) x = clamp(x, 0, 1) return x * x * (3 - 2 * x) end
local function carried(c, o, out)
	local pouch = c.cf * Vector3.new(0.95, -0.55, 0.35)
	local root = c.job.char:FindFirstChild("HumanoidRootPart")
	local v = root and math.min((root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude / 13, 1.4) or 0
	local bob = UP * (0.02 * sin(c.t * 1.7) + 0.05 * v * sin(c.t * 9)) + c.cf.RightVector * 0.03 * v * sin(c.t * 4.5)
	if WIDE[c.job.item or ""] and c.job.held then
		local at = pouch:Lerp(c.cf * Vector3.new(0.05, -0.3, -1.45), out) + bob
		local _, size = c.job.held:GetBoundingBox()
		o.item = CFrame.fromMatrix(at, c.cf.RightVector, UP)
		o.r = at + c.cf.RightVector * (size.X * 0.5 - 0.02) - UP * size.Y * 0.2
		if out > 0.35 then o.l = at - c.cf.RightVector * (size.X * 0.5 - 0.02) - UP * size.Y * 0.2 end
	else
		o.r = pouch:Lerp(c.cf * Vector3.new(0.62, 0.02, -1.35), out) + bob
	end
	o.lean, o.drop = rad(2), 0
end
KIND.hold = { open = true, both = true, item = true, late = 0.18, start = "cloth", f = function(c, o) carried(c, o, smooth((c.t - 0.16) / 0.24)) end }
KIND.putback = { quick = 0.28, both = true, item = true, gone = 0.2, start = "cloth", f = function(c, o) carried(c, o, 1 - smooth(c.t / 0.2)) end }
KIND.wind = { open = true, both = true, item = true, f = function(c, o)
	-- the arm goes back for a throw, the other one points where it will go
	local k = smooth(c.t / 0.24)
	local look = c.job.own and workspace.CurrentCamera.CFrame.LookVector or c.cf.LookVector
	o.r = (c.cf * Vector3.new(0.62, 0.02, -1.35)):Lerp(c.cf * Vector3.new(1.15, 1.25, 0.85), k)
	o.l = c.pos + UP * 0.7 - c.cf.RightVector * 0.35 + look * (1.2 + 0.7 * k)
	o.look = c.pos + UP * 1.5 + look * 20
	o.lean, o.drop, o.twist = -rad(5) * k, -0.15 * k, -rad(16) * k
end }
KIND.radio = { quick = 1.5, both = true, item = true, late = 0.12, start = "take", stop = "press", stopAt = 0.22, f = function(c, o)
	-- the handset at your mouth
	local head = c.head and c.head.CFrame or c.cf * CFrame.new(0, 1.5, 0)
	local k = smooth(c.t / 0.25) * (1 - smooth((c.t - c.dur + 0.2) / 0.2))
	o.r = (c.cf * Vector3.new(0.9, -0.4, -0.2)):Lerp(head * Vector3.new(0.52, -0.6, -0.85), k)
	o.look = c.pos + c.cf.LookVector * 9 + UP * 1.1
	o.lean, o.drop = rad(3), 0
end }
KIND.rally = { quick = 0.9, both = true, f = function(c, o)
	o.r = c.cf * Vector3.new(0.95, 1.75 + 0.25 * sin(c.t * 11), -0.45)
	o.lean, o.drop = -rad(3), 0
	o.fast = true
end }
KIND.talk = { quick = 0.7, f = function(c, o)
	o.look = c.T + UP * 1.4
	o.lean, o.drop = rad(2), 0
end }
-- open-ended ones (they last as long as the screen is open)
KIND.bag = { open = true, start = "zip", loop = "cloth", every = 1.6, f = function(c, o)
	local pouch = c.cf * Vector3.new(-0.95, -0.5, -0.32)
	local s = c.t * 2.6
	o.l = pouch + c.cf.LookVector * 0.12 * sin(s) + UP * 0.08 * sin(s * 1.7)
	if c.free ~= "L" then o.r = pouch + c.cf.RightVector * (0.5 + 0.12 * sin(s + 1)) + c.cf.LookVector * 0.25 + UP * (0.18 + 0.1 * sin(s * 1.3)) end
	o.look = pouch + c.cf.LookVector * 1.1 - c.cf.RightVector * 0.1 - UP * 0.3
	o.lean, o.drop, o.twist = rad(7), -0.1, rad(7)
end }
KIND.bench = { open = true, both = true, loop = "wrench", every = 1.9, f = function(c, o)
	local s = c.t * 2.2
	o.r = c.T + c.side * (0.32 + 0.12 * sin(s)) + UP * (0.12 + 0.12 * math.max(0, sin(s * 2.1)))
	o.l = c.T - c.side * (0.34 + 0.05 * sin(s * 0.7)) + UP * 0.1
	o.look = c.T
	posture(c, o)
end }
KIND.browse = { open = true, f = function(c, o)
	local s = c.t * 0.9
	local reach = math.max(0, sin(s)) -- now and then a finger on the glass
	one(c, o, (c.pos + c.to * 1.2 - UP * 0.1 + c.side * 0.4):Lerp(c.T + c.side * 0.35 * sin(s * 0.63) + UP * 0.3 * cos(s * 0.41), reach))
	o.look = c.T + UP * 0.4 * sin(s * 0.5)
	o.lean, o.drop = rad(4), 0
end }

KIND.carry = { open = true, both = true, f = function(c, o)
	-- a can, a crate, a plate: against the belly, one hand under each side
	local m = c.job.model
	if not m or not m.Parent then return end
	local box, size = m:GetBoundingBox()
	local right = c.cf.RightVector
	local w = math.abs(box.RightVector:Dot(right)) * size.X + math.abs(box.LookVector:Dot(right)) * size.Z
	local low = -UP * math.min(size.Y * 0.22, 0.6)
	if w > 2.5 then -- a long one lies across both forearms
		w, low = 2.1, -UP * size.Y * 0.42
	end
	o.r = box.Position + right * (w * 0.5 - 0.04) + low
	o.l = box.Position - right * (w * 0.5 - 0.04) + low
	o.lean, o.drop = -rad(4), -0.06
end }

KIND.roll = { open = true, both = true, cargo = true, f = function(c, o)
	-- a truck wheel: nobody carries that. It stands on its tread, both hands on top, and it turns as you walk
	local m = c.job.prop
	if not m then return end
	local _, size = m:GetBoundingBox()
	local r = size.Y * 0.5
	local look, right = c.cf.LookVector, c.cf.RightVector
	local root = c.job.char:FindFirstChild("HumanoidRootPart")
	local v = root and root.AssemblyLinearVelocity:Dot(look) or 0
	local dt = c.t - (c.job.rt or c.t)
	c.job.rt = c.t
	c.job.spin = (c.job.spin or 0) + v / r * dt
	local at = c.pos + look * (r + 0.55) - UP * (2.95 - r)
	o.prop = CFrame.fromMatrix(at, right, UP) * CFrame.Angles(-c.job.spin, 0, 0)
	local walk = 0.12 * sin(c.job.spin * 2)
	o.r = at + UP * r * 0.9 - look * (r * 0.38 - walk) + right * 0.42
	o.l = at + UP * r * 0.9 - look * (r * 0.38 + walk) - right * 0.42
	o.look = at + look * 4
	o.lean, o.drop = rad(17), -0.2
end }
KIND.fit = { hold = 1.6, both = true, lock = true, loop = "wrench", cargo = true, f = function(c, o)
	-- a piece of the truck: brought up to its place, held there with one hand, bolted with the other
	local m, t = c.job.prop, c.job.target
	local at = typeof(t) == "Instance" and t:IsA("Attachment") and t.WorldCFrame or CFrame.fromMatrix(c.T, c.side, UP)
	local g = clamp(c.k / 0.4, 0, 1)
	g = g * g * (3 - 2 * g)
	local half, deep = 1, 0.2
	if m then
		c.job.p0 = c.job.p0 or m:GetPivot()
		o.prop = c.job.p0:Lerp(at, g)
		local box, size = m:GetBoundingBox()
		half = math.min((math.abs(box.RightVector:Dot(c.side)) * size.X + math.abs(box.LookVector:Dot(c.side)) * size.Z) * 0.5, 1)
		deep = (math.abs(box.RightVector:Dot(c.to)) * size.X + math.abs(box.LookVector:Dot(c.to)) * size.Z) * 0.5
	end
	local p = o.prop and o.prop.Position or c.T
	local face = p - c.to * deep
	o.l = face - c.side * half - UP * 0.25
	if g < 1 then
		o.r = face + c.side * half - UP * 0.25
	else
		local a = sin(c.t * 7.5) * 0.9
		o.r = face + (c.side * cos(a) + UP * sin(a)) * 0.5 - c.to * 0.08
	end
	o.look = p
	posture(c, o)
	o.lean *= 0.7
	o.twist = rad(4) * sin(c.t * 7.5) * g
end }

-- (Jan 1 2027) the Carl Gustaf: down from the shoulder across the chest, the back swings open, the empty case slides out, a new shell from the
-- pouch goes in, the back shuts, up again. The gun you hold is hidden for that time; a copy of it is moved, so the parts can come apart
local TUBE, BACK = Vector3.new(0, 0.6, 1.45), Vector3.zAxis -- where the tube ends behind the Handle, and which way is out
local function smooth(k, a, b) k = clamp((k - a) / (b - a), 0, 1) return k * k * (3 - 2 * k) end
local function tubeOf(char)
	for _, m in ipairs(char:GetChildren()) do
		if m:IsA("Model") and m:FindFirstChild("AtHinge") and m:FindFirstChild("Handle") and m:GetAttribute("Stowed") ~= true then return m end
	end
end
local function apart(job, gun) -- the copy, in three pieces: the gun, its back, the shell
	local home = gun.Handle
	local box = Instance.new("Model")
	box.Name = "HandTube"
	local list = {}
	for _, d in ipairs(gun:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local p = d:Clone()
			for _, x in ipairs(p:GetDescendants()) do if x:IsA("JointInstance") or x:IsA("WeldConstraint") or x:IsA("Constraint") or x:IsA("LuaSourceContainer") then x:Destroy() end end
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.LocalTransparencyModifier = true, false, false, false, 0
			p.Parent = box
			list[#list + 1] = { p, home.CFrame:ToObjectSpace(d.CFrame), d.Name, d }
		end
	end
	box.Parent = workspace.CurrentCamera
	local hinge = home.CFrame:PointToObjectSpace(gun.AtHinge.Position)
	job.tube = { gun = gun, home = home, box = box, list = list, hinge = hinge, rest = home.CFrame }
	job.clean = function()
		box:Destroy()
		for _, e in ipairs(list) do if e[4].Parent then e[4].LocalTransparencyModifier = 0 end end
	end
	return job.tube
end
KIND.shell84 = { hold = 4.2, f = function(c, o)
	local job, k = c.job, c.k
	local q = job.tube
	if not q then
		local gun = tubeOf(c.job.char)
		if not gun then return end
		q = apart(job, gun)
	end
	if not q.gun.Parent or (job.own and c.t > 0.25 and _G.IS_RELOADING ~= true) then job.over = 0 return end
	-- from the shoulder to the chest and back: muzzle to the right, the open end in front of the left shoulder
	local across = c.cf * CFrame.new(1.02, -0.12, -1.72) * CFrame.Angles(0, rad(-74), 0) * CFrame.Angles(rad(-7), 0, rad(-6))
	local down = smooth(k, 0, 0.13) - smooth(k, 0.87, 1)
	local H = q.home.CFrame:Lerp(across, down)
	local open = smooth(k, 0.17, 0.27) - smooth(k, 0.74, 0.83)
	local hinge = CFrame.new(q.hinge)
	local swing = hinge * CFrame.Angles(0, rad(-104) * open, 0) * hinge:Inverse()
	-- the shell: the empty one slides out and falls, the new one comes out of the pouch and is pushed home
	local pouch = c.cf * CFrame.new(-1.15, -1.0, 0.35)
	local out = smooth(k, 0.26, 0.33)
	local take, line, push = smooth(k, 0.36, 0.42), smooth(k, 0.42, 0.56), smooth(k, 0.57, 0.71)
	local shellZ = 2.62 - (2.62 - 0.30) * push
	local shell
	if k < 0.33 then shell = H * CFrame.new(0, 0.6, 0.30 + 1.5 * out)
	else
		local inHand = pouch * CFrame.Angles(rad(70), 0, 0)
		shell = inHand:Lerp(H * CFrame.new(0, 0.6, shellZ), line)
	end
	local parts, cfs = {}, {}
	for _, e in ipairs(q.list) do
		local cf = e[3] == "Shell" and shell or e[3] == "Break" and H * swing * e[2] or H * e[2]
		parts[#parts + 1], cfs[#cfs + 1] = e[1], cf
		if e[3] == "Shell" then e[1].LocalTransparencyModifier = (k > 0.33 and k < 0.385) and 1 or 0 end
		if e[4].Parent then e[4].LocalTransparencyModifier = 1 end
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	if k > 0.33 and not q.dropped then -- the empty case
		q.dropped = true
		for _, e in ipairs(q.list) do
			if e[3] == "Shell" then
				local p = e[1]:Clone()
				p.LocalTransparencyModifier, p.Anchored, p.CanCollide, p.CFrame = 0, false, true, H * CFrame.new(0, 0.6, 1.85)
				p.Parent = workspace:FindFirstChild("DestructionFX") or workspace.CurrentCamera
				p.AssemblyLinearVelocity, p.AssemblyAngularVelocity = H:VectorToWorldSpace(BACK) * 5 + UP * 1.5, Vector3.new(2, 1, 3)
				Debris:AddItem(p, 7)
			end
		end
	end
	-- the hands: the right one stays on the grip, the left one does the work
	o.r = H * Vector3.new(0.02, -0.12, 0.1)
	local latch = H * swing * Vector3.new(-0.1, 1.02, 1.9)
	local fore = H * Vector3.new(0, 0.05, -1.0)
	if k < 0.10 then o.l = fore
	elseif k < 0.30 then o.l = latch
	elseif k < 0.40 then o.l = pouch.Position
	elseif k < 0.58 then o.l = shell * Vector3.new(-0.1, -0.16, 0.25)
	elseif k < 0.735 then o.l = shell * Vector3.new(0, 0, 0.92)
	elseif k < 0.86 then o.l = latch
	else o.l = fore end
	o.look = H * (TUBE + BACK * 0.3)
	o.lean, o.drop, o.twist = rad(7) * down, -0.1 * down, rad(-6) * down
	o.fast = true
	for _, s in ipairs({ { 0.16, "lever" }, { 0.38, "cloth" }, { 0.69, "press" }, { 0.81, "lever" } }) do
		if k >= s[1] and not q[s[1]] then q[s[1]] = true sound(s[2], H * TUBE, c.job.char) end
	end
end }

-- (Jan 2 2027) the RPG-7: the tube goes under the right arm with the muzzle up in front of you, the left hand pulls a rocket off the back, puts its
-- tail into the muzzle and pushes it home; a turn, and up again
local function rocketGun(char)
	for _, m in ipairs(char:GetChildren()) do
		if m:IsA("Model") and m:GetAttribute("GunKit") == "RPG7" and m:FindFirstChild("Handle") and m:FindFirstChild("Shell") and m:GetAttribute("Stowed") ~= true then return m end
	end
end
KIND.rocket7 = { hold = 4.2, f = function(c, o)
	local job, k = c.job, c.k
	local q = job.tube
	if not q then
		local gun = rocketGun(c.job.char)
		if not gun then return end
		local box, list, home = Instance.new("Model"), {}, gun.Handle
		box.Name = "HandTube"
		for _, d in ipairs(gun:GetDescendants()) do
			if d:IsA("BasePart") and (d.Transparency < 1 or d.Name == "Shell") then
				local p = d:Clone()
				for _, x in ipairs(p:GetDescendants()) do if not x:IsA("SurfaceAppearance") then x:Destroy() end end
				p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.LocalTransparencyModifier = true, false, false, false, 0
				if d.Name == "Shell" then p.Transparency = 0 end
				p.Parent = box
				list[#list + 1] = { p, home.CFrame:ToObjectSpace(d.CFrame), d.Name, d }
			end
		end
		box.Parent = workspace.CurrentCamera
		q = { gun = gun, home = home, box = box, list = list }
		for _, e in ipairs(list) do if e[3] == "Shell" then q.rest = e[2] end end
		job.tube = q
		job.clean = function()
			box:Destroy()
			for _, e in ipairs(list) do if e[4].Parent then e[4].LocalTransparencyModifier = 0 end end
		end
	end
	if not q.gun.Parent or (job.own and c.t > 0.25 and _G.IS_RELOADING ~= true) then job.over = 0 return end
	local under = c.cf * CFrame.new(0.62, -0.50, 0.30) * CFrame.Angles(0, rad(30), 0) * CFrame.Angles(rad(22), 0, rad(4))
	local down = smooth(k, 0, 0.14) - smooth(k, 0.86, 1)
	local H = q.home.CFrame:Lerp(under, down)
	local line, push = smooth(k, 0.33, 0.55), smooth(k, 0.57, 0.74)
	local far = 1.55 * (1 - push)
	local back = c.cf * CFrame.new(-0.85, 0.65, 0.85) * CFrame.Angles(rad(78), 0, 0) * q.rest.Rotation
	local front = H * CFrame.new(0, 0, -far) * q.rest * CFrame.Angles(0, 0, rad(40) * (1 - smooth(k, 0.75, 0.80)))
	local rocket = back:Lerp(front, line)
	local parts, cfs = {}, {}
	for _, e in ipairs(q.list) do
		parts[#parts + 1], cfs[#cfs + 1] = e[1], e[3] == "Shell" and rocket or H * e[2]
		if e[3] == "Shell" then
			e[1].LocalTransparencyModifier = k < 0.27 and 1 or 0
			if k > 0.74 and c.job.char:GetAttribute("RocketOut") then c.job.char:SetAttribute("RocketOut", nil) end
		end
		if e[4].Parent then e[4].LocalTransparencyModifier = 1 end
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	o.r = H * Vector3.new(0.02, -0.12, 0.1)
	local fore = H * Vector3.new(0, 0.30, -0.9)
	local held = (H * CFrame.new(0, 0, -far)) * Vector3.new(-0.06, q.rest.Y - 0.16, q.rest.Z + 0.45)
	local behind = back.Position
	if k < 0.12 then o.l = fore
	elseif k < 0.33 then o.l = behind
	elseif k < 0.82 then o.l = behind:Lerp(held, line)
	else o.l = fore end
	o.look = H * Vector3.new(0, 0.4, -1.8)
	o.lean, o.drop, o.twist = rad(6) * down, -0.08 * down, rad(5) * down
	o.fast = true
	for _, s in ipairs({ { 0.13, "cloth" }, { 0.28, "cloth" }, { 0.72, "press" }, { 0.79, "lever" } }) do
		if k >= s[1] and not q[s[1]] then q[s[1]] = true sound(s[2], H * Vector3.new(0, 0.4, -1.4), c.job.char) end
	end
end }

-- (Jan 2 2027) the 40 mm launcher under a rifle: the left hand takes a round out of the pouch, brings it in front of the tube and pushes it in
KIND.round40 = { hold = 1.35, f = function(c, o)
	local job, k = c.job, c.k
	local q = job.round
	if not q then
		local gun, seat
		for _, m in ipairs(job.char:GetChildren()) do
			local r = m:IsA("Model") and m:GetAttribute("Stowed") ~= true and m:FindFirstChild("Handle") and (m:FindFirstChild("Round") or m:FindFirstChild("GPL"))
			if r then gun, seat = m, r break end
		end
		local vf = game:GetService("ReplicatedStorage").HorrorGame:FindFirstChild("Vehicles")
		local src = vf and vf:FindFirstChild("TLN_VOG25")
		if not gun or not src then job.over = 0 return end
		local p = src:Clone()
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.LocalTransparencyModifier = true, false, false, false, 1
		p.Parent = workspace.CurrentCamera
		q = { gun = gun, seat = seat, own = seat.Name == "Round" and seat or nil, p = p, turn = src:GetAttribute("Turn") or CFrame.identity }
		job.round = q
		job.clean = function()
			p:Destroy()
			if q.own and q.own.Parent then q.own.LocalTransparencyModifier = 0 end
		end
	end
	if not q.gun.Parent or not q.seat.Parent then job.over = 0 return end
	local h = q.gun.Handle.CFrame
	local fwd = h.LookVector
	local tip = q.gun:FindFirstChild("AttTip")
	local home = q.own and q.own.CFrame or CFrame.new((tip and tip.Position or q.seat.Position) - fwd * 0.34) * h.Rotation * q.turn
	local pouch = c.cf * CFrame.new(-0.85, -0.90, -0.20)
	local cf = (pouch * CFrame.Angles(rad(55), 0, 0) * q.turn):Lerp(home + fwd * 0.85, smooth(k, 0.32, 0.60)):Lerp(home, smooth(k, 0.63, 0.78))
	q.p.CFrame = cf
	q.p.LocalTransparencyModifier = (k < 0.27 or k > 0.80) and 1 or 0
	if q.own then q.own.LocalTransparencyModifier = k < 0.80 and 1 or 0 end
	local fg = q.gun:FindFirstChild("Foregrip") or q.gun:FindFirstChild("Handguard")
	local rest = fg and fg.Position or h * Vector3.new(0, 0, -1)
	if k < 0.28 then o.l = rest:Lerp(pouch.Position, smooth(k, 0, 0.24))
	elseif k < 0.82 then o.l = cf.Position + fwd * 0.14
	else o.l = (home.Position + fwd * 0.3):Lerp(rest, smooth(k, 0.82, 1)) end
	o.fast = true
	for _, s in ipairs({ { 0.24, "cloth" }, { 0.76, "press" } }) do
		if k >= s[1] and not q[s[1]] then q[s[1]] = true sound(s[2], cf.Position, job.char) end
	end
end }

---------------------------------------------------------------------------- which job a prompt is
local SKIP = { HarvestPrompt = true, EnterPrompt = true, SeatPrompt = true, DriverPrompt = true, GunnerPrompt = true, BoardPrompt = true, VehiclePrompt = true, DrivePrompt = true }
local WORDS = { -- first match wins (on the action text, lower case)
	{ "harvest", false }, { "get on", false }, { "get in", false }, { "drive", false }, { "board", false }, { "gunner", false }, { "ride", false }, { "climb", false }, { "sit", false },
	{ "revive", "revive" }, { "unlock", "unlock" }, { "search", "search" }, { "loot", "search" }, { "scaveng", "search" }, { "open", "press" },
	{ "pick up", "take" }, { "take", "take" }, { "grab", "take" }, { "refuel", "pour" }, { "fuel", "pour" }, { "siphon", "pour" }, { "repair", "wrench" }, { "fix", "wrench" },
	{ "load", "load" }, { "store", "load" }, { "power", "lever" }, { "generator", "lever" }, { "ring", "lever" }, { "pull", "lever" }, { "raise", "lever" }, { "barricade", "wrench" },
	{ "purify", "pray" }, { "offering", "pray" }, { "pray", "pray" }, { "awaken", "pray" }, { "talk", "talk" }, { "trade", "talk" }, { "buy", "talk" }, { "ask", "talk" },
}
local function kindOf(prompt)
	local own = prompt:GetAttribute("HandWork")
	if own == false or SKIP[prompt.Name] then return nil end
	if type(own) == "string" and KIND[own] then return own end
	local s = string.lower(prompt.ActionText)
	for _, w in ipairs(WORDS) do if s:find("%f[%a]" .. w[1]) then return w[2] or nil end end
	return "press"
end
local function partOf(prompt)
	local p = prompt.Parent
	if not p then return nil end
	if p:IsA("Attachment") then return p end
	if p:IsA("BasePart") then return p end
	if p:IsA("Model") then return p.PrimaryPart or p:FindFirstChildWhichIsA("BasePart", true) end
	return nil
end
-- the spot on the thing that is nearest to your chest
local function spotOn(part, kind, from)
	if part:IsA("Attachment") then return part.WorldPosition end
	if kind == "take" or kind == "talk" then return part.Position end
	if kind == "revive" then
		local ch = part.Parent
		local t = ch and (ch:FindFirstChild("UpperTorso") or ch:FindFirstChild("Torso"))
		return (t or part).Position + UP * 0.35
	end
	local ok, p = pcall(function() return part:GetClosestPointOnSurface(from) end)
	return ok and p or part.Position
end

---------------------------------------------------------------------------- running jobs
local jobs = {} -- character -> job
local function rig(char)
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if root and hum and hum.Health > 0 then return root, hum end
end
local function handOf(char, key)
	return key == "L" and (char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm")) or (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm"))
end

local cargoFolder
local function cargoOf(char)
	cargoFolder = cargoFolder or workspace:FindFirstChild("HighwayCargo")
	local p = cargoFolder and Players:GetPlayerFromCharacter(char)
	if not p then return nil end
	for _, m in ipairs(cargoFolder:GetChildren()) do if m:GetAttribute("CarriedBy") == p.UserId then return m end end
end
local function takeProp(job, m) -- what you carry moves with the job: a copy in the hands, the welded one out of sight
	local c
	pcall(function() c = m:Clone() end)
	if not c then return end
	for _, d in ipairs(c:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("ProximityPrompt") or d:IsA("Sound") or d:IsA("Constraint") or d:IsA("JointInstance") or d:IsA("WeldConstraint") then d:Destroy()
		elseif d:IsA("BasePart") then d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false end
	end
	c.Name = "HandCargo"
	c.Parent = workspace.CurrentCamera
	job.prop, job.real = c, {}
	for _, d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") then d.LocalTransparencyModifier = 1 table.insert(job.real, d) end end
end
local function dropItem(job)
	if job.prop then
		job.prop:Destroy()
		job.prop = nil
		for _, d in ipairs(job.real) do d.LocalTransparencyModifier = 0 end
	end
	if job.held then job.held:Destroy() job.held = nil end
	if job.clean then pcall(job.clean) job.clean = nil end
end
local function finish(job)
	if job.dead then return end
	job.dead = true
	if jobs[job.char] == job then jobs[job.char] = nil end
	if WORK[job.char] == job.o then WORK[job.char] = nil end
	dropItem(job)
	if job.own then
		if job.locked then _G.HAND_LOCK, _G.HAND_STEP = nil, nil end
		if job.faced then _G.FACE_YAW = nil end
		_G.IS_WORKING = nil
		_G.HAND_SLOW = nil
		if job.hid and _G.ShowEquippedWeapon and player:GetAttribute("SpellChannel") == nil then
			pcall(_G.ShowEquippedWeapon)
			sound("cloth", job.char:GetPivot().Position)
		end
		if job.told and remote then remote:FireServer("stop") end
	end
end

local function begin(char, kind, target, dur, opts)
	local K = KIND[kind]
	local root = rig(char)
	if not K or not root then return nil end
	if jobs[char] then finish(jobs[char]) end
	opts = opts or {}
	local job = { char = char, kind = kind, K = K, target = target, t0 = os.clock(), dur = math.max(dur or K.hold or K.quick or 1, 0.15), o = {}, nextSnd = 0, own = opts.own, free = opts.free or "R", item = opts.item }
	local from = root.Position + UP * 0.3
	if typeof(target) == "Vector3" then
		job.T = target
	elseif typeof(target) == "Instance" then
		job.T = spotOn(target, kind, from)
		if target:IsA("BasePart") then job.rel = target.CFrame:PointToObjectSpace(job.T) end
	else
		job.T = from + root.CFrame.LookVector * 1.4
		job.selfish = true
	end
	jobs[char] = job
	WORK[char] = job.o
	if K.cargo then
		local m = cargoOf(char)
		if m then takeProp(job, m) end
	end
	if K.start then sound(K.start, job.T, char) end
	return job
end

local function equipped()
	return _G.EQUIPPED_WEAPON_SLOT ~= nil
end
local function beginOwn(kind, target, dur, opts)
	local char = player.Character
	local root = rig(char)
	local K = KIND[kind]
	if not root or not K then return nil end
	if char:GetAttribute("Downed") == true or player:GetAttribute("IsGrabbed") == true or _G.HEAT_ACTION or _G.IS_VAULTING or player:GetAttribute("Boarded") == true or _G.HARVESTING then return nil end
	opts = opts or {}
	opts.own = true
	-- one-handed jobs are done with the hand that isn't on the gun
	opts.free = (equipped() and not K.both and not K.heal) and "L" or "R"
	local job = begin(char, kind, target, dur, opts)
	if not job then return nil end
	if (K.both or K.heal) and (not K.open or K.hide) and equipped() then
		if _G.CancelWeaponActions then pcall(_G.CancelWeaponActions) end
		if _G.HideEquippedWeapon and not _G.HANDS_FULL then pcall(_G.HideEquippedWeapon) job.hid = true end
	end
	if K.both or K.heal then _G.IS_WORKING = true end
	if K.heal then _G.HAND_SLOW = 0.6 end
	if not job.selfish then
		local d = (job.T - root.Position) * Vector3.new(1, 0, 1)
		if d.Magnitude > 0.3 and (K.lock or not (_G.IS_SPRINTING == true)) then
			_G.FACE_YAW = math.atan2(-d.X, -d.Z)
			job.faced = true
		end
	end
	if K.lock then
		_G.HAND_LOCK = true
		job.locked = true
	end
	if remote and not opts.quiet then
		local at = job.T
		if job.selfish then at = nil end
		remote:FireServer("start", kind, at, job.dur, opts.item)
		job.told = true
	end
	return job
end

-- the thing itself in the hand
local function hold(job, src, key)
	if job.held or not src then return end
	local c
	pcall(function()
		local a = src.Archivable
		src.Archivable = true
		c = src:Clone()
		src.Archivable = a
	end)
	if not c then return end
	if c:IsA("BasePart") then local m = Instance.new("Model") c.Parent = m m.PrimaryPart = c c = m end
	for _, d in ipairs(c:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("ProximityPrompt") or d:IsA("Sound") or d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("BillboardGui")
			or d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("WeldConstraint") or d:IsA("Highlight") or d:IsA("Beam") then d:Destroy()
		elseif d:IsA("BasePart") then d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.Massless = true, false, false, false, true end
	end
	if not c:FindFirstChildWhichIsA("BasePart", true) then c:Destroy() return end
	if job.item == "GreenHerb" then -- the leaves, not the pot
		for _, d in ipairs(c:GetDescendants()) do if d:IsA("BasePart") and d.Name ~= "Plant" then d:Destroy() end end
	end
	local size = c:GetExtentsSize()
	local big = math.max(size.X, size.Y, size.Z)
	local limit = ({ GreenHerb = 0.7, Grenade = 0.62, FieldRadio = 1.25, Ration = 0.85 })[job.item or ""] or job.K.heal and 1.1 or 1.9
	if big > limit then pcall(function() c:ScaleTo(c:GetScale() * limit / big) end) end
	c.Name = "HandItem"
	c.Parent = workspace:FindFirstChild("SpellFx") or workspace.CurrentCamera
	job.held, job.heldKey = c, key
end

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	for char, job in pairs(jobs) do
		local root = rig(char)
		if not root or not char.Parent then
			finish(job)
			continue
		end
		if typeof(job.target) == "Instance" then
			if job.target.Parent == nil then
				job.target = nil -- gone (somebody took it): the hands finish where it was
			elseif job.rel then
				job.T = job.target.CFrame * job.rel
			elseif job.target:IsA("Attachment") then
				job.T = job.target.WorldPosition
			end
		end
		local t = now - job.t0
		local cf = root.CFrame
		do -- what you do with your own hands happens where your chest is
			local low = char == player.Character and _G.STANCE or tonumber(char:GetAttribute("Stance")) or 0
			job.low = (job.low or low) + (low - (job.low or low)) * 0.12
			if job.selfish or not job.target then cf *= CFrame.new(0, -0.95 * math.min(job.low, 1) - 1.75 * math.max(job.low - 1, 0), -1.0 * math.max(job.low - 1, 0)) end
		end
		if job.selfish then job.T = cf * Vector3.new(0, 0.3, -1.4) end
		local flat = (job.T - cf.Position) * Vector3.new(1, 0, 1)
		local to = flat.Magnitude > 0.2 and flat.Unit or cf.LookVector
		-- step up to it first
		if job.own and job.locked then
			local far = flat.Magnitude
			if far > 1.75 and t < 0.75 and not job.there then
				_G.HAND_STEP = to
				job.t1 = now
			else
				_G.HAND_STEP = nil
				job.there = true
			end
			_G.FACE_YAW = math.atan2(-to.X, -to.Z)
		end
		local tw = t
		local k = clamp(t / job.dur, 0, 1)
		if STUDIO and workspace:GetAttribute("QA_Hand") then k = workspace:GetAttribute("QA_Hand") job.t0 = now - math.min(t, job.dur * 0.5) end
		local o = job.o
		o.r, o.l, o.look, o.twist, o.fast, o.prop, o.item = nil, nil, nil, 0, nil, nil, nil
		local c = { cf = cf, pos = cf.Position, to = to, side = to:Cross(UP), T = job.T, t = tw, k = k, dur = job.dur, free = job.free, job = job, head = char:FindFirstChild("Head") }
		job.K.f(c, o)
		if o.prop and job.prop then job.prop:PivotTo(o.prop) end
		-- a hand is no longer than an arm: too far away it only stretches out that way
		for _, key in ipairs({ "r", "l" }) do
			if o[key] then
				local sh = cf * Vector3.new(key == "r" and 1 or -1, 0.75 + (o.drop or 0) * 0.8, 0)
				local d = o[key] - sh
				if d.Magnitude > 3 then o[key] = sh + d.Unit * 3 end
			end
		end
		local K = job.K
		if K.loop and now >= job.nextSnd and (K.open or t < job.dur) then
			job.nextSnd = now + (K.every or SND[K.loop][3] or 0.5) * rnd:NextNumber(0.85, 1.2)
			sound(K.loop, job.T, char)
		end
		if K.stop and not job.stopped and k >= (K.stopAt or 1) then job.stopped = true sound(K.stop, job.T, char) end
		if K.take and t >= K.take and not job.took then
			job.took = true
			if job.src then hold(job, job.src, job.free) end
			sound("take", job.T, char)
		end
		if job.held then
			local h = handOf(char, job.heldKey or "R")
			if K.late and t < K.late or K.gone and t > K.gone then -- still in the pouch
				job.held:PivotTo(CFrame.new(0, -900, 0))
			elseif K.item and o.item then
				job.held:PivotTo(o.item)
			elseif K.hide then
				dropItem(job)
			elseif h then
				local grip = h.CFrame * CFrame.new(0, -(h.Name:find("Arm") and 1 or h.Size.Y * 0.5 + 0.12), -0.08) * CFrame.Angles(rad(-80), 0, 0)
				local box = job.held:GetBoundingBox() -- (one value: the call also returns the size)
				job.held:PivotTo(grip * job.held:GetPivot():ToObjectSpace(box):Inverse())
			end
			if job.src and t > 0.46 then dropItem(job) job.src = nil end
		end
		if not K.open and (job.over and now >= job.over or t > job.dur + (job.waiting and 6 or 0.12)) then
			local done = job.done
			finish(job)
			if done then task.spawn(done) end
		end
	end
end)

---------------------------------------------------------------------------- prompts
local shownPrompts = {}
local function setHold(p)
	if not p.Parent or p.HoldDuration <= 0 or p:GetAttribute("HandWork") == false then return end
	local k = kindOf(p)
	local h = k and KIND[k].hold
	if h and math.abs(p.HoldDuration - h) > 0.01 and p.HoldDuration < 2.6 then p.HoldDuration = h end
	if k == "revive" and p.HoldDuration > KIND.revive.hold then p.HoldDuration = KIND.revive.hold end
end
PPS.PromptShown:Connect(function(p)
	setHold(p)
	if shownPrompts[p] then return end
	shownPrompts[p] = { p:GetPropertyChangedSignal("ActionText"):Connect(function() task.defer(setHold, p) end),
		p:GetPropertyChangedSignal("HoldDuration"):Connect(function() task.defer(setHold, p) end) }
end)
PPS.PromptHidden:Connect(function(p)
	for _, c in ipairs(shownPrompts[p] or {}) do c:Disconnect() end
	shownPrompts[p] = nil
end)

local promptJob, lastDesk = nil, nil
local function mine(who) return who == nil or who == player end
PPS.PromptButtonHoldBegan:Connect(function(p, who)
	if not mine(who) then return end
	local kind, part = kindOf(p), partOf(p)
	if not kind or not part then return end
	local job = beginOwn(kind, part, p.HoldDuration)
	if job then job.waiting, promptJob = true, { p, job } end
end)
PPS.PromptButtonHoldEnded:Connect(function(p, who)
	if not mine(who) or not promptJob or promptJob[1] ~= p then return end
	local job = promptJob[2]
	-- let go early: the hands come back at once; finished: they stay a moment
	if os.clock() - job.t0 < job.dur - 0.05 then finish(job) else job.over = os.clock() + 0.16 end
	promptJob = nil
end)
local DESK = { ShopPrompt = "browse", GunsmithPrompt = "bench", CraftPrompt = "bench", StashPrompt = "bag" }
PPS.PromptTriggered:Connect(function(p, who)
	if not mine(who) then return end
	local kind, part = kindOf(p), partOf(p)
	if not kind or not part then return end
	if DESK[p.Name] then lastDesk = { DESK[p.Name], part, os.clock() } end
	if p.HoldDuration > 0 then
		if promptJob and promptJob[1] == p then promptJob[2].over = os.clock() + 0.18 end
		return
	end
	local job = beginOwn(kind, part, KIND[kind].quick)
	if job and kind == "take" then
		local m = part:FindFirstAncestorWhichIsA("Model")
		local items = workspace:FindFirstChild("Items")
		if m and items and m:IsDescendantOf(items) then
			-- it is ours the moment the hand closes on it; until then it lies there
			local c
			pcall(function() c = m:Clone() end)
			if c then
				for _, d in ipairs(c:GetDescendants()) do
					if d:IsA("ProximityPrompt") or d:IsA("Sound") or d:IsA("LuaSourceContainer") or d:IsA("Light") or d:IsA("Highlight") then d:Destroy()
					elseif d:IsA("BasePart") then d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false end
				end
				local cf = m:GetPivot()
				local ghost = c:Clone()
				ghost.Name = "Taken"
				ghost.Parent = workspace.CurrentCamera
				ghost:PivotTo(cf)
				Debris:AddItem(ghost, 0.22)
				job.src = c
				Debris:AddItem(c, 3)
			end
		end
	end
end)

---------------------------------------------------------------------------- healing
local HEAL_KIND = { HealthInjector = "inject", GreenHerb = "eat", Ration = "eat" }
local healing
_G.HandHeal = function(item, done)
	if healing and not healing.dead then return false end
	local id = item and item.id or ""
	local job = beginOwn(HEAL_KIND[id] or "heal", nil, item and item.sec, { item = id })
	if not job then return false end
	healing = job
	local f = HG:FindFirstChild("InspectModels")
	hold(job, f and f:FindFirstChild(id), "R")
	job.done = done
	return true
end
local function stopHealing()
	if healing and not healing.dead then healing.done = nil finish(healing) end
	healing = nil
end
-- a shot, a blow, a run or a hand round your throat stops it; nothing is used up
UIS.InputBegan:Connect(function(i, gp)
	if gp or not healing or healing.dead then return end
	if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.MouseButton2 or i.KeyCode == Enum.KeyCode.LeftShift or i.KeyCode == Enum.KeyCode.Space then stopHealing() end
end)
local function calledOff()
	if player:GetAttribute("IsGrabbed") == true or (player.Character and player.Character:GetAttribute("Downed") == true) or _G.HEAT_ACTION or _G.IS_VAULTING or player:GetAttribute("Boarded") == true then
		stopHealing()
		local j = player.Character and jobs[player.Character]
		if j then j.done = nil finish(j) end
	end
end

---------------------------------------------------------------------------- screens: what the body does while you read
local openJob
task.spawn(function()
	while true do
		task.wait(0.1)
		calledOff()
		local char = player.Character
		local want, target
		if char and (_G.INVENTORY_OPEN == true or _G.OVERLAY_OPEN == true or _G.FIELD_MENU_OPEN == true) and _G.MENU_OPEN ~= true then
			if _G.OVERLAY_OPEN == true and lastDesk and lastDesk[2].Parent and (lastDesk[2].Position - char:GetPivot().Position).Magnitude < 12 then
				want, target = lastDesk[1], lastDesk[2]
			elseif _G.OVERLAY_OPEN ~= true then
				want = "bag"
			end
		end
		if not want and lastDesk and os.clock() - lastDesk[3] > 1.5 then lastDesk = nil end
		if openJob and (openJob.dead or openJob.kind ~= want) then
			if not openJob.dead then finish(openJob) end
			openJob = nil
		end
		if want and not openJob and not jobs[char] then openJob = beginOwn(want, target) end
	end
end)

---------------------------------------------------------------------------- carrying something from the road (HighwayCargo): both hands, for everybody
task.spawn(function()
	local cargo = workspace:FindFirstChild("HighwayCargo") or workspace:WaitForChild("HighwayCargo", 30)
	if not cargo then return end
	local mineHid = false
	-- the truck only offers what fits what is in your hands
	local USE = {
		GasCan = { "Pour it in", "pour" }, SpiritFuelCan = { "Pour it in", "pour" }, RepairKit = { "Fix the truck", "wrench" },
		ArmorPlate = { "Bolt it on", "mount" }, TurretAmmoBox = { "Load the roof gun", "load" },
	}
	local off, nextSweep, wasFull = {}, 0, nil
	local function sweep(m)
		local typ = m and m:GetAttribute("CargoType") or ""
		local use, piece = USE[typ], typ:match("^Part_(.+)")
		local need = workspace:GetAttribute("Truck_Need") ~= nil
		local function unbuilt(pr) -- nobody gets into a truck without wheels. A tank is whole
			if not need or pr.Name ~= "VehiclePrompt" then return false end
			local ch = pr.Parent and pr.Parent.Parent
			local v = ch and ch.Parent
			return v ~= nil and v:GetAttribute("Spawn") == "ConvoyHMV"
		end
		for pr in pairs(off) do
			if not pr.Parent then off[pr] = nil
			elseif not m and not unbuilt(pr) then pr.Enabled = true off[pr] = nil end
		end
		local veh = workspace:FindFirstChild("Vehicles")
		for _, f in ipairs({ veh or cargo, cargo }) do
			for _, pr in ipairs(f:GetDescendants()) do
				if pr:IsA("ProximityPrompt") then
					if pr.Name == "FuelApplyPrompt" then
						pr.Enabled = use ~= nil
						if use then
							pr.ActionText = use[1]
							pr:SetAttribute("HandWork", use[2])
						end
					elseif pr.Name == "FitPart" then
						pr.Enabled = piece ~= nil and pr:GetAttribute("Part") == piece
					elseif pr.Name == "WeldCargoPrompt" then
						pr.Enabled = m ~= nil and piece == nil
						pr:SetAttribute("HandWork", "load")
					elseif (m or unbuilt(pr)) and pr.Enabled and (pr.Name == "VehiclePrompt" or pr.Name == "CargoPrompt") then
						pr.Enabled = false
						off[pr] = true
					end
				end
			end
		end
	end
	while true do
		task.wait(0.15)
		local busyWith = {}
		for _, m in ipairs(cargo:GetChildren()) do
			local id = m:GetAttribute("CarriedBy")
			local p = id and Players:GetPlayerByUserId(id)
			local char = p and p.Character
			if char and rig(char) then
				busyWith[char] = m
				if not jobs[char] then
					local job = begin(char, KIND[m:GetAttribute("CarryKind") or ""] and m:GetAttribute("CarryKind") or "carry", nil, nil, { free = "R" })
					if job then job.model, job.hauling = m, true end
				end
			end
		end
		for char, job in pairs(jobs) do
			if job.hauling and busyWith[char] ~= job.model then finish(job) end
		end
		-- your own hands are full: the gun is on your back, you walk, and the fire button puts the thing down
		local full = player.Character ~= nil and busyWith[player.Character] ~= nil
		if full ~= wasFull or os.clock() > nextSweep then
			wasFull, nextSweep = full, os.clock() + 1.2
			sweep(full and busyWith[player.Character] or nil)
		end
		if full then
			_G.HANDS_FULL, _G.IS_WORKING, _G.HAND_SLOW = true, true, busyWith[player.Character]:GetAttribute("CarrySlow") or 0.9
			if not mineHid and equipped() and _G.HideEquippedWeapon then
				if _G.CancelWeaponActions then pcall(_G.CancelWeaponActions) end
				pcall(_G.HideEquippedWeapon)
				mineHid = true
			end
		elseif _G.HANDS_FULL then
			_G.HANDS_FULL, _G.IS_WORKING, _G.HAND_SLOW = nil, nil, nil
			if mineHid and _G.ShowEquippedWeapon then pcall(_G.ShowEquippedWeapon) end
			mineHid = false
		end
	end
end)
UIS.InputBegan:Connect(function(i, gp)
	if gp or not _G.HANDS_FULL or i.UserInputType ~= Enum.UserInputType.MouseButton1 or _G.INVENTORY_OPEN or _G.OVERLAY_OPEN or _G.MENU_OPEN then return end
	local drop = HG.Remotes:FindFirstChild("ConvoyDropCargo")
	if drop then drop:FireServer() end
end)

---------------------------------------------------------------------------- for other scripts, and for everybody else's hands
_G.HandWork = function(kind, target, sec, opts)
	local job = beginOwn(kind, target, sec, opts)
	if job and job.K.item and job.item then
		local f = HG:FindFirstChild("InspectModels")
		hold(job, f and f:FindFirstChild(job.item), "R")
	end
	return job
end
_G.HandWorkStop = function()
	local j = player.Character and jobs[player.Character]
	if j then j.done = nil finish(j) end
end
player.CharacterRemoving:Connect(function(char)
	if jobs[char] then finish(jobs[char]) end
	_G.HAND_LOCK, _G.HAND_STEP, _G.HAND_SLOW, _G.IS_WORKING = nil, nil, nil, nil
end)

if remote then
	remote.OnClientEvent:Connect(function(model, what, kind, pos, dur, item)
		if typeof(model) ~= "Instance" or not model:IsA("Model") or model == player.Character then return end
		if what == "stop" then
			if jobs[model] then finish(jobs[model]) end
			return
		end
		local K = KIND[kind]
		if not K then return end
		local job = begin(model, kind, pos, dur, { item = item, free = (model:FindFirstChildWhichIsA("Model") and not K.both and not K.heal) and "L" or "R" })
		if job and (K.heal or K.item) and type(item) == "string" then
			local f = HG:FindFirstChild("InspectModels")
			hold(job, f and f:FindFirstChild(item), "R")
		end
		if job and K.open then job.waiting = true end
	end)
end

-- (tools 1) Dec 25 2026

-- (gear 1) Dec 26 2026

-- (stance 1) Dec 26 2026

-- (door 1) Dec 26 2026

-- (shell 1) Jan 1 2027

-- (guns 5) Jan 2 2027

-- (guns 5b) Jan 2 2027

-- (ak12m 1) Jan 2 2027
