--!nocheck
-- GunshipPath (shared) - Nov 23 2026
-- The maths of a gunship sortie, used by GunshipService (server) to aim and by GunshipClient to
-- draw, so both agree on where "Raijin 1-1" is at any server time without streaming CFrames.
-- The gunship is our Kestrel (UH-60JA build) with ESSS stub wings and eight Hellfire-style
-- missiles on four rails (built from parts by the client; nose = -Z, like the Kestrel template).
--   spec = { t0, entry, hold, exit, focus, approach, holdDur, exitDur }
--   P.cframe(spec, t) -> CFrame or nil   P.rail(spec, t, i) -> world position of missile i (1..8)
--   P.nose(spec, t) -> door-gun muzzle position (gun runs)
local P = {}

P.MISSILE_SPEED = 230
P.RAILS = {
	Vector3.new(-9.4, 8.1, -12.2), Vector3.new(-9.4, 6.7, -12.2), Vector3.new(-13.4, 8.1, -12.2), Vector3.new(-13.4, 6.7, -12.2),
	Vector3.new(9.4, 8.1, -12.2), Vector3.new(9.4, 6.7, -12.2), Vector3.new(13.4, 8.1, -12.2), Vector3.new(13.4, 6.7, -12.2),
}
P.FIRE_ORDER = { 1, 5, 3, 7, 2, 6, 4, 8 }
P.NOSE = Vector3.new(7.84, 7.04, -17.68) -- the starboard door gun (Kestrel anchor MuzzleR)

local function smooth(a) a = math.clamp(a, 0, 1) return a * a * (3 - 2 * a) end
P.smooth = smooth
local function flat(v)
	v = Vector3.new(v.X, 0, v.Z)
	return v.Magnitude > 1e-3 and v.Unit or Vector3.new(0, 0, -1)
end
local function blend(a, b, s)
	local v = a:Lerp(b, smooth(s))
	return v.Magnitude > 1e-3 and v.Unit or b
end
local function bez(a, b, c, t)
	local u = 1 - t
	return a * (u * u) + b * (2 * u * t) + c * (t * t)
end

function P.times(spec)
	local tA = spec.t0 + spec.approach
	local tB = tA + spec.holdDur
	return tA, tB, tB + spec.exitDur
end

function P.cframe(spec, t)
	local tA, tB, tC = P.times(spec)
	if t < spec.t0 or t > tC then return nil end
	local entry, hold, exit, focus = spec.entry, spec.hold, spec.exit, spec.focus
	local ctrl = hold + (entry - hold) * 0.35 + Vector3.new(0, 35, 0)
	local faceFocus = flat(focus - hold)
	local inDir = flat(hold - entry)
	local outDir = flat(exit - hold)
	local pos, fwd, pitch, bank
	if t <= tA then
		local a = (t - spec.t0) / spec.approach
		local e = 1 - (1 - a) * (1 - a) -- slows into the hover
		pos = bez(entry, ctrl, hold, e)
		fwd = blend(inDir, faceFocus, (a - 0.65) / 0.35)
		pitch = a < 0.8 and -12 or (-12 + (a - 0.8) / 0.2 * 20) -- nose down, then a flare
		bank = math.sin(a * math.pi) * 8
	elseif t <= tB then
		local h = t - tA
		pos = hold + Vector3.new(math.sin(h * 0.6) * 2.2, math.sin(h * 0.9) * 1.3, math.cos(h * 0.47) * 2.2)
		fwd = faceFocus
		pitch = -3 + math.sin(h * 0.8) * 1.2
		bank = math.sin(h * 0.55) * 2
	else
		local a = (t - tB) / spec.exitDur
		pos = hold:Lerp(exit, a * a) + Vector3.new(0, 40 * a, 0)
		fwd = blend(faceFocus, outDir, a / 0.3)
		pitch = -6 - 8 * math.min(1, a * 2)
		bank = -math.sin(math.min(1, a * 2) * math.pi) * 14
	end
	return CFrame.lookAt(pos, pos + fwd) * CFrame.Angles(math.rad(pitch), 0, math.rad(bank))
end

function P.rail(spec, t, i)
	local cf = P.cframe(spec, t)
	return cf and (cf * (spec.rails or P.RAILS)[i]) or spec.hold
end

function P.nose(spec, t)
	local cf = P.cframe(spec, t)
	return cf and (cf * (spec.nose or P.NOSE)) or spec.hold
end

-- missile position along its flight (slight drop, then a dive onto the target)
function P.missile(from, to, a)
	local mid = from:Lerp(to, 0.5) + Vector3.new(0, (from - to).Magnitude * 0.04, 0)
	return bez(from, mid, to, a)
end

return P

-- (model 1) Dec 26 2026
