-- ExtractionRoutes (shared, Nov 20 2026)
--
-- Where the extraction vehicles are at any server time, worked out the same way on the
-- server (Kestrel's door gunners pick targets from it) and on every client (which draws
-- the vehicles and the cinematic). Everything is a pure function of the point attributes
-- ExtractionService sets: State, CalledAt, EndsAt, BoardAt, DepartedAt.
--
-- Kestrel 2 (EVAC LZ):  orbit the LZ -> called: inbound -> gun run (low circle, door gunner
--   clears the pad) -> hover -> lands, doors open -> boarding -> doors shut, lifts off ->
--   climbs away and back into its orbit.
-- Convoy (CONVOY): two HMVs drive in from the east road, stop in the yard, doors open,
--   the squad boards, the convoy loops round the yard and leaves east.

local R = {}

R.BOARD = 6.0        -- seconds on the ground / stopped while the squad boards
R.HIDE_AT = 2.6      -- into boarding: the squad is aboard
R.TELEPORT_AT = 8.2  -- into boarding: teleport (after the departure shot)

local function smooth(a) a = math.clamp(a, 0, 1) return a * a * (3 - 2 * a) end
R.smooth = smooth

---------------------------------------------------------------------------
-- Kestrel
---------------------------------------------------------------------------
-- Heights clear every roof under the rotor (radius 33): measured by R.survey() and stored as
-- Workspace attributes KestrelOrbitH / KestrelRunH, so the route follows the map if it changes.
-- Nov 20: tallest roofs 68 studs above the pad inside the gun-run ring, 93 (HOSHIZORA VISION)
-- inside the orbit. The landing is vertical over the clear pad; lift-off climbs straight up.
R.ORBIT_R, R.ORBIT_W = 175, 0.07
R.RUN_R, R.RUN_W = 64, 0.30
local function orbitH() return workspace:GetAttribute("KestrelOrbitH") or 110 end
local function runH() return workspace:GetAttribute("KestrelRunH") or 82 end

-- edit-time: measure the roofs round the LZ and store safe heights (call after rebuilding the map)
function R.survey(exclude)
	local c = R.landed(nil).Position
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = exclude or {}
	local function maxRoof(r0, r1)
		local best = c.Y
		for a = 0, 358, 3 do
			for r = r0, r1, 5 do
				local p = c + Vector3.new(math.cos(math.rad(a)) * r, 0, math.sin(math.rad(a)) * r)
				local hit = workspace:Raycast(Vector3.new(p.X, c.Y + 600, p.Z), Vector3.new(0, -800, 0), rp)
				while hit and hit.Instance.Transparency >= 0.99 and hit.Instance.CanCollide and hit.Instance.Size.Y > 150 do
					local o = hit.Position - Vector3.new(0, 0.05, 0) -- tall invisible map walls don't count
					hit = workspace:Raycast(o, Vector3.new(0, -(o.Y - c.Y + 100), 0), rp)
				end
				if hit and hit.Position.Y > best then best = hit.Position.Y end
			end
		end
		return best - c.Y
	end
	local run = maxRoof(R.RUN_R - 40, R.RUN_R + 40) + 14
	local orbit = math.max(maxRoof(R.ORBIT_R - 40, R.ORBIT_R + 40) + 16, run + 10)
	local pad = maxRoof(0, 36)
	workspace:SetAttribute("KestrelRunH", math.ceil(run))
	workspace:SetAttribute("KestrelOrbitH", math.ceil(orbit))
	return ("run %d, orbit %d, pad clear to %.1f"):format(run, orbit, pad)
end

function R.landed(site)
	-- a Workspace attribute so clients have it even when the LZ is streamed out
	local cf = workspace:GetAttribute("KestrelLanded") or (site and site:GetAttribute("KestrelLanded"))
	if typeof(cf) == "CFrame" then return cf end
	local pad = site and site:FindFirstChild("Pad")
	if pad then return CFrame.new(pad.Position + Vector3.new(0, pad.Size.Y / 2, 0)) end
	return CFrame.new()
end

-- counter-clockwise circle; the centre is on the helicopter's right (door gunner side)
local function circle(c, r, h, w, t, phase, bank)
	local a = t * w + (phase or 0)
	local pos = c + Vector3.new(math.cos(a) * r, h, math.sin(a) * r)
	local tangent = Vector3.new(-math.sin(a), 0, math.cos(a))
	return CFrame.lookAt(pos, pos + tangent) * CFrame.Angles(math.rad(-5), 0, math.rad(-(bank or 14)))
end

local function lerp(a, b, k) return a:Lerp(b, k) end

-- returns cf, phase, doors (0 shut .. 1 open)
function R.kestrel(point, site, t)
	local landed = R.landed(site)
	local c = landed.Position
	local OH, RH = orbitH(), runH()
	local function orbit(tt) return circle(c, R.ORBIT_R, OH, R.ORBIT_W, tt, 0, 12) end
	local function run(tt) return circle(c, R.RUN_R, RH, R.RUN_W, tt, 0, 22) end
	local hover = landed + Vector3.new(0, RH, 0) -- high over the pad; the landing is vertical
	local state = point and point:GetAttribute("State")
	local calledAt = point and point:GetAttribute("CalledAt") or 0
	local endsAt = point and point:GetAttribute("EndsAt") or 0
	local departed = point and point:GetAttribute("DepartedAt") or -math.huge
	if state == "Calling" then
		local T = math.max(endsAt - calledAt, 26)
		local e = t - calledAt
		local inEnd, runEnd, hovEnd, landEnd = T - 24, T - 12, T - 8, T - 2.5
		if e < inEnd then
			return lerp(orbit(t), run(t), smooth(e / inEnd)), "inbound", 0
		elseif e < runEnd then
			return run(t), "gunrun", 0
		elseif e < hovEnd then
			return lerp(run(calledAt + runEnd), hover, smooth((e - runEnd) / (hovEnd - runEnd))), "descend", 0
		elseif e < landEnd then
			return lerp(hover, landed, smooth((e - hovEnd) / (landEnd - hovEnd))), "descend", 0
		else
			return landed, "landed", smooth((e - landEnd) / 1.6)
		end
	elseif state == "Boarding" or (t < departed) then
		return landed, "landed", 1
	elseif t - departed < 22 then
		local d = t - departed
		if d < 1.4 then
			return landed, "liftoff", 1 - smooth(d / 1.2)
		elseif d < 6.5 then
			-- straight up out of the streets
			local k = smooth((d - 1.4) / 5.1)
			return lerp(landed, hover, k) * CFrame.Angles(math.rad(-9) * smooth((d - 4.5) / 2), 0, 0), "liftoff", 0
		else
			local k = smooth((d - 6.5) / 15.5)
			-- nose down and away above the roofs, climbing to the orbit, then ease into it
			local away = hover * CFrame.new(0, (OH - RH) * k, -170 * k) * CFrame.Angles(math.rad(-9) * (1 - k), 0, 0)
			return lerp(away, orbit(t), smooth((d - 11) / 11)), "outbound", 0
		end
	end
	return orbit(t), "orbit", 0
end

---------------------------------------------------------------------------
-- Convoy
---------------------------------------------------------------------------
R.CONVOY_GAP = 27        -- studs between the two HMVs
R.CONVOY_ARRIVE = 19     -- seconds from the base camp's motor pool to the stop
R.CONVOY_Y = 3
-- one route (Nov 21: it starts and ends in the JGSDF base camp east of the perimeter, so the
-- convoy is seen rolling out of the camp gate): out of the motor pool, in through the gate, stop,
-- loop round the yard, back out of the same gate into the camp
local WAY = {
	Vector3.new(566, 0, 234), Vector3.new(530, 0, 228), Vector3.new(500, 0, 220),
	-- in through the JGSDF gate in the east perimeter (x 440), north lane
	Vector3.new(478, 0, 218), Vector3.new(440, 0, 218), Vector3.new(390, 0, 218), Vector3.new(336, 0, 216),
	Vector3.new(300, 0, 214), -- (stop for the lead vehicle: index 8)
	-- round the yard and back out of the same gate, south lane
	Vector3.new(270, 0, 208), Vector3.new(252, 0, 190), Vector3.new(258, 0, 168), Vector3.new(284, 0, 158),
	Vector3.new(322, 0, 168), Vector3.new(362, 0, 196), Vector3.new(400, 0, 204), Vector3.new(440, 0, 204), Vector3.new(478, 0, 204),
	Vector3.new(510, 0, 198), Vector3.new(540, 0, 192), Vector3.new(572, 0, 190),
}
R.GATE_X = math.huge -- the camp is part of the scene now: the convoy is drawn all the way
local STOP_INDEX = 8

-- dense samples along a Catmull-Rom spline through WAY
local samples, cum = {}, {}
do
	local function cr(p0, p1, p2, p3, u)
		local u2, u3 = u * u, u * u * u
		return 0.5 * ((2 * p1) + (-p0 + p2) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u2 + (-p0 + 3 * p1 - 3 * p2 + p3) * u3)
	end
	local n = #WAY
	local total = 0
	local last
	R.STOP_S = 0
	for i = 1, n - 1 do
		local p0, p1, p2, p3 = WAY[math.max(i - 1, 1)], WAY[i], WAY[i + 1], WAY[math.min(i + 2, n)]
		local steps = math.max(4, math.ceil((p2 - p1).Magnitude / 2))
		for k = 0, steps - 1 do
			local p = cr(p0, p1, p2, p3, k / steps)
			if last then total += (p - last).Magnitude end
			table.insert(samples, p)
			table.insert(cum, total)
			last = p
		end
		if i + 1 == STOP_INDEX then R.STOP_S = total + (WAY[i + 1] - last).Magnitude end
	end
	total += (WAY[n] - last).Magnitude
	table.insert(samples, WAY[n])
	table.insert(cum, total)
	R.ROUTE_LEN = total
end

local function at(s)
	s = math.clamp(s, 0, R.ROUTE_LEN)
	local lo, hi = 1, #cum
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if cum[mid] <= s then lo = mid else hi = mid end
	end
	local seg = cum[hi] - cum[lo]
	local k = seg > 0 and (s - cum[lo]) / seg or 0
	return samples[lo]:Lerp(samples[hi], k)
end

function R.routeCF(s)
	local p = at(s)
	local ahead = at(s + 3)
	local behind = at(s - 3)
	local dir = ahead - behind
	dir = Vector3.new(dir.X, 0, dir.Z)
	if dir.Magnitude < 0.01 then dir = Vector3.new(-1, 0, 0) end
	local pos = Vector3.new(p.X, R.CONVOY_Y, p.Z)
	return CFrame.lookAt(pos, pos + dir.Unit)
end

-- distance along the route for the lead vehicle; returns s, phase, doors, visible
function R.convoy(point, t)
	local state = point and point:GetAttribute("State")
	local endsAt = point and point:GetAttribute("EndsAt") or 0
	local departed = point and point:GetAttribute("DepartedAt") or -math.huge
	local stop = R.STOP_S
	if state == "Calling" then
		local startAt = endsAt - R.CONVOY_ARRIVE - 2
		if t < startAt then return 0, "away", 0, false end
		local u = math.clamp((t - startAt) / R.CONVOY_ARRIVE, 0, 1)
		local eased = 1 - (1 - u) * (1 - u) * (1 - u) -- fast in, brakes to the stop
		local doors = t > endsAt - 1.5 and smooth((t - (endsAt - 1.5)) / 1.2) or 0
		return stop * eased, u < 1 and "arriving" or "stopped", doors, true
	elseif state == "Boarding" or t < departed then
		return stop, "stopped", 1, true
	elseif t - departed < 20 then
		local d = t - departed
		if d < 1.2 then return stop, "stopped", 1 - smooth(d / 1.0), true end
		local dd = d - 1.2
		local accel = 9
		local vmax = 34
		local tAcc = vmax / accel
		local s = dd < tAcc and 0.5 * accel * dd * dd or 0.5 * accel * tAcc * tAcc + vmax * (dd - tAcc)
		return stop + s, "leaving", 0, stop + s < R.ROUTE_LEN - 4
	end
	return 0, "away", 0, false
end

-- where the squad runs to while boarding (world positions)
function R.boardTargets(point, site)
	if point.Name == "EvacLZ" then
		local cf = R.landed(site)
		return { (cf * CFrame.new(-7.6, 0, -12.8)).Position, (cf * CFrame.new(7.6, 0, -12.8)).Position }
	else
		local out = {}
		for _, s in ipairs({ R.STOP_S, R.STOP_S - R.CONVOY_GAP }) do
			local cf = R.routeCF(s)
			table.insert(out, (cf * CFrame.new(-7, 0, 1)).Position)
			table.insert(out, (cf * CFrame.new(7, 0, 1)).Position)
			table.insert(out, (cf * CFrame.new(0, 0, 12.8)).Position)
		end
		return out
	end
end

return R
