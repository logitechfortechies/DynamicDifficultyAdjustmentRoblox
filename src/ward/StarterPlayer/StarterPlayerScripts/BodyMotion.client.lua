--!nocheck
-- BodyMotion (LocalScript, StarterPlayerScripts, all places: keep identical) - Dec 23 2026
-- The weight of a body, added on top of whatever clip is playing, for every player and ally near the
-- camera (R6 and R15):
--   * leans into a start, back into a stop, and over into a turn (the harder, the further)
--   * the hips drop and spring back after a landing or a planted foot
--   * the chest breathes, faster and deeper after a long run
--   * your own head turns toward what you look at
--   * R15: real feet. Each foot finds the ground under it (stairs, kerbs, slopes, rubble), the hips
--     follow the lower one and the knees bend to make up the difference
--   * the gun: chest, head and arms follow where the crosshair points (_G.AIM_PITCH / AIM_ARMS from
--     BodyIKController, _G.REMOTE_AIM from RemoteWeaponPose), and recoil, weight and cover move the arms
--     and shoulders with the gun in them (_G.GUN_POSE from WeaponJuice). Both arms turn about the line
--     through the shoulders, so the hands never come off the gun.
--   * (Dec 26 2026) crouched and lying down: the clips of StanceClient lay the hips and the legs, here the chest comes up, the
--     gun points ahead again with both hands on it, the body follows the ground, and empty hands pull you along
--   * the hands at work (_G.BODY_WORK[character] from HandWork): each hand goes where the job needs it,
--     the elbows, the back, the knees and the eyes follow
-- It only writes joint.Transform after the Animator has posed the rig (PreSimulation), so it works on
-- Motor6D and on the new AnimationConstraint joints alike, sends nothing and changes no clip.
-- Switch a rig off with the character attribute NoBodyMotion = true.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local RANGE = 120          -- studs from the camera for the leaning
local FEET_RANGE = 48      -- ...and for the feet
local MAX_RIGS = 14
local FEET_RIGS = 6
local FOLDERS = { "Allies", "NPCs", "LobbyNPCs" } -- (enemies have their own weight: EnemyBrain)

local rad, clamp, exp, sin = math.rad, math.clamp, math.exp, math.sin

-- joints -----------------------------------------------------------------------
local function frame0(j) return j:IsA("Motor6D") and j.C0 or j.Attachment0.CFrame end
local function frame1(j) return j:IsA("Motor6D") and j.C1 or j.Attachment1.CFrame end
local function joint(part, name)
	local j = part and part:FindFirstChild(name)
	if not j then return nil end
	if j:IsA("Motor6D") then return j end
	if j:IsA("AnimationConstraint") and j.Attachment0 and j.Attachment1 then return j end
	return nil
end

local function buildLeg(char, side)
	local ul, ll, ft = char:FindFirstChild(side .. "UpperLeg"), char:FindFirstChild(side .. "LowerLeg"), char:FindFirstChild(side .. "Foot")
	local hip, knee, ankle = joint(ul, side .. "Hip"), joint(ll, side .. "Knee"), joint(ft, side .. "Ankle")
	if not (hip and knee and ankle) then return nil end
	local ue = frame1(hip):Inverse() * frame0(knee)
	return { hip = hip, knee = knee, ankle = ankle, u = ue.Position, E = ue.Rotation,
		l = (frame1(knee):Inverse() * frame0(ankle)).Position, off = 0, nx = 0, nz = 0, foot = ft }
end

local function buildArm(char, side)
	local ua, la, hd = char:FindFirstChild(side .. "UpperArm"), char:FindFirstChild(side .. "LowerArm"), char:FindFirstChild(side .. "Hand")
	local sh, el, wr = joint(ua, side .. "Shoulder"), joint(la, side .. "Elbow"), joint(hd, side .. "Wrist")
	if not (sh and el and wr) then return nil end
	local ue = frame1(sh):Inverse() * frame0(el)
	return { sh = sh, el = el, wr = wr, u = ue.Position, E = ue.Rotation, hand = hd,
		l = (frame1(el):Inverse() * frame0(wr) * frame1(wr):Inverse() * CFrame.new(0, -hd.Size.Y * 0.3, 0)).Position,
		pole = Vector3.new(side == "Right" and 0.62 or -0.62, -0.74, 0.26).Unit }
end

local function build(char)
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not (hum and hrp and animator) then return nil end
	local st = { char = char, hum = hum, hrp = hrp, animator = animator, ply = Players:GetPlayerFromCharacter(char),
		hold = 0, lean = 0, std = CFrame.identity, slope = 0, rise = 0, gr = { w = 0, R = 0, L = 0 },
		v = Vector3.zero, ax = 0, az = 0, pitch = 0, pitchV = 0, roll = 0, rollV = 0, dip = 0, dipV = 0,
		breathT = math.random() * 6, effort = 0, look = 0, feet = 0, pelvis = 0, fall = 0, air = 0, wrote = {},
		wk = { on = 0, lean = 0, drop = 0, twist = 0, ly = 0, lp = 0, R = { w = 0, p = Vector3.zero, v = Vector3.zero }, L = { w = 0, p = Vector3.zero, v = Vector3.zero } } }
	local torso = char:FindFirstChild("Torso")
	if torso then
		st.root, st.neck = joint(hrp, "RootJoint"), joint(torso, "Neck")
		st.arms = { joint(torso, "Right Shoulder"), joint(torso, "Left Shoulder") }
		if not st.root then return nil end
		st.hands = { R = char:FindFirstChild("Right Arm"), L = char:FindFirstChild("Left Arm") }
	else
		local lt, ut, head = char:FindFirstChild("LowerTorso"), char:FindFirstChild("UpperTorso"), char:FindFirstChild("Head")
		st.r15 = true
		st.root, st.waist, st.neck = joint(lt, "Root"), joint(ut, "Waist"), joint(head, "Neck")
		if not (st.root and st.waist) then return nil end
		st.arms = { joint(char:FindFirstChild("RightUpperArm"), "RightShoulder"), joint(char:FindFirstChild("LeftUpperArm"), "LeftShoulder") }
		local L, R = buildLeg(char, "Left"), buildLeg(char, "Right")
		if L and R then st.legs = { L, R } end
		st.arm = { R = buildArm(char, "Right"), L = buildArm(char, "Left") }
		st.hands = { R = char:FindFirstChild("RightHand"), L = char:FindFirstChild("LeftHand") }
	end
	return st
end

-- a joint that no clip is posing right now keeps what we wrote last: start again from its own value
local function base(st, j)
	local cur = j.Transform
	local w = st.wrote[j]
	if w and cur == w[1] then return w[2] end
	return cur
end
local function write(st, j, b, t)
	j.Transform = t
	local w = st.wrote[j]
	if w then w[1], w[2] = j.Transform, b else st.wrote[j] = { j.Transform, b } end
end
-- turn (and shift) a joint about its own pivot, in the axes of the part it hangs from
local function offsetJoint(st, j, o)
	local b = base(st, j)
	local r = frame0(j).Rotation
	local t = r:Inverse() * o * r * b
	write(st, j, b, t)
	return t
end

local function rotBetween(a, b)
	local c = a:Cross(b)
	if c.Magnitude < 1e-5 then return CFrame.identity end
	return CFrame.fromAxisAngle(c.Unit, math.acos(clamp(a:Dot(b), -1, 1)))
end

-- the feet ---------------------------------------------------------------------
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true
local ignore, ignoreAt = {}, 0
local function refreshIgnore(now)
	if now < ignoreAt then return end
	ignoreAt = now + 1
	table.clear(ignore)
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then table.insert(ignore, p.Character) end
	end
	for _, n in ipairs({ "Allies", "Neutrals", "NPCs", "LobbyNPCs", "Enemies", "Items", "DroppedBags" }) do
		local f = workspace:FindFirstChild(n)
		if f then table.insert(ignore, f) end
	end
	rayParams.FilterDescendantsInstances = ignore
end

-- where each foot is in the clip, before anything here moved the body
local function footPlan(st, hipsCf, dt, groundY)
	local lowest = 0
	local ahead = st.v.Magnitude > 2 and st.v.Unit * 0.7 or nil
	for _, g in ipairs(st.legs) do
		local h, k, a = base(st, g.hip), base(st, g.knee), base(st, g.ankle)
		g.hT, g.kT, g.aT = h, k, a
		local upper = hipsCf * frame0(g.hip) * h * frame1(g.hip):Inverse()
		local lower = upper * frame0(g.knee) * k * frame1(g.knee):Inverse()
		local ankleF = lower * frame0(g.ankle)
		g.p0 = ankleF.Position
		g.f0 = ankleF * a * frame1(g.ankle):Inverse()
		local from = Vector3.new(g.p0.X, groundY + 2.1, g.p0.Z)
		local hit = workspace:Raycast(from, Vector3.new(0, -3.6, 0), rayParams)
		local want, nx, nz = 0, 0, 0
		if hit and hit.Normal.Y > 0.6 then
			want = clamp(hit.Position.Y - groundY, -1.15, 1.3)
			nx, nz = hit.Normal.X, hit.Normal.Z
		end
		-- a step coming up under the toes: lift the foot before it gets there
		if ahead then
			local toe = workspace:Raycast(from + ahead, Vector3.new(0, -3.6, 0), rayParams)
			if toe and toe.Normal.Y > 0.6 then
				local up = clamp(toe.Position.Y - groundY, -1.15, 1.3)
				if up > want + 0.12 then want, nx, nz = up, 0, 0 end
			end
		end
		local s = 1 - exp(-dt * (want > g.off and 22 or 13))
		g.off += (want - g.off) * s
		g.nx += (nx - g.nx) * s
		g.nz += (nz - g.nz) * s
		lowest = math.min(lowest, g.off)
	end
	return lowest
end

local function solveLeg(st, g, newHips, oldHips, w)
	-- the ankle goes to its place in the clip, raised or lowered to the ground under it
	local free = newHips * (oldHips:Inverse() * g.p0)
	local goal = free:Lerp(g.p0 + Vector3.new(0, g.off, 0), w)
	local J = newHips * frame0(g.hip)
	local want = J:PointToObjectSpace(goal)
	local d = want.Magnitude
	if d < 0.2 then return end
	local u, E, l = g.u, g.E, g.l
	local function reach(b) return (u + E * (CFrame.Angles(b, 0, 0) * l)).Magnitude end
	local lo, hi = rad(-150), 0       -- a knee only folds backwards
	d = math.min(d, reach(0) * 0.998)
	if d <= reach(lo) then
		hi = lo
	else
		for _ = 1, 14 do
			local mid = (lo + hi) * 0.5
			if reach(mid) < d then lo = mid else hi = mid end
		end
	end
	local bend = (lo + hi) * 0.5
	local v = u + E * (CFrame.Angles(bend, 0, 0) * l)
	local hipR = g.hT.Rotation
	local swing = rotBetween((hipR * v).Unit, want.Unit)
	local hT = swing * hipR
	local kT = CFrame.Angles(bend, 0, 0)
	local upper = J * hT * frame1(g.hip):Inverse()
	local lower = upper * frame0(g.knee) * kT * frame1(g.knee):Inverse()
	-- the sole keeps the clip's angle, laid onto the slope
	local slope = rotBetween(Vector3.yAxis, Vector3.new(g.nx, 1, g.nz).Unit)
	local free0 = (newHips * oldHips:Inverse() * g.f0).Rotation
	local footR = free0:Lerp(slope * g.f0.Rotation, w)
	local aT = ((lower * frame0(g.ankle)).Rotation:Inverse() * footR * frame1(g.ankle).Rotation)
	write(st, g.hip, g.hT, hT)
	write(st, g.knee, g.kT, kT)
	write(st, g.ankle, g.aT, aT)
end

-- a hand on a point: the elbow opens as far as it has to, the arm turns onto the point, the elbow hangs down and out
local function solveArm(st, a, chest, goal, w, poleW, handR)
	local f0 = frame0(a.sh)
	local want = (chest * f0):PointToObjectSpace(goal)
	local d = want.Magnitude
	if d < 0.25 then return end
	local u, E, l = a.u, a.E, a.l
	local function reach(b) return (u + E * (CFrame.Angles(b, 0, 0) * l)).Magnitude end
	local lo, hi = 0, rad(150)
	if d >= reach(0) then hi = 0
	elseif d <= reach(hi) then lo = hi
	else
		for _ = 1, 14 do
			local mid = (lo + hi) * 0.5
			if reach(mid) > d then lo = mid else hi = mid end
		end
	end
	local bend = (lo + hi) * 0.5
	local v = u + E * (CFrame.Angles(bend, 0, 0) * l)
	local axis = want.Unit
	local turn = rotBetween(v.Unit, axis)
	local pole = f0.Rotation:Inverse() * (poleW and chest:VectorToObjectSpace(poleW) or a.pole)
	local p1, p2 = turn * u, pole
	p1 -= axis * p1:Dot(axis)
	p2 -= axis * p2:Dot(axis)
	if p1.Magnitude > 1e-3 and p2.Magnitude > 1e-3 then
		turn = CFrame.fromAxisAngle(axis, math.atan2(axis:Dot(p1:Cross(p2)), p1:Dot(p2))) * turn
	end
	local function mix(j, t)
		local b = base(st, j)
		write(st, j, b, j.Transform:Lerp(t, w))
	end
	mix(a.sh, turn)
	mix(a.el, CFrame.Angles(bend, 0, 0))
	if handR then -- the hand keeps its hold: turned exactly like that
		local lower = chest * f0 * a.sh.Transform * frame1(a.sh):Inverse() * frame0(a.el) * a.el.Transform * frame1(a.el):Inverse()
		mix(a.wr, (lower * frame0(a.wr)).Rotation:Inverse() * handR * frame1(a.wr).Rotation)
	else
		mix(a.wr, CFrame.Angles(rad(8) - bend * 0.18, 0, 0))
	end
end
-- where a hand is, with these joint values
local function handAt(a, chest, sh, el, wr)
	return chest * frame0(a.sh) * sh * frame1(a.sh):Inverse() * frame0(a.el) * el * frame1(a.el):Inverse() * frame0(a.wr) * wr * frame1(a.wr):Inverse()
end
-- R6: one bone, the whole arm points at it
local function solveArm6(st, j, chest, goal, w)
	local want = (chest * frame0(j)):PointToObjectSpace(goal)
	if want.Magnitude < 0.2 then return end
	local v = frame1(j).Rotation:Inverse() * Vector3.new(0, -1, 0)
	local b = base(st, j)
	write(st, j, b, j.Transform:Lerp(rotBetween(v, want.Unit), w))
end

-- what the hands are doing, smoothed: the hand starts from where it is and moves like a hand, not like a slider
local WORK = _G.BODY_WORK or setmetatable({}, { __mode = "k" })
_G.BODY_WORK = WORK
local function workStep(st, job, dt)
	local wk, hrp = st.wk, st.hrp
	if not job and wk.on < 0.004 then
		wk.on, wk.R.w, wk.L.w = 0, 0, 0
		return nil
	end
	local k = 1 - exp(-dt * 9)
	wk.on += ((job and 1 or 0) - wk.on) * k
	wk.lean += ((job and job.lean or 0) - wk.lean) * k
	wk.drop += ((job and job.drop or 0) - wk.drop) * k
	wk.twist += ((job and job.twist or 0) - wk.twist) * k
	local ly, lp = 0, 0
	if job and job.look then
		local dir = hrp.CFrame:PointToObjectSpace(job.look) - Vector3.new(0, 1.5, 0)
		ly = clamp(math.atan2(-dir.X, -dir.Z), -rad(60), rad(60))
		lp = clamp(math.atan2(dir.Y, math.sqrt(dir.X * dir.X + dir.Z * dir.Z)), -rad(32), rad(30))
	end
	wk.ly += (ly - wk.ly) * k
	wk.lp += (lp - wk.lp) * k
	for key, goal in pairs({ R = job and job.r or false, L = job and job.l or false }) do
		local h = wk[key]
		if goal then
			local g = hrp.CFrame:PointToObjectSpace(goal)
			if h.w < 0.03 then
				local part = st.hands and st.hands[key]
				h.p = part and hrp.CFrame:PointToObjectSpace(part.Position) or g
				h.v = Vector3.zero
			end
			local f = math.min(job.strike and 48 or job.fast and 26 or 17, 0.9 / dt)
			local a = f * f * (g - h.p) - 2 * 0.88 * f * h.v
			h.v += a * dt
			h.p += h.v * dt
			h.w += (1 - h.w) * (1 - exp(-dt * (job.strike and 36 or 16)))
		else
			h.w += (0 - h.w) * (1 - exp(-dt * 9))
		end
	end
	return wk
end

local function spring(x, v, target, w, z, dt)
	local a = w * w * (target - x) - 2 * z * w * v
	v += a * dt
	return x + v * dt, v
end

local function isSelf(st) return st.char == player.Character end

-- where the gun points: pitch (up is +), and how far the arms are up on it (0..1)
local NECK_UP, NECK_DOWN = rad(28), -rad(24)
local ARM_UP, ARM_DOWN = rad(70), -rad(42)
local LIE_UP = rad(28)   -- lying down: the chest comes up this much, on the elbows
local WAIST_SHARE = 0.34 -- the chest bends this much of the way, the shoulders do the rest
local ZERO = { arms = 0, yaw = 0, torso = 0 }
local function aimOf(st)
	if isSelf(st) then return _G.AIM_PITCH or 0, _G.AIM_ARMS or 0, _G.GUN_POSE or ZERO end
	local r = _G.REMOTE_AIM and _G.REMOTE_AIM[st.char]
	if r then return r.pitch, r.arms, r.gun or ZERO end
	return 0, 0, ZERO
end

-- 0 standing, 1 crouched, 2 lying down (players only: soldiers have their own clips)
local function stanceOf(st)
	if not st.ply then return 0 end
	if isSelf(st) then return _G.STANCE or 0 end
	return tonumber(st.char:GetAttribute("Stance")) or 0
end
local LEAN = rad(23)
local function leanOf(st) -- -1 .. 1: out to the left or to the right, round a corner
	if not st.ply then return 0 end
	if isSelf(st) then return _G.LEAN or 0 end
	return clamp(tonumber(st.char:GetAttribute("Lean")) or 0, -1, 1)
end
local function armedNow(st)
	if isSelf(st) then return _G.EQUIPPED_WEAPON_SLOT ~= nil end
	for _, m in ipairs(st.char:GetChildren()) do
		if m:IsA("Model") and m:GetAttribute("_TLNWeaponModel") and m:GetAttribute("Stowed") ~= true then return true end
	end
	return false
end
-- the ground under somebody lying down: how far the hips go up or down, and how steep it is (front up is +)
local function lieOn(st, dt, groundY)
	local cf = CFrame.new(st.hrp.Position) * st.hrp.CFrame.Rotation
	local y = {}
	for i, z in ipairs({ -1.4, 0.7, 2.8 }) do
		local p = cf * Vector3.new(0, 0, z)
		local hit = workspace:Raycast(Vector3.new(p.X, groundY + 1.9, p.Z), Vector3.new(0, -3.9, 0), rayParams)
		y[i] = hit and clamp(hit.Position.Y - groundY, -1.6, 1.5) or 0
	end
	local steep = clamp(math.atan2(y[1] - y[3], 4.2), -rad(26), rad(26))
	local mid = (y[1] + y[2] + y[3]) / 3
	mid = math.max(mid, y[2] - 0.05) -- over a hump you lie on the hump
	local k = 1 - exp(-dt * 11)
	st.slope += (steep - st.slope) * k
	st.rise += (mid - math.tan(st.slope) * 0.2 - st.rise) * k
end

local function update(st, dt, now, camDist, feetAllowed)
	local hum, hrp, char = st.hum, st.hrp, st.char
	local seated = hum.Sit or hum.SeatPart ~= nil
	local off = hum.Health <= 0 or seated or hrp.Anchored or char:GetAttribute("NoBodyMotion") == true
		or char:GetAttribute("Downed") == true
	local busy = off or char:GetAttribute("IsGrabbed") == true
		or (isSelf(st) and (_G.IS_VAULTING == true or _G.HEAT_ACTION == true or _G.IS_KICKING == true or _G.HARVESTING == true))

	-- how the body is being pushed about, in its own axes
	local v = hrp.AssemblyLinearVelocity
	local flat = Vector3.new(v.X, 0, v.Z)
	local dv = (flat - st.v) / dt
	st.v = flat
	if dv.Magnitude > 260 then dv = Vector3.zero end -- teleported or bumped
	local la = hrp.CFrame:VectorToObjectSpace(dv)
	local k = 1 - exp(-dt * (isSelf(st) and 11 or 7))
	st.ax += (la.X - st.ax) * k
	st.az += (la.Z - st.az) * k
	local speed = flat.Magnitude

	local grounded = hum.FloorMaterial ~= Enum.Material.Air
	if not grounded then
		st.air += dt
		st.fall = math.max(st.fall, -v.Y)
	else
		if st.air > 0.22 then st.dipV -= clamp(st.fall * 0.13, 1.2, 9) end
		st.air, st.fall = 0, 0
	end

	local fwd = clamp(-st.az * 0.19, -9, 7.5) + (speed > 14 and 2 or 0)
	local side = clamp(st.ax * 0.15, -8.5, 8.5)
	if off then fwd, side = 0, 0 end
	st.pitch, st.pitchV = spring(st.pitch, st.pitchV, -rad(fwd), 13, 0.72, dt)
	st.roll, st.rollV = spring(st.roll, st.rollV, -rad(side), 12, 0.75, dt)
	st.dip, st.dipV = spring(st.dip, st.dipV, 0, 12.5, 0.55, dt)
	st.dip = clamp(st.dip, -1.1, 0.25)

	-- breath
	local effort = isSelf(st) and (_G.BREATH or 0) or clamp((speed - 13) / 6, 0, 1) * 0.5
	st.effort += (effort - st.effort) * (1 - exp(-dt * 0.8))
	st.breathT += dt * (1.45 + 3.6 * st.effort)
	local breath = sin(st.breathT) * (0.55 + 1.9 * st.effort)
	if speed > 3 then breath *= 0.5 end

	-- your own head follows the camera
	local lookT = 0
	if isSelf(st) and not busy and camDist < 40 then
		local lv = hrp.CFrame:VectorToObjectSpace(workspace.CurrentCamera.CFrame.LookVector)
		local a = math.atan2(-lv.X, -lv.Z)
		-- past the shoulder the head gives up and comes back to the front
		lookT = math.abs(a) < rad(115) and clamp(a, -rad(62), rad(62)) or 0
	end
	local wk = workStep(st, (not busy) and WORK[char] or nil, dt)
	if wk then lookT = lookT * (1 - wk.on) + wk.ly * wk.on end
	st.look += (lookT - st.look) * (1 - exp(-dt * (wk and 14 or 7)))

	local aim, armsUp, gun = aimOf(st)
	if hum.Health <= 0 then aim, armsUp, gun = 0, 0, ZERO end
	local neckP = clamp(aim, NECK_DOWN, NECK_UP)
	local armP = clamp(aim, ARM_DOWN, ARM_UP) * armsUp
	local aiming = math.abs(neckP) > 0.004 or math.abs(armP) > 0.004 or math.abs(gun.arms) > 0.002 or math.abs(gun.torso) > 0.002 or math.abs(gun.yaw) > 0.002
	if off and not wk and not aiming and math.abs(st.pitch) < 0.002 and math.abs(st.roll) < 0.002 and math.abs(st.dip) < 0.004 and math.abs(st.look) < 0.01 then return end
	if st.animator.EvaluationThrottled then return end

	if st.r15 then
		local rootB = base(st, st.root)
		local oldHips = hrp.CFrame * frame0(st.root) * rootB * frame1(st.root):Inverse()
		-- crouched or lying: how far the clip has laid the hips over, and what is in the hands
		local low = off and 0 or stanceOf(st)
		local lie, clipHips = 0, nil
		if st.ply and not off then
			clipHips = hrp.CFrame.Rotation:Inverse() * oldHips.Rotation
			local upv = clipHips.YVector
			lie = clamp((math.atan2(-upv.Z, upv.Y) - rad(35)) / rad(40), 0, 1)
			lie = lie * lie * (3 - 2 * lie)
			if now >= (st.armAt or 0) then st.armAt, st.armed = now + 0.12, armedNow(st) end
			st.hold += ((st.armed and 1 or 0) - st.hold) * (1 - exp(-dt * 11))
			if low > 0 or lie > 0 then
				st.lowAt = now
			elseif st.armed and speed < 1 and now - (st.lowAt or 0) > 0.6 then
				st.std = st.std:Lerp(clipHips, 1 - exp(-dt * 6)) -- how the hips stand under this gun: the arms were made for that
			end
		end
		local flatK = 1 - lie
		if st.ply then
			local want = (off or lie > 0.02) and 0 or leanOf(st)
			st.lean += (want - st.lean) * (isSelf(st) and 1 or 1 - exp(-dt * 10))
		end
		local lean = st.lean
		local wantFeet = (feetAllowed and st.legs and grounded and not busy and lie < 0.03) and 1 or 0
		st.feet += (wantFeet - st.feet) * (1 - exp(-dt * 10))
		local lowest = 0
		if st.legs and st.feet > 0.02 then
			refreshIgnore(now)
			lowest = footPlan(st, oldHips, dt, hrp.Position.Y - hrp.Size.Y * 0.5 - hum.HipHeight)
		end
		st.pelvis += (lowest * st.feet - st.pelvis) * (1 - exp(-dt * 12))
		-- without the feet to hold it the drop would push them into the floor
		local drop = (st.pelvis + st.dip * math.max(0.25, st.feet)) * flatK
		local wLean, back, wNeck = 0, 0, 0
		if wk then
			local d = wk.drop * st.feet
			drop += d
			back = -d * 0.42 -- squatting: the seat goes back as it goes down
			wLean = wk.lean
			wNeck = wk.lp * wk.on + wLean * 0.75
		end
		if lie > 0 then wLean *= flatK end
		offsetJoint(st, st.root, CFrame.new(0, drop, back) * CFrame.Angles((st.pitch * 0.45 - wLean * 0.3) * flatK, 0, st.roll * 0.65 * flatK - lean * rad(6)))
		if lie > 0 then
			if feetAllowed then refreshIgnore(now) lieOn(st, dt, hrp.Position.Y - hrp.Size.Y * 0.5 - hum.HipHeight) end
			local r = frame0(st.root).Rotation
			local at = r * st.root.Transform
			write(st, st.root, rootB, r:Inverse() * (CFrame.new(at.Position + Vector3.new(0, st.rise * lie, 0)) * CFrame.Angles(st.slope * lie, 0, 0) * at.Rotation))
		else
			st.slope, st.rise = 0, 0
		end
		-- (the long-gun clips turn the chest side-on: pitch about the character's own right, not the chest's)
		local hipsRot = (hrp.CFrame * frame0(st.root) * st.root.Transform * frame1(st.root):Inverse()).Rotation
		local right = hrp.CFrame.RightVector
		local waistP = armP * WAIST_SHARE + gun.torso
		-- lying: the chest comes up off the ground on the elbows, the shoulders and the neck do what is left
		local rem, level, waistB = 0, CFrame.identity, nil
		if clipHips then
			if lie > 0 then
				local upv = hrp.CFrame.Rotation:Inverse() * hipsRot.YVector
				local lean = math.atan2(-upv.Z, upv.Y)
				local rise = clamp(LIE_UP + armP * WAIST_SHARE, rad(14), rad(44)) * lie
				rem = lean * lie - rise
				waistP = waistP * flatK + rise + gun.torso * lie
				st.load = (st.load or 0) + (((isSelf(st) and _G.IS_RELOADING == true) and 1 or 0) - (st.load or 0)) * (1 - exp(-dt * 7))
				rem += st.load * rad(24) -- a reload turns the muzzle down: not into the ground
				rem += armP * lie * WAIST_SHARE -- (the shoulders' share below counts on the chest having taken this)
			end
			if lie > 0.001 or (low == 1 and st.hold > 0.01) then
				waistB = base(st, st.waist)
				-- the hips are turned otherwise than under the standing gun: the chest is not
				local up = clipHips:Inverse() * st.std
				level = CFrame.identity:Lerp(low == 1 and lie < 0.02 and up or st.std, st.hold * (lie > 0 and lie or math.max(armsUp, 0.35)))
			end
		end
		offsetJoint(st, st.waist, CFrame.fromAxisAngle(hipsRot:VectorToObjectSpace(hrp.CFrame.LookVector), lean * LEAN) * CFrame.fromAxisAngle(hipsRot:VectorToObjectSpace(right), waistP - wLean * 0.7) * CFrame.Angles(st.pitch * 0.55 * flatK + rad(breath), st.look * 0.22 * (1 - armsUp) * flatK + (wk and wk.twist or 0), st.roll * 0.35 * flatK) * level)
		local chestRot = hipsRot * (frame0(st.waist) * st.waist.Transform * frame1(st.waist):Inverse()).Rotation
		local rightC = chestRot:VectorToObjectSpace(right)
		if st.neck then
			offsetJoint(st, st.neck, CFrame.fromAxisAngle(chestRot:VectorToObjectSpace(hrp.CFrame.LookVector), -lean * LEAN * 0.55) * CFrame.fromAxisAngle(rightC, clamp(neckP - waistP * 0.85 + wNeck + (rem + waistP) * lie, -rad(52), rad(44 + 16 * lie))) * CFrame.Angles(-st.pitch * 0.6 - rad(breath) * 0.8, st.look * 0.62 * (1 - armsUp * 0.6), -st.roll * 0.7))
		end
		local shP = armP * (1 - WAIST_SHARE) + gun.arms + rem
		local grip = nil -- where the left hand is on the gun, seen from the right one
		if waistB and lie > 0.02 and st.hold > 0.05 and st.arm and st.arm.R and st.arm.L then
			local R, L = st.arm.R, st.arm.L
			local chest0 = st.std * frame0(st.waist) * waistB * frame1(st.waist):Inverse()
			grip = handAt(R, chest0, base(st, R.sh), base(st, R.el), base(st, R.wr)):Inverse() * handAt(L, chest0, base(st, L.sh), base(st, L.el), base(st, L.wr))
		end
		if math.abs(shP) > 0.001 or math.abs(gun.yaw) > 0.001 then
			local o = CFrame.fromAxisAngle(rightC, shP) * CFrame.fromAxisAngle(chestRot:VectorToObjectSpace(Vector3.yAxis), gun.yaw)
			for _, j in pairs(st.arms) do offsetJoint(st, j, o) end
		end
		if clipHips and st.arm and (grip or lie > 0.02 or st.gr.w > 0.01) then
			local chest = hrp.CFrame * frame0(st.root) * st.root.Transform * frame1(st.root):Inverse() * frame0(st.waist) * st.waist.Transform * frame1(st.waist):Inverse()
			local busyHands = wk and math.max(wk.R.w, wk.L.w) or 0
			if grip and lie > 0.02 then
				local R, L = st.arm.R, st.arm.L
				local hand = handAt(R, chest, R.sh.Transform, R.el.Transform, R.wr.Transform) * grip
				solveArm(st, L, chest, hand * Vector3.new(0, -L.hand.Size.Y * 0.3, 0), lie * st.hold * (1 - busyHands), hrp.CFrame:VectorToWorldSpace(Vector3.new(-0.55, -1, 0.1)), hand.Rotation)
			end
			-- empty hands: on the ground ahead, the one on the side of the stretched leg reaches out
			local want = lie * (1 - st.hold) * (1 - busyHands)
			st.gr.w = want
			if want > 0.01 and st.legs then
				local floor = hrp.Position.Y - hrp.Size.Y * 0.5 - hum.HipHeight + st.rise
				for key, a in pairs(st.arm) do
					local g = st.legs[key == "R" and 1 or 2]
					local bend = clamp((-(base(st, g.knee):ToEulerAnglesXYZ()) - rad(14)) / rad(75), 0, 1)
					st.gr[key] += ((speed > 0.4 and bend or 0.35) - st.gr[key]) * (1 - exp(-dt * 12))
					local z = -1.75 - 0.95 * st.gr[key]
					local p = hrp.CFrame * Vector3.new(key == "R" and 0.72 or -0.72, 0, z)
					p = Vector3.new(p.X, floor + 0.2 + math.tan(st.slope) * (0.9 - z) + 0.16 * sin(math.pi * st.gr[key]) * clamp(speed, 0, 1), p.Z)
					solveArm(st, a, chest, p, want, hrp.CFrame:VectorToWorldSpace(Vector3.new(key == "R" and 1 or -1, 0.05, 0.35)))
				end
			end
		end
		if wk and st.arm and (wk.R.w > 0.01 or wk.L.w > 0.01) then
			local hips = hrp.CFrame * frame0(st.root) * st.root.Transform * frame1(st.root):Inverse()
			local chest = hips * frame0(st.waist) * st.waist.Transform * frame1(st.waist):Inverse()
			for key, a in pairs(st.arm) do
				local h = wk[key]
				if h.w > 0.01 then solveArm(st, a, chest, hrp.CFrame * h.p, h.w) end
			end
		end
		if st.legs and st.feet > 0.02 then
			local newHips = hrp.CFrame * frame0(st.root) * st.root.Transform * frame1(st.root):Inverse()
			for _, g in ipairs(st.legs) do solveLeg(st, g, newHips, oldHips, st.feet) end
		end
	else
		-- R6 has no knees: less drop, and the whole body carries the lean
		local wLean = wk and wk.lean or 0
		offsetJoint(st, st.root, CFrame.new(0, st.dip * 0.35, 0) * CFrame.Angles(st.pitch * 0.8 + rad(breath) * 0.4 - wLean, wk and wk.twist or 0, st.roll * 0.8))
		if st.neck then
			offsetJoint(st, st.neck, CFrame.Angles(clamp(neckP + (wk and (wk.lp * wk.on + wLean * 0.8) or 0), -rad(52), rad(44)) - st.pitch * 0.5 - rad(breath) * 0.4, st.look * 0.7 * (1 - armsUp * 0.6), -st.roll * 0.6))
		end
		local shP = armP + gun.arms + gun.torso
		if math.abs(shP) > 0.001 or math.abs(gun.yaw) > 0.001 then
			local o = CFrame.Angles(shP, gun.yaw, 0)
			for _, j in pairs(st.arms) do offsetJoint(st, j, o) end
		end
		if wk and st.arms[1] and st.arms[2] then
			local chest = hrp.CFrame * frame0(st.root) * st.root.Transform * frame1(st.root):Inverse()
			if wk.R.w > 0.01 then solveArm6(st, st.arms[1], chest, hrp.CFrame * wk.R.p, wk.R.w) end
			if wk.L.w > 0.01 then solveArm6(st, st.arms[2], chest, hrp.CFrame * wk.L.p, wk.L.w) end
		end
	end
end

-- who is near ------------------------------------------------------------------
local rigs = {}       -- character -> state
local order = {}      -- the ones being moved now, nearest first
local scanAt = 0
local function scan(camPos)
	table.clear(order)
	local seen = {}
	local function consider(char)
		if not char or not char:IsA("Model") then return end
		local root = char:FindFirstChild("HumanoidRootPart")
		if not root then return end
		local d = (root.Position - camPos).Magnitude
		if d > (Players:GetPlayerFromCharacter(char) and 220 or RANGE) then return end
		seen[char] = true
		local st = rigs[char]
		if not st or not st.root.Parent then
			st = build(char)
			rigs[char] = st
		end
		if st then
			st.dist = d
			table.insert(order, st)
		end
	end
	for _, p in ipairs(Players:GetPlayers()) do consider(p.Character) end
	for _, n in ipairs(FOLDERS) do
		local f = workspace:FindFirstChild(n)
		if f then
			for _, m in ipairs(f:GetChildren()) do consider(m) end
		end
	end
	for _, m in ipairs(game:GetService("CollectionService"):GetTagged("NpcGun")) do -- soldiers, whichever side they are on
		if not seen[m] and m:IsDescendantOf(workspace) then consider(m) end
	end
	for char in pairs(rigs) do
		if not seen[char] then rigs[char] = nil end
	end
	table.sort(order, function(a, b) return (isSelf(a) and -1 or a.dist) < (isSelf(b) and -1 or b.dist) end)
	for i = #order, MAX_RIGS + 1, -1 do order[i] = nil end
end

RunService.PreSimulation:Connect(function(dt)
	dt = clamp(dt, 1 / 240, 1 / 20)
	local cam = workspace.CurrentCamera
	if not cam then return end
	local now = os.clock()
	if now >= scanAt then
		scanAt = now + 0.4
		scan(cam.CFrame.Position)
	end
	if _G.TLN_NO_BODY_MOTION == true then return end
	for i, st in ipairs(order) do
		if st.char.Parent and st.root.Parent and st.hrp.Parent then
			local d = (st.hrp.Position - cam.CFrame.Position).Magnitude
			update(st, dt, now, d, i <= FEET_RIGS and d < FEET_RANGE)
		end
	end
end)

-- a planted foot (MoveCore) sinks the hips a little
_G.BodyDip = function(amount)
	local st = player.Character and rigs[player.Character]
	if st then st.dipV -= clamp(amount or 2, 0, 9) end
end

if RunService:IsStudio() then _G.TLN_BodyMotion = { rigs = rigs, order = order } end
