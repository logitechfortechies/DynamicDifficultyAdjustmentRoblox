--!nocheck
-- LimbReach (shared, Dec 22 2026): put a hand on a point, for R15 and R6, Motor6D or AnimationConstraint.
-- Used by VehicleBoarding (door handle, roof edge) and MountedGunClient (both hands on the gun's grips).
--   LimbReach.rig(char)                          -> the joints of a character (cached), or nil
--   LimbReach.arm(rig, "Right" | "Left", torsoCF, target, weight)   turns that arm so the hand is on `target`
--        torsoCF = where the upper torso (R15) / torso (R6) will be this frame
--   LimbReach.C0(j) / C1(j)                      -> a joint's two rest frames
-- The R15 arm maths is TwoHandGrip's (Dec 17 2026): the elbow is not on the shoulder's axis and the palm is a
-- hand-length past the wrist, so the elbow angle is found by bisection and the arm is swivelled elbow-down.
local M = {}

function M.C0(j)
	if j:IsA("Motor6D") then return j.C0 end
	return j.Attachment0 and j.Attachment0.CFrame or CFrame.identity
end
function M.C1(j)
	if j:IsA("Motor6D") then return j.C1 end
	return j.Attachment1 and j.Attachment1.CFrame or CFrame.identity
end
local C0, C1 = M.C0, M.C1

local function joint(part, name)
	local j = part and part:FindFirstChild(name)
	if j and (j:IsA("Motor6D") or (j:IsA("AnimationConstraint") and j.Attachment0 and j.Attachment1)) then return j end
	return nil
end

local cache = setmetatable({}, { __mode = "k" })
function M.rig(char)
	local r = cache[char]
	if r and r.root.Parent then return r end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return nil end
	if char:FindFirstChild("UpperTorso") then
		local function p(n) return char:FindFirstChild(n) end
		r = { r15 = true, hrp = hrp, root = joint(p("LowerTorso"), "Root"), waist = joint(p("UpperTorso"), "Waist"), neck = joint(p("Head"), "Neck"), arms = {}, legs = {} }
		for _, s in { "Left", "Right" } do
			local sh, el, wr = joint(p(s .. "UpperArm"), s .. "Shoulder"), joint(p(s .. "LowerArm"), s .. "Elbow"), joint(p(s .. "Hand"), s .. "Wrist")
			local hi, kn, an = joint(p(s .. "UpperLeg"), s .. "Hip"), joint(p(s .. "LowerLeg"), s .. "Knee"), joint(p(s .. "Foot"), s .. "Ankle")
			if not (sh and el and hi and kn) then return nil end
			local ue = C1(sh):Inverse() * C0(el)
			r.arms[s] = { shoulder = sh, elbow = el, wrist = wr, u = ue.Position, E = ue.Rotation,
				l = wr and (C1(el):Inverse() * C0(wr)).Position or Vector3.new(0, -0.8, 0), hw = wr and C1(wr).Position.Magnitude + 0.06 or 0.18 }
			r.legs[s] = { hip = hi, knee = kn, ankle = an }
		end
		if not (r.root and r.waist) then return nil end
	else
		local torso = char:FindFirstChild("Torso")
		if not torso then return nil end
		r = { r15 = false, hrp = hrp, root = joint(hrp, "RootJoint"), neck = joint(torso, "Neck"), arms = {}, legs = {} }
		for _, s in { "Left", "Right" } do
			local sh, hi = joint(torso, s .. " Shoulder"), joint(torso, s .. " Hip")
			if not (sh and hi) then return nil end
			r.arms[s] = { shoulder = sh }
			r.legs[s] = { hip = hi }
		end
		if not r.root then return nil end
	end
	cache[char] = r
	return r
end

local function between(a, b)
	local c = a:Cross(b)
	local d = math.clamp(a:Dot(b), -1, 1)
	if c.Magnitude < 1e-5 then
		if d > 0 then return CFrame.identity end
		return CFrame.fromAxisAngle(a:Cross(math.abs(a.X) < 0.9 and Vector3.xAxis or Vector3.yAxis).Unit, math.pi)
	end
	return CFrame.fromAxisAngle(c.Unit, math.acos(d))
end

function M.arm(rig, side, torsoCF, target, weight)
	local a = rig.arms[side]
	weight = weight or 1
	if not a or weight <= 0 then return end
	local sh = a.shoulder
	local J = torsoCF * C0(sh)
	local want = J:PointToObjectSpace(target)
	if want.Magnitude < 0.2 then return end
	if not rig.r15 then
		local hand0 = C1(sh):Inverse() * Vector3.new(0, -1, 0)
		sh.Transform = sh.Transform:Lerp(between(hand0.Unit, want.Unit), weight)
		return
	end
	want -= want.Unit * a.hw
	local d = want.Magnitude
	if d < 0.25 then return end
	local u, E, l = a.u, a.E, a.l
	local function len(b) return (u + E * (CFrame.Angles(b, 0, 0) * l)).Magnitude end
	local lo, hi = 0, math.rad(160)
	if d >= len(0) then hi = 0 elseif d <= len(hi) then lo = hi else
		for _ = 1, 18 do local mid = (lo + hi) * 0.5 if len(mid) > d then lo = mid else hi = mid end end
	end
	local beta = (lo + hi) * 0.5
	local v = u + E * (CFrame.Angles(beta, 0, 0) * l)
	local axis = want.Unit
	local base = between(v.Unit, axis)
	local pole = Vector3.new(side == "Left" and -0.55 or 0.55, -0.78, 0.28).Unit
	local best, dot = base, -math.huge
	for k = 0, 35 do
		local r = CFrame.fromAxisAngle(axis, k * math.pi / 18) * base
		local q = (r * u).Unit:Dot(pole)
		if q > dot then best, dot = r, q end
	end
	sh.Transform = sh.Transform:Lerp(best, weight)
	a.elbow.Transform = a.elbow.Transform:Lerp(CFrame.Angles(beta, 0, 0), weight)
	if a.wrist then a.wrist.Transform = a.wrist.Transform:Lerp(CFrame.Angles(-beta * 0.2, 0, 0), weight) end
end

return M
