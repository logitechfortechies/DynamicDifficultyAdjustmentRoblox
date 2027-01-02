--!nocheck
-- AnomalyMotion (StarterPlayerScripts, Dec 25 2026): how the dead move, on top of their clips (EnemyTraits.gait). Every kind walks its own way:
-- arms that hang or feel ahead, a leg that drags, half sideways, in jerks like an old film; heads turn after you further than a neck should;
-- and with nobody around they go on doing what they did all their life. Only what you see: the server moves them.
local Players, RunService, RS = game:GetService("Players"), game:GetService("RunService"), game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local HG = RS:WaitForChild("HorrorGame")
local Traits = require(HG:WaitForChild("Modules"):WaitForChild("EnemyTraits"))
local RANGE, MOST = 135, 34
local AMP = 1.3 -- how much of it you see
local rad, sin, cos, clamp, noise = math.rad, math.sin, math.cos, math.clamp, math.noise
local CF, ANG, ID = CFrame.new, CFrame.Angles, CFrame.identity
local DOWN = { Ragdoll = true, Dead = true, GettingUp = true, Held = true, Climb = true, Stagger = true, Grab = true }
local all = {} -- model -> what it remembers

local function joint(model, name)
	for _, p in ipairs(model:GetChildren()) do
		if p:IsA("BasePart") then local j = p:FindFirstChild(name) if j and j:IsA("Motor6D") then return j end end
	end
end
local function add(m)
	if all[m] or not m:IsA("Model") then return end
	task.spawn(function()
		local hum = m:WaitForChild("Humanoid", 5) or m:FindFirstChildOfClass("Humanoid")
		if not hum or hum.RigType ~= Enum.HumanoidRigType.R6 or m:GetAttribute("Human") == true then return end
		task.wait(0.2)
		local J = { root = joint(m, "RootJoint"), neck = joint(m, "Neck"), ra = joint(m, "Right Shoulder"), la = joint(m, "Left Shoulder"), rl = joint(m, "Right Hip"), ll = joint(m, "Left Hip") }
		if not (J.root and J.neck and J.ra and J.la and J.rl and J.ll) or not m.Parent then return end
		local rec = { m = m, hum = hum, hrp = m:FindFirstChild("HumanoidRootPart"), torso = m:FindFirstChild("Torso"), J = J, T = Traits.of(m), seed = math.random() * 100, wrote = {}, base = {}, rot = {},
			yaw = 0, pitch = 0, snapAt = 0, phase = math.random() * 6, run = 0, pose = 0, tw = {}, twAt = os.clock() + math.random() * 4, holdAt = 0, held = {} }
		for k, j in pairs(J) do rec.rot[k] = j.C0.Rotation end
		all[m] = rec
	end)
end
local function watch(folder)
	for _, m in ipairs(folder:GetChildren()) do add(m) end
	folder.ChildAdded:Connect(add)
	folder.ChildRemoved:Connect(function(m) all[m] = nil end)
end
task.spawn(function()
	watch(workspace:WaitForChild("Enemies", 60) or workspace:WaitForChild("Enemies"))
end)

-- what somebody does when there is nobody to hunt: arms (raise forward, out to the side), torso and head, in degrees
local IDLE = {
	bow = function(t) local k = clamp(sin(t * 0.55) * 3 - 1.6, 0, 1) return { lean = 48 * k, head = 14 * k } end,
	sway = function(t) return { roll = sin(t * 0.8) * 7, headRoll = sin(t * 0.8 + 1) * 10 } end,
	work = function(t) local s = (t * 0.9) % 1 local k = s < 0.55 and s / 0.55 or (1 - s) / 0.45 return { ra = 40 + 62 * k, la = 36, lean = 14, head = 18 } end,
	chop = function(t) local s = (t * 1.5) % 1 local k = s < 0.6 and s / 0.6 or (1 - s) / 0.4 return { ra = 52 + 58 * k, la = 58, lean = 10, head = 26 } end,
	salute = function(t) local k = clamp(sin(t * 0.4) * 4 - 2.6, 0, 1) return { ra = 128 * k, raOut = 34 * k, lean = -4 * k } end,
	listen = function(t) local s = math.floor(t * 0.5) return { ra = 58, la = 58, headRoll = 34 * noise(s, 3.1) * 2, headYaw = 80 * noise(s, 7.7) * 2 } end,
	camera = function(t) local k = clamp(sin(t * 0.45) * 4 - 2.2, 0, 1) return { ra = 92 * k, la = 92 * k, raOut = -22 * k, laOut = -22 * k, head = 6 * k } end,
	smoke = function(t) local k = clamp(sin(t * 0.5) * 3 - 1.4, 0, 1) return { ra = 118 * k, raOut = -26 * k, lean = -5, head = -8 * k } end,
	stretch = function(t) local k = clamp(sin(t * 0.7) * 2, -1, 1) return { roll = 14 * k, ra = 150 * clamp(k, 0, 1), la = 150 * clamp(-k, 0, 1) } end,
}
-- what the server asks for (attribute Pose)
local POSE = {
	coil = { lean = 34, ra = -48, la = -48, rl = 38, ll = -12, head = -34, drop = -0.75, hard = true },
	leap = { lean = 42, ra = 152, la = 152, rl = -34, ll = -22, head = -40, hard = true },
	land = { lean = 46, ra = 30, la = 62, rl = 30, ll = -20, head = -20, drop = -0.6 },
	whistle = { ra = 124, raOut = -30, lean = -8, head = -10 },
	throw = { ra = 168, raOut = 12, la = 40, lean = -14, head = 6 },
	camera = { ra = 96, la = 96, raOut = -24, laOut = -24, lean = 6, head = 4, hard = true },
	kneel = { lean = 40, ra = 72, la = 72, rl = 62, ll = -28, head = 24, drop = -1.05, hard = true },
	brace = { lean = 30, ra = -36, la = -36, raOut = 20, laOut = 20, head = -28, drop = -0.4, hard = true },
	charge = { lean = 36, ra = 24, la = 24, raOut = 30, laOut = 30, head = -32 },
	dazed = { lean = 20, roll = 9, head = 30, ra = 6, la = 6 },
	heave = { ra = 150, la = 150, lean = 24, head = -10, hard = true },
}
local function target(pos) -- the nearest one who can be looked at
	local best, bd = nil, 62
	for _, p in ipairs(Players:GetPlayers()) do
		local h = p.Character and p.Character:FindFirstChild("Head")
		if h then local d = (h.Position - pos).Magnitude if d < bd then best, bd = h, d end end
	end
	return best, bd
end

local function set(rec, k, R, keep, shift) -- keep = share of what the clip does
	local j = rec.J[k]
	if not j.Enabled or not j.Parent then return end
	local cur = j.Transform
	local base = (rec.wrote[k] and cur == rec.wrote[k]) and rec.base[k] or cur
	rec.base[k] = base
	if keep and keep < 1 then base = ID:Lerp(base, keep) elseif keep and keep > 1 then base = CF(base.Position) * ID:Lerp(base.Rotation, math.min(keep, 1.4)) end
	local q = rec.rot[k]
	local out = q:Inverse() * R * q * base
	if shift then out = q:Inverse() * CF(shift) * q * out end
	j.Transform = out
	rec.wrote[k] = j.Transform
end

local list, sortAt = {}, 0
RunService.PreSimulation:Connect(function(dt)
	local now = os.clock()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local eye = cam.CFrame.Position
	if now > sortAt then -- the nearest ones on the screen
		sortAt = now + 0.35
		table.clear(list)
		for m, r in pairs(all) do
			if r.hrp and r.hrp.Parent and m.Parent then
				local d = (r.hrp.Position - eye).Magnitude
				if d < RANGE then r.d = d list[#list + 1] = r end
			end
		end
		table.sort(list, function(a, b) return a.d < b.d end)
		for i = #list, MOST + 1, -1 do list[i] = nil end
	end
	dt = math.min(dt, 1 / 20)
	for _, r in ipairs(list) do
		local m, T = r.m, r.T
		local g = T.gait
		local st = m:GetAttribute("AIState") or "Idle"
		if m.Parent and r.hrp.Parent and g and not DOWN[st] and r.hum.Health > 0 and not m:GetAttribute("PlayDead") then
			local _, on = cam:WorldToViewportPoint(r.hrp.Position)
			if on or r.d < 18 then
				-- turned to stone while you look
				if m:GetAttribute("Frozen") then
					for k, j in pairs(r.J) do
						if j.Enabled then
							local h = r.held[k]
							if not h then h = j.Transform r.held[k] = h end
							j.Transform = h
							r.wrote[k] = nil
						end
					end
					r.wasHeld = true
				else
					if r.wasHeld then table.clear(r.held) r.wasHeld = nil end
					local v = r.hrp.AssemblyLinearVelocity
					local spd = Vector3.new(v.X, 0, v.Z).Magnitude
					local walking = clamp(spd / 6, 0, 1)
					r.run += (clamp((spd - 9) / 6, 0, 1) - r.run) * math.min(1, dt * 5)
					r.phase += dt * (2.2 + spd * 0.62)
					local s = sin(r.phase)
					local P = POSE[m:GetAttribute("Pose") or ""]
					local quietly = (st == "Idle" or st == "Patrol") and spd < 0.8
					local I = quietly and T.idle and IDLE[T.idle] and IDLE[T.idle](now + r.seed) or nil
					r.pose += ((P or I) and (1 - r.pose) * math.min(1, dt * (P and 12 or 3)) or -r.pose * math.min(1, dt * 7))
					local X = P or I
					if X then r.X = X end
					X = r.X
					local k = X and r.pose or 0
					local function x(n) return X and (X[n] or 0) * k or 0 end
					local fight = st == "Attack"
					local free = fight and 0.25 or 1 -- a blow belongs to its clip

					-- jerks: a twitch now and then
					if now > r.twAt then
						r.twAt = now + (0.7 + math.random() * 5) / math.max(g.twitch or 0.5, 0.1)
						r.tw = { t = now, sec = 0.07 + math.random() * 0.13, head = (math.random() - 0.5) * 70, arm = (math.random() - 0.5) * 46, tor = (math.random() - 0.5) * 12 }
					end
					local tw = r.tw.t and now - r.tw.t < r.tw.sec and 1 or 0

					-- the head: after you
					local lock = g.lock or 0
					local want, wantP = 0, 0
					if lock > 0 and st ~= "Special" then
						local h, hd = target(r.hrp.Position)
						if h and (st ~= "Idle" and st ~= "Patrol" or hd < 34) then
							local tor = r.torso and r.torso.CFrame or r.hrp.CFrame
							local to = tor:PointToObjectSpace(h.Position) - Vector3.new(0, 1.5, 0)
							want = clamp(math.deg(math.atan2(-to.X, -to.Z)), -lock, lock)
							wantP = clamp(math.deg(math.atan2(to.Y, math.sqrt(to.X * to.X + to.Z * to.Z))), -45, 45)
						end
					end
					if now > r.snapAt then r.snapAt = now + 0.25 + math.random() * 1.5 r.fast = math.random() < 0.45 end -- slow, then all at once
					local f = math.min(1, dt * (r.fast and 20 or 3.2))
					r.yaw += (want - r.yaw) * f
					r.pitch += (wantP - r.pitch) * f

					local lean = AMP * ((g.lean or 0) * (0.4 + 0.6 * walking) + ((g.run or 0) - (g.lean or 0)) * r.run)
					local limp = g.limp and walking or 0
					local dip = g.limp == "R" and math.max(0, s) or g.limp == "L" and math.max(0, -s) or 0
					if g.crawl then lean, limp, dip = 0, 0, 0 end
					local torX = -(lean * free * (1 - k * 0.8) + x("lean")) + (tw * (r.tw.tor or 0))
					local torZ = AMP * (g.side or 0) * s * walking * free + limp * dip * (g.limp == "R" and -11 or 11) + x("roll")
					local drop = -limp * dip * 0.18 + x("drop")

					-- old film: the pose holds, then jumps
					local fps = (g.fps or 0) > 0 and not fight and not P and spd > 0.6 and g.fps or 0
					if fps > 0 and now < r.holdAt and r.film then
						for key, j in pairs(r.J) do if j.Enabled and r.film[key] then j.Transform = r.film[key] r.wrote[key] = j.Transform end end
					else
						if not g.crawl then
							set(r, "root", ANG(rad(torX), rad((g.yaw or 0) * walking * free), rad(torZ)), nil, drop ~= 0 and Vector3.new(0, drop, 0) or nil)
							-- the legs stay under it
							local back = -rad(torX) * 0.78
							set(r, "rl", ANG(back + rad(x("rl")), 0, -rad(torZ) * 0.7), (g.limp == "R" and 1 - 0.65 * limp or 1) * (P and P.hard and 1 - k or 1))
							set(r, "ll", ANG(back + rad(x("ll")), 0, -rad(torZ) * 0.7), (g.limp == "L" and 1 - 0.65 * limp or 1) * (P and P.hard and 1 - k or 1))
							local hang = rad(torX) * -0.5
							local armR = fight and 1 or (g.armR or 1)
							local armL = fight and 1 or (g.armL or 1)
							local still = P and P.hard and 1 - k or 1 - 0.7 * k
							local wob = noise(now * 1.7, r.seed) * 9 * free
							set(r, "ra", ANG(hang * (1 - armR) + rad(((g.upR or 0) + wob) * free * (1 - k) + x("ra") + tw * (r.tw.arm or 0)), 0, rad(x("raOut"))), armR * still)
							set(r, "la", ANG(hang * (1 - armL) + rad(((g.upL or 0) - wob) * free * (1 - k) + x("la") - tw * (r.tw.arm or 0) * 0.6), 0, -rad(x("laOut"))), armL * still)
						end
						local roll = AMP * (g.head or 0) * (0.6 + 0.4 * noise(now * 0.23, r.seed + 9)) * (1 - k * 0.5) + x("headRoll") + tw * (r.tw.head or 0) * 0.6
						set(r, "neck", ANG(0, rad(r.yaw + x("headYaw") + tw * (r.tw.head or 0)), 0) * ANG(rad(r.pitch * 0.8 - x("head")) + (g.crawl and 0 or -rad(torX) * 0.6), 0, rad(roll)), g.quad and 1 or 0.35) -- on all fours the clip lifts the head
						if fps > 0 then
							r.holdAt = now + 1 / fps * (0.7 + math.random() * 0.8)
							r.film = r.film or {}
							for key, j in pairs(r.J) do r.film[key] = j.Transform end
						end
					end
				end
			end
		end
	end
end)

-- the server wants to know when your hands are busy with a magazine
task.spawn(function()
	local re = HG:WaitForChild("Remotes"):WaitForChild("HandsBusy", 60)
	local was = false
	while re do
		task.wait(0.15)
		local on = _G.IS_RELOADING == true
		if on ~= was then was = on re:FireServer(on) end
	end
end)

-- (blocks 1) Jan 2 2027
