--!nocheck
-- VehicleDrive (shared, Dec 22 2026): how the HMV drives. One step of physics on whoever owns the truck: the driver's
-- machine (VehicleClient), or the server while it rolls to a stop with nobody at the wheel (VehicleService).
--   * four springs with dampers and anti-roll bars: it dives under braking and leans in corners;
--   * an engine with a torque curve through an automatic gearbox: it pulls hard in first, runs out of breath in
--     fourth, holds itself back when you lift off, and kicks down when you floor it;
--   * tyres with a limit that depends on the surface and on the weight on each wheel. Brake, steer and engine share
--     that limit: ask for too much and they slide. The handbrake locks the rear pair, so the tail comes round;
--   * no fuel (EngineStalled) or a wrecked hull: the engine is dead, but it still rolls, steers and brakes.
-- (Dec 26 2026) tracks too: a vehicle with the attribute Tracked (VehicleData) steers by running its tracks at different speeds. It turns on
-- the spot, digs its nose in when it brakes, rocks when the big gun fires (VehicleDrive.kick) and does not care about mud.
-- (Jan 1 2027) and eight or six wheels (attribute Wheeled): the same hull on springs, but it has to roll to turn. Tyres shot through: it limps.
-- VehicleDrive.info(model)                         -> the truck's record (wheels, state), or nil while it streams in
-- VehicleDrive.step(c, dt, throttle, steer, hand)  -> one step; c.rpm, c.gear, c.slip, c.speed, c.braking are left on it
-- VehicleDrive.guess(speed, tier)                  -> gear, rpm for somebody else's truck (sound and dials)
local Base = require(script.Parent:WaitForChild("VehicleTune"))
local Data = require(script.Parent:WaitForChild("VehicleData"))
local tunes = {} -- vehicle -> its numbers; what it does not say comes from VehicleTune
local function tuneOf(m)
	local d = Data.of(m)
	if not d then return Base end
	local k = m:GetAttribute("Vehicle") or m.Name
	if not tunes[k] then
		local t = setmetatable(table.clone(d.tune or {}), { __index = Base })
		if t.SURFACE ~= Base.SURFACE then t.SURFACE = setmetatable(table.clone(t.SURFACE), { __index = Base.SURFACE }) end
		tunes[k] = t
	end
	return tunes[k]
end
local D = {}
local cache = setmetatable({}, { __mode = "k" })

function D.info(m)
	local c = cache[m]
	if c then return c end
	local ch = m:FindFirstChild("Chassis")
	local toVeh = ch and ch:GetAttribute("ChToVeh")
	if not ch or not toVeh then return nil end
	local Tune = tuneOf(m)
	local tracked = m:GetAttribute("Tracked") == true
	local wheeled = m:GetAttribute("Wheeled") == true
	c = { model = m, ch = ch, toVeh = toVeh, tune = Tune, tracked = tracked, wheeled = wheeled, data = Data.of(m), wheels = {}, rollers = {}, tracks = {}, doors = {}, steer = 0, gear = 1, rpm = Tune.IDLE, shift = 0, slip = 0, speed = 0, braking = false }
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
			elseif kind == "roller" then
				local p = (toVeh:Inverse() * mo.C0).Position
				local w = { motor = mo, x = p.X, z = p.Z, y = p.Y, r = pm:GetAttribute("Radius") or 1.3, axis = pm:GetAttribute("Axis") or Vector3.new(-1, 0, 0), spin = 0, dy = 0, side = p.X < 0 and "L" or "R", road = pm:GetAttribute("Road") == true, turn = pm:GetAttribute("Steer") }
				table.insert(c.rollers, w)
				if w.road then table.insert(c.wheels, w) end -- the road wheels carry it
			elseif kind == "ramp" then
				table.insert(c.doors, { motor = mo, name = pm.Name, angle = math.rad(pm:GetAttribute("Angle") or 100), axis = pm:GetAttribute("Axis"), ramp = true })
			elseif kind == "hinge" then
				table.insert(c.doors, { motor = mo, name = pm.Name, angle = math.rad(pm:GetAttribute("Angle") or 70) })
			end
		end
	end
	if tracked then
		for _, pm in ipairs(m:GetChildren()) do
			if pm:IsA("Model") and pm:GetAttribute("Kind") == "track" then
				local sd = pm:GetAttribute("Side")
				local t = c.tracks[sd] or { side = sd, x = pm.PrimaryPart and (toVeh:Inverse() * ch.CFrame:Inverse() * pm.PrimaryPart.CFrame).Position.X or 0, pitch = pm:GetAttribute("Pitch") or 0.6, run = 0, show = 1, mesh = {} }
				for _, q in ipairs(pm:GetChildren()) do if q:IsA("MeshPart") then t.mesh[math.floor((pm:GetAttribute("Phase") or 0) * 3 + 0.5) + 1] = q end end
				c.tracks[sd] = t
			end
		end
	end
	if wheeled then for _, sd in ipairs({ "L", "R" }) do local x = 0 for _, w in ipairs(c.wheels) do if w.side == sd then x = w.x end end c.tracks[sd] = { side = sd, x = x, pitch = 1, run = 0, show = 1, mesh = {} } end end
	c.seat = m:FindFirstChild("Seats") and m.Seats:FindFirstChild("DriveSeat")
	if #c.wheels < 4 then return nil end
	if tracked then -- it may still be streaming in: all of it or nothing
		if #c.rollers < (m:GetAttribute("Rollers") or 0) then return nil end
		for _, sd in ipairs({ "L", "R" }) do local t = c.tracks[sd] if not t or not wheeled and not (t.mesh[1] and t.mesh[2] and t.mesh[3]) then return nil end end
	end
	cache[m] = c
	return c
end

local function torque(Tune, rpm)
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
	if c.tracked then return 1 end
	local Tune = c.tune
	local tier = c.model:GetAttribute("EngineTier") or 0
	return (1 + tier * Tune.TIER_SPEED) * (workspace:GetAttribute("HMV_SpiritActive") == true and 1.28 or 1)
end
function D.dead(c)
	return c.model:GetAttribute("EngineStalled") == true or (c.model:GetAttribute("HullHP") or 1) <= 0
end
function D.guess(speed, tier, Tune)
	Tune = Tune or Base
	local v = math.abs(speed) / (1 + (tier or 0) * Tune.TIER_SPEED)
	for g, r in ipairs(Tune.GEARS) do
		local rpm = v * r * Tune.RPM_PER_SPEED
		if rpm < Tune.SHIFT_UP or g == #Tune.GEARS then return g, math.clamp(rpm, Tune.IDLE, Tune.REDLINE) end
	end
end
function D.surface(mat, Tune)
	Tune = Tune or Base
	return Tune.SURFACE[mat.Name] or Tune.OTHER
end

-- the big gun went off: the hull rocks away from it. dir = where the shell went, power = studs/s it takes with it
function D.kick(c, dir, power)
	if not c or c.ch.Anchored then return end
	local up = (c.ch.CFrame * c.toVeh).UpVector
	local flat = dir - up * dir:Dot(up)
	c.ch.AssemblyLinearVelocity -= flat * power
	c.ch.AssemblyAngularVelocity += up:Cross(flat) * -power * 0.2
end

-- (Dec 26) what a wheel may stand on: the world. Not people, bodies, the dead, other vehicles or things lying about. A wheel that
-- "found the road" on top of a body used to throw the whole truck into the air.
local LOOSE = { "Enemies", "Allies", "Neutrals", "Vehicles", "WarGhost", "WarFx", "DestructionFX", "VehicleFX", "GunshipFX", "SpellFx", "Items", "DroppedBags", "HighwayCargo", "BloodFx" }
local function look(c)
	local t = os.clock()
	if t < (c.lookAt or 0) then return end
	c.lookAt = t + 0.7
	local ex = { c.model }
	for _, n in ipairs(LOOSE) do local f = workspace:FindFirstChild(n) if f then ex[#ex + 1] = f end end
	for _, p in ipairs(game:GetService("Players"):GetPlayers()) do if p.Character then ex[#ex + 1] = p.Character end end
	c.ray.FilterDescendantsInstances = ex
end
-- how far a spring is pressed in: a kerb comes in quickly, never all at once
local function press(w, L0, hit, dt, rest, travel)
	local comp = hit and L0 - (hit.Position - w.mount).Magnitude or -travel
	comp = math.min(comp, rest * 2.4, (w.last or comp) + 24 * dt)
	w.last = math.max(comp, -travel)
	return comp
end
-- the end of every step: it can hop, it cannot fly
local function calm(c, dt, grounded)
	local ch = c.ch
	local v = ch.AssemblyLinearVelocity
	c.air = grounded == 0 and (c.air or 0) + dt or 0
	local top = c.tracked and 11 or 17
	local y = v.Y
	if y > top then y = top end
	if c.air > 0.35 and y > -70 then y -= 70 * dt end
	local flat = Vector3.new(v.X, 0, v.Z)
	if flat.Magnitude > 125 then flat = flat.Unit * 125 end
	if y ~= v.Y or flat.X ~= v.X or flat.Z ~= v.Z then ch.AssemblyLinearVelocity = Vector3.new(flat.X, y, flat.Z) end
	local w = ch.AssemblyAngularVelocity
	local up = (ch.CFrame * c.toVeh).UpVector
	local yaw = w:Dot(up)
	local tilt = w - up * yaw
	local lim = c.tracked and 1.6 or 2.6
	if tilt.Magnitude > lim or math.abs(yaw) > 5 then ch.AssemblyAngularVelocity = up * math.clamp(yaw, -5, 5) + (tilt.Magnitude > lim and tilt.Unit * lim or tilt) end
end
-- what is broken on it (ArmourService): 0 = does not work any more
local function broken(c, n) return c.model:GetAttribute("Mod_" .. n) == 0 end
D.broken = broken

local stepTracked
function D.step(c, dt, thr, steer, hand)
	local ch = c.ch
	if ch.Anchored then return end
	look(c)
	if c.tracked then return stepTracked(c, dt, thr, steer, hand) end
	local Tune = c.tune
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
		if hit and hit.Normal:Dot(up) < 0.42 then hit = nil end -- a wall is not a road
		w.hit, w.mount = hit, mount
		w.comp = press(w, L0, hit, dt, Tune.REST_COMP, Tune.TRAVEL)
		if hit then
			grounded += 1
			local s = D.surface(hit.Material, Tune)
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
		push = gas * Tune.POWER * ratio * torque(Tune, math.max(c.rpm, Tune.IDLE)) * mul * mul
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
				local F = math.clamp(k * (w.comp + (i == 1 and diff or -diff)) - damp * math.clamp(vUp, -16, 16), 0, share * g * 2.7)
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
	calm(c, dt, grounded)
end

-- on tracks: the road wheels are the springs, the engine pushes both tracks, steering takes from one and gives to the other
stepTracked = function(c, dt, thr, steer, hand)
	local Tune, ch = c.tune, c.ch
	local mass, g = ch.AssemblyMass, workspace.Gravity
	if mass == math.huge then return end -- parked (anchored): nothing to push yet
	local frame = ch.CFrame * c.toVeh
	local up, fwd, right = frame.UpVector, frame.LookVector, frame.RightVector
	local vel = ch.AssemblyLinearVelocity
	local v = vel:Dot(fwd)
	local av = math.abs(v)
	c.speed = v
	local n = #c.wheels
	local share = mass / n
	local k = share * g / Tune.REST_COMP
	local damp = Tune.DAMP * 2 * math.sqrt(k * share)
	local L0 = Tune.MOUNT_Y + Tune.REST_COMP
	local down, grip, extra = 0, 0, 0
	for _, w in ipairs(c.wheels) do
		local mount = frame * Vector3.new(w.x, Tune.MOUNT_Y, w.z)
		local hit = workspace:Raycast(mount, -up * (Tune.MOUNT_Y + Tune.TRAVEL), c.ray)
		if hit and hit.Normal:Dot(up) < 0.42 then hit = nil end
		w.hit, w.mount = hit, mount
		local comp = press(w, L0, hit, dt, Tune.REST_COMP, Tune.TRAVEL)
		if hit then
			local s = D.surface(hit.Material, Tune)
			down += 1 grip += s[1] extra += s[2]
			local F = math.max(k * comp - damp * math.clamp(ch:GetVelocityAtPosition(mount):Dot(up), -14, 14), 0)
			w.load = math.clamp(F / (share * g), 0, 2)
			ch:ApplyImpulseAtPosition(up * math.min(F, share * g * 3) * dt, hit.Position)
		end
	end
	if down > 0 then grip /= down extra /= down else grip = 1 end
	c.grip = grip

	-- pedals and gearbox (as on wheels)
	local dead = D.dead(c)
	local brake, gas = 0, 0
	if thr ~= 0 then if v * thr < -1.5 then brake = math.abs(thr) else gas = math.abs(thr) end end
	c.braking = brake > 0 or hand
	c.shift = math.max(0, c.shift - dt)
	local reverse = thr < 0 and brake == 0
	if reverse then c.gear = -1 elseif c.gear == -1 and (thr > 0 or av < 0.5) then c.gear = 1 end
	local ratio = c.gear == -1 and Tune.REVERSE or Tune.GEARS[c.gear]
	local road = av * ratio * Tune.RPM_PER_SPEED
	if c.gear > 0 and c.shift <= 0 then
		local low = gas > 0.9 and Tune.KICKDOWN or Tune.SHIFT_DOWN
		if road > Tune.SHIFT_UP and c.gear < #Tune.GEARS and brake == 0 then c.gear += 1 c.shift = Tune.SHIFT_TIME
		elseif c.gear > 1 and road < low and av * Tune.GEARS[c.gear - 1] * Tune.RPM_PER_SPEED < Tune.SHIFT_UP - 200 then c.gear -= 1 c.shift = Tune.SHIFT_TIME * 0.7 end
		ratio = Tune.GEARS[c.gear]
		road = av * ratio * Tune.RPM_PER_SPEED
	end
	-- turning costs the engine as much as pulling away: it growls when it swings round on the spot
	local turning = c.wheeled and 0 or math.abs(steer)
	local flare = math.max(gas, turning * 0.8) * math.max(0, 1500 - road) * 0.9
	local target = dead and 0 or math.max(Tune.IDLE, road + flare)
	if c.shift > 0 then target *= 0.84 end
	c.rpm += (target - c.rpm) * math.min(1, dt * 6)
	local push = 0
	if not dead and gas > 0 and c.shift <= 0 then
		push = gas * Tune.POWER * ratio * torque(Tune, math.max(c.rpm, Tune.IDLE)) * (1 - turning * 0.25)
		if reverse then push = av < Tune.MAX_REVERSE and -push or 0 end
		if broken(c, "Engine") then push *= av < 14 and 0.4 or 0.05 end -- it limps home
	end
	c.steer += math.clamp(steer - c.steer, -3.2 * dt, 3.2 * dt)
	local thrown = broken(c, "TrackL") or broken(c, "TrackR") -- a track lies on the road: it goes nowhere, it can only swing round a little
	if thrown then if c.wheeled then push *= av < 12 and 0.55 or 0.05 else push = 0 end end -- (on eight wheels two flat ones are not the end)
	c.push = push ~= 0 and push or (turning > 0.1 and not dead) and 0.01 or 0
	local up_ = down / n
	-- steering: how fast the hull should come round, and no faster than the tracks can drag it
	local want = dead and 0 or -steer * Tune.TURN / (1 + (av / Tune.TURN_FADE) ^ 1.5) * math.clamp(grip * 1.1, 0.4, 1)
	if c.wheeled then -- the front wheels have to roll before anything turns
		local lock = math.min(av * Tune.LOCK, Tune.TURN)
		want = dead and 0 or -steer * (v < -0.5 and -1 or 1) * lock / (1 + (av / Tune.TURN_FADE) ^ 2) * math.clamp(grip * 1.1, 0.35, 1)
		if av < 1.5 then want = 0 end
	end
	if hand then want *= 0.25 end
	if thrown then want *= c.wheeled and 0.7 or 0.22 end
	local spin = ch.AssemblyAngularVelocity
	local yaw = spin:Dot(up)
	local tilt = spin - up * yaw
	if up_ > 0.25 then
		local a = Tune.TURN_ACC * (want == 0 and 1.8 or 1) * dt * math.min(1, up_ * 1.5)
		yaw += math.clamp(want - yaw, -a, a)
	end
	c.yaw = yaw
	-- along and across
	local slow = Tune.ROLL_DRAG + extra + Tune.AIR_DRAG * v * v + math.abs(yaw) * av * 0.22
	if gas == 0 and not dead then slow += Tune.ENGINE_BRAKE * ratio * math.min(1, av / 6) end
	local stopping = hand and Tune.HANDBRAKE or brake * Tune.BRAKE
	if thrown and not c.wheeled then stopping = math.max(stopping, 24) end
	if thr == 0 and av < 5 then stopping = math.max(stopping, 16) end -- it stands where it stops
	local hold = Tune.TYRE * grip
	local vlat = vel:Dot(right)
	local slide = 0
	for _, w in ipairs(c.wheels) do
		local hit = w.hit
		if hit then
			local nrm = hit.Normal
			local wf = fwd - nrm * fwd:Dot(nrm)
			if wf.Magnitude < 1e-3 then wf = fwd end
			wf = wf.Unit
			local wr = wf:Cross(nrm).Unit
			local lim = hold * math.clamp(w.load or 1, 0.3, 1.5)
			local along = math.clamp(push - math.clamp(v / dt, -(slow + stopping), slow + stopping), -lim, lim)
			local side = math.clamp(-vlat * (av < 5 and 14 or Tune.SIDE), -lim, lim)
			if math.abs(vlat) > 5 then slide = math.max(slide, math.clamp(math.abs(vlat) / 18, 0, 1)) end
			local hill = -Vector3.yAxis * g
			hill = hill - nrm * hill:Dot(nrm)
			local help = -hill * ((gas == 0 and av < 2) and 1 or 0.85)
			-- low on the hull, so it squats when it pulls away and bows when it stops
			ch:ApplyImpulseAtPosition((wf * along + wr * side + help) * share * dt, hit.Position + up * 0.25)
		end
	end
	c.slip += (slide - c.slip) * math.min(1, dt * 10)
	local kd = math.min(1, Tune.ANG_DAMP * dt) * (down == 0 and 0.3 or 1)
	ch.AssemblyAngularVelocity = up * yaw + tilt * (1 - kd)
	calm(c, dt, down)
end

return D
