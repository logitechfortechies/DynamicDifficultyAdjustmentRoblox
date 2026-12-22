--!nocheck
-- VehicleDrive (shared, Dec 22 2026): how the HMV drives. One step of physics on whoever owns the truck: the driver's
-- machine (VehicleClient), or the server while it rolls to a stop with nobody at the wheel (VehicleService).
--   * four springs with dampers and anti-roll bars: it dives under braking and leans in corners;
--   * an engine with a torque curve through an automatic gearbox: it pulls hard in first, runs out of breath in
--     fourth, holds itself back when you lift off, and kicks down when you floor it;
--   * tyres with a limit that depends on the surface and on the weight on each wheel. Brake, steer and engine share
--     that limit: ask for too much and they slide. The handbrake locks the rear pair, so the tail comes round;
--   * no fuel (EngineStalled) or a wrecked hull: the engine is dead, but it still rolls, steers and brakes.
-- VehicleDrive.info(model)                         -> the truck's record (wheels, state), or nil while it streams in
-- VehicleDrive.step(c, dt, throttle, steer, hand)  -> one step; c.rpm, c.gear, c.slip, c.speed, c.braking are left on it
-- VehicleDrive.guess(speed, tier)                  -> gear, rpm for somebody else's truck (sound and dials)
local Tune = require(script.Parent:WaitForChild("VehicleTune"))
local D = {}
local cache = setmetatable({}, { __mode = "k" })

function D.info(m)
	local c = cache[m]
	if c then return c end
	local ch = m:FindFirstChild("Chassis")
	local toVeh = ch and ch:GetAttribute("ChToVeh")
	if not ch or not toVeh then return nil end
	c = { model = m, ch = ch, toVeh = toVeh, wheels = {}, doors = {}, steer = 0, gear = 1, rpm = Tune.IDLE, shift = 0, slip = 0, speed = 0, braking = false }
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { m }
	rp.RespectCanCollide = true
	c.ray = rp
	for _, mo in ipairs(ch:GetChildren()) do
		if mo:IsA("Motor6D") and mo.Part1 then
			local pm = mo.Part1.Parent
			local kind = pm:GetAttribute("Kind")
			if kind == "wheel" then
				local p = (toVeh:Inverse() * mo.C0).Position -- wheel centre in vehicle space
				table.insert(c.wheels, { motor = mo, x = p.X, z = p.Z, r = pm:GetAttribute("Radius") or 1.86,
					front = pm:GetAttribute("Front") == true, axis = pm:GetAttribute("Axis") or Vector3.new(-1, 0, 0), spin = 0, dy = 0 })
			elseif kind == "hinge" then
				table.insert(c.doors, { motor = mo, name = pm.Name, angle = math.rad(pm:GetAttribute("Angle") or 70) })
			end
		end
	end
	c.seat = m:FindFirstChild("Seats") and m.Seats:FindFirstChild("DriveSeat")
	if #c.wheels < 4 then return nil end
	cache[m] = c
	return c
end

local function torque(rpm)
	local t = Tune.TORQUE
	for i = 2, #t do
		if rpm <= t[i][1] then
			local a, b = t[i - 1], t[i]
			return a[2] + (b[2] - a[2]) * (rpm - a[1]) / (b[1] - a[1])
		end
	end
	return 0
end
local function speedMul(c)
	local tier = c.model:GetAttribute("EngineTier") or 0
	return (1 + tier * Tune.TIER_SPEED) * (workspace:GetAttribute("HMV_SpiritActive") == true and 1.28 or 1)
end
function D.dead(c)
	return c.model:GetAttribute("EngineStalled") == true or (c.model:GetAttribute("HullHP") or 1) <= 0
end
function D.guess(speed, tier)
	local v = math.abs(speed) / (1 + (tier or 0) * Tune.TIER_SPEED)
	for g, r in ipairs(Tune.GEARS) do
		local rpm = v * r * Tune.RPM_PER_SPEED
		if rpm < Tune.SHIFT_UP or g == #Tune.GEARS then return g, math.clamp(rpm, Tune.IDLE, Tune.REDLINE) end
	end
end
function D.surface(mat)
	return Tune.SURFACE[mat.Name] or Tune.OTHER
end

function D.step(c, dt, thr, steer, hand)
	local ch = c.ch
	if ch.Anchored then return end
	local mass = ch.AssemblyMass
	local g = workspace.Gravity
	local frame = ch.CFrame * c.toVeh
	local up, fwd = frame.UpVector, frame.LookVector
	local vel = ch.AssemblyLinearVelocity
	local v = vel:Dot(fwd)
	local av = math.abs(v)
	local mul = speedMul(c)
	c.speed = v

	-- the wheels on the ground first: springs, and what they stand on
	local share = mass / #c.wheels
	local k = share * g / Tune.REST_COMP
	local damp = Tune.DAMP * 2 * math.sqrt(k * share)
	local L0 = Tune.MOUNT_Y + Tune.REST_COMP
	local grounded, grip, extra = 0, 0, 0
	local axle = { [true] = {}, [false] = {} }
	for _, w in ipairs(c.wheels) do
		local mount = frame * Vector3.new(w.x, Tune.MOUNT_Y, w.z)
		local hit = workspace:Raycast(mount, -up * (Tune.MOUNT_Y + Tune.TRAVEL), c.ray)
		w.hit = hit
		w.comp = hit and L0 - (hit.Position - mount).Magnitude or -Tune.TRAVEL
		w.mount = mount
		if hit then
			grounded += 1
			local s = D.surface(hit.Material)
			w.grip = s[1]
			grip += s[1]
			extra += s[2]
		end
		table.insert(axle[w.front], w)
	end
	if grounded > 0 then grip /= grounded extra /= grounded else grip = 1 end
	c.grip = grip

	-- steering: a quick hand at walking speed, small careful angles at speed (what the tyres can actually hold)
	local lim = math.atan(Tune.WHEELBASE * Tune.TYRE * math.max(grip, 0.45) * 1.15 / math.max(v * v, 1))
	local maxSteer = math.clamp(lim, Tune.STEER_MIN, Tune.STEER_MAX)
	local want = steer * maxSteer
	local rate = (math.abs(want) < math.abs(c.steer) or want * c.steer < 0) and Tune.STEER_BACK or Tune.STEER_RATE
	local stepA = rate * Tune.STEER_MAX * dt * (0.35 + 0.65 * maxSteer / Tune.STEER_MAX)
	c.steer += math.clamp(want - c.steer, -stepA, stepA)

	-- pedals: down against the way it rolls is the brake; reverse only once it has stopped
	local dead = D.dead(c)
	local brake = 0
	local gas = 0
	if thr ~= 0 then
		if v * thr < -1.5 then brake = math.abs(thr) else gas = math.abs(thr) end
	end
	c.braking = brake > 0 or hand

	-- gearbox
	c.shift = math.max(0, c.shift - dt)
	local reverse = thr < 0 and brake == 0
	if reverse then c.gear = -1 elseif c.gear == -1 and (thr > 0 or av < 0.5) then c.gear = 1 end
	local ratio = c.gear == -1 and Tune.REVERSE or Tune.GEARS[c.gear]
	local road = av * ratio * Tune.RPM_PER_SPEED / mul
	if c.gear > 0 and c.shift <= 0 then
		local down = gas > 0.9 and Tune.KICKDOWN or Tune.SHIFT_DOWN
		if road > Tune.SHIFT_UP and c.gear < #Tune.GEARS and brake == 0 then
			c.gear += 1 c.shift = Tune.SHIFT_TIME
		elseif c.gear > 1 and road < down and av * Tune.GEARS[c.gear - 1] * Tune.RPM_PER_SPEED / mul < Tune.SHIFT_UP - 250 then
			c.gear -= 1 c.shift = Tune.SHIFT_TIME * 0.7
		end
		ratio = Tune.GEARS[c.gear]
		road = av * ratio * Tune.RPM_PER_SPEED / mul
	end
	-- the converter lets the engine rev above the wheels when pulling away
	local flare = gas * math.max(0, 1500 - road) * 0.8
	local target = dead and 0 or math.max(Tune.IDLE, road + flare)
	if c.shift > 0 then target *= 0.82 end
	c.rpm += (target - c.rpm) * math.min(1, dt * 9)
	local push = 0
	if not dead and gas > 0 and c.shift <= 0 then
		push = gas * Tune.POWER * ratio * torque(math.max(c.rpm, Tune.IDLE)) * mul * mul
		if reverse then push = av < Tune.MAX_REVERSE and -push or 0 end
	end
	-- everything that slows it: engine braking, rolling, air, soft ground
	local slow = Tune.ROLL_DRAG + extra + Tune.AIR_DRAG * v * v
	if gas == 0 and not dead then slow += Tune.ENGINE_BRAKE * ratio end
	c.push = push

	local slip = 0
	for _, pair in pairs(axle) do
		local a, b = pair[1], pair[2]
		local diff = a and b and (a.comp - b.comp) * Tune.ANTIROLL or 0
		for i, w in ipairs(pair) do
			local hit = w.hit
			w.slide = false
			if hit then
				local mount = w.mount
				local vUp = ch:GetVelocityAtPosition(mount):Dot(up)
				local F = math.max(k * (w.comp + (i == 1 and diff or -diff)) - damp * vUp, 0)
				ch:ApplyImpulseAtPosition(up * F * dt, hit.Position)
				-- the tyre's own directions on this ground
				local wf = fwd
				if w.front then wf = CFrame.fromAxisAngle(up, -c.steer):VectorToWorldSpace(fwd) end
				local n = hit.Normal
				wf = wf - n * wf:Dot(n)
				if wf.Magnitude < 1e-3 then wf = fwd end
				wf = wf.Unit
				local wr = wf:Cross(n).Unit
				local pv = ch:GetVelocityAtPosition(hit.Position)
				local vlat, vlg = pv:Dot(wr), pv:Dot(wf)
				-- what this tyre can hold: the surface, times the weight that is on it right now
				local load = math.clamp(F / (share * g), 0, 1.8)
				local hold = Tune.TYRE * w.grip * load
				-- along: all four drive; the brakes work harder in front; the handbrake is the rear pair
				local along = push
				local stopping = brake * Tune.BRAKE * (w.front and 1.25 or 0.75)
				local locked = false
				if hand and not w.front then stopping = math.max(stopping, Tune.HANDBRAKE * 2) locked = av > 3 end
				stopping = math.min(stopping, locked and math.huge or hold * 0.93) + slow -- no lock-up on the pedal
				local stopA = -math.clamp(vlg / dt, -stopping, stopping)
				along += stopA
				-- sideways: take the slide out, as long as the tyre holds
				local side = -vlat * Tune.SIDE
				if av < 6 then side = -math.clamp(vlat * 20, -hold * 2, hold * 2) end
				if locked then hold *= 0.42 end
				local ask = math.sqrt(along * along + side * side)
				if ask > hold and ask > 0 then
					local f = hold * (av > 6 and Tune.SLIDE + (1 - Tune.SLIDE) * hold / ask or 1) / ask
					along, side = along * f, side * f
					w.slide = av > 6
					slip = math.max(slip, math.clamp((ask - hold) / hold, 0, 1))
				end
				-- gravity is five times real here, so take most of a hill's pull away: a climb is a climb, not a wall
				local hill = -Vector3.yAxis * g
				hill = hill - n * hill:Dot(n)
				local help = -hill * 0.8
				if gas == 0 and av < 2 then help = -hill end -- parked on a slope with the foot off: it stays
				ch:ApplyImpulseAtPosition((wf * along + wr * side + help) * share * dt, hit.Position + up * 0.55)
			end
		end
	end
	c.slip += (slip - c.slip) * math.min(1, dt * 10)
	-- damp roll / pitch spin (keeps it planted over kerbs); steady the nose when slow
	local spin = ch.AssemblyAngularVelocity
	local yaw = spin:Dot(up)
	local tilt = spin - up * yaw
	local kd = math.min(1, Tune.ANG_DAMP * dt)
	if grounded == 0 then kd *= 0.3 end
	ch.AssemblyAngularVelocity = up * yaw * (1 - (av < 4 and kd or 0)) + tilt * (1 - kd)
end

return D
