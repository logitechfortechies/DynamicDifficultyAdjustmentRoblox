--!strict
-- MoveCore (ReplicatedStorage.HorrorGame.Modules, all places: keep identical) - Dec 23 2026
-- How a body gets up to speed, turns and stops. RECameraController feeds it the wanted direction
-- every frame and gives the result to Humanoid:Move. Nothing in here touches an Instance, so it can
-- be tested on its own (MoveCore.selfTest()).
--
-- Before this, the character was at full speed on the first frame and dead still on the last one,
-- ran as fast backwards as forwards, and could spin round at a full sprint without losing a step.
--   * speeds build up and bleed off (a walk in ~0.25 s, a full sprint in ~0.8 s, a stop in 0.2-0.4 s)
--   * walking backwards and sideways is slower than walking forwards
--   * the faster you run, the wider you turn; doubling back plants a foot first ("plant")
--   * a long sprint winds you: the last bit of speed goes and your aim gets heavier (breath, 0..1)
--   * landing from a real drop costs you your run for a moment
local M = {}

M.CFG = {
	StrafeFactor = 0.90,  -- sideways, of the forward walk
	BackFactor = 0.78,    -- backwards
	WalkAccel = 52,       -- studs/s2
	SprintAccel = 13,     -- the part above walking speed
	CrouchAccel = 34,
	EaseDown = 30,        -- slowing to a lower speed while still moving (sprint -> walk, aiming)
	Brake = 62,           -- letting go of the keys
	SprintBrake = 50,
	PlantBrake = 118,     -- foot down before doubling back
	PlantMinSpeed = 11,
	PlantAngle = math.rad(112),
	TurnSlow = math.rad(1080), -- how fast the direction of travel can swing, slow / at a sprint
	TurnFast = math.rad(330),
	WindUpTime = 11,      -- seconds of sprint until winded
	RecoverTime = 6,
	WindedSprint = 0.88,  -- sprint speed left when winded
	LandSlow = 0.55,      -- speed kept on a hard landing
	LandTime = 0.28,
}

export type State = {
	vx: number, vz: number,
	speed: number,
	breath: number,
	plantUntil: number, plantAt: number,
	landUntil: number,
	blockedFor: number,
	cap: number,
	event: string?,
}

function M.new(): State
	return { vx = 0, vz = 0, speed = 0, breath = 0, plantUntil = 0, plantAt = -10, landUntil = 0, blockedFor = 0, cap = 0, event = nil }
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

-- share of the forward speed you get for walking at `ang` radians off the way you face
function M.directional(ang: number): number
	local a = math.abs(wrap(ang))
	local s, b = M.CFG.StrafeFactor, M.CFG.BackFactor
	if a <= math.pi / 2 then
		local t = a / (math.pi / 2)
		return 1 + (s - 1) * t * t
	end
	local t = (a - math.pi / 2) / (math.pi / 2)
	return s + (b - s) * t
end

export type Input = {
	now: number,
	dirX: number, dirZ: number,   -- wanted direction in the world (any length; 0 = let go)
	strength: number?,            -- 0..1, how far a stick is pushed
	faceYaw: number,              -- the way the body faces (yaw, as in CFrame.Angles(0, yaw, 0))
	walk: number, sprint: number, crouch: number,
	sprinting: boolean, crouching: boolean,
	limit: number?,               -- multiplier from aiming, carrying, being hurt...
	real: number?,                -- the speed the body really has (nil = trust ours)
	rooted: boolean?,             -- grabbed, kicking, Heat Action: no walking at all
}

-- advances the state and returns: direction x, z (unit or 0), share of `cap` to move at, cap (WalkSpeed)
function M.step(st: State, dt: number, i: Input): (number, number, number, number)
	local C = M.CFG
	dt = math.clamp(dt, 0, 0.1)
	st.event = nil
	local len = math.sqrt(i.dirX * i.dirX + i.dirZ * i.dirZ)
	local moving = len > 0.01 and not i.rooted
	local sprinting = i.sprinting and moving and not i.crouching

	-- breath
	if sprinting and st.speed > i.walk then
		st.breath = math.min(1, st.breath + dt / C.WindUpTime)
	else
		st.breath = math.max(0, st.breath - dt / C.RecoverTime)
	end

	-- a wall (or a grab) has stopped the body: don't keep the run stored up behind it
	if i.real and st.speed > 3 and i.real < st.speed * 0.35 then
		st.blockedFor += dt
		if st.blockedFor > 0.12 then
			local k = math.max(i.real, 1.5) / st.speed
			st.vx *= k; st.vz *= k; st.speed *= k
		end
	else
		st.blockedFor = 0
	end

	if i.rooted then
		st.vx, st.vz, st.speed = 0, 0, 0
	elseif moving then
		local dx, dz = i.dirX / len, i.dirZ / len
		local want: number
		if i.crouching then
			want = i.crouch
		elseif sprinting then
			local w = math.clamp((st.breath - 0.6) / 0.4, 0, 1)
			want = i.sprint * (1 + (C.WindedSprint - 1) * w * w * (3 - 2 * w))
		else
			want = i.walk
		end
		if not sprinting then
			-- facing: forward is (-sin, -cos) of the yaw
			local fx, fz = -math.sin(i.faceYaw), -math.cos(i.faceYaw)
			want *= M.directional(math.acos(math.clamp(dx * fx + dz * fz, -1, 1)))
		end
		want *= math.clamp(i.strength or 1, 0.2, 1) * (i.limit or 1)
		if i.now < st.landUntil then want = math.min(want, i.walk * 0.7) end

		if st.speed < 0.4 then
			-- first step: straight into the wanted direction
			st.vx, st.vz = dx * 0.4, dz * 0.4
			st.speed = 0.4
			st.event = "start"
		end
		local cur = math.atan2(st.vx, st.vz)
		local off = wrap(math.atan2(dx, dz) - cur)
		if math.abs(off) > C.PlantAngle and st.speed > C.PlantMinSpeed and i.now >= st.plantUntil then
			st.plantUntil = i.now + 0.10 + 0.006 * st.speed
			if i.now - st.plantAt > 0.5 then st.event = "plant" end
			st.plantAt = i.now
		end
		if i.now < st.plantUntil and math.abs(off) > C.PlantAngle * 0.8 then
			-- braking on the planted foot, still going the old way
			st.speed = math.max(0, st.speed - C.PlantBrake * dt)
			if st.speed < 1.5 then
				st.plantUntil = 0
				cur = math.atan2(dx, dz)
			end
		else
			local f = math.clamp(st.speed / math.max(1, i.sprint), 0, 1)
			local rate = C.TurnSlow + (C.TurnFast - C.TurnSlow) * f * f
			cur += math.clamp(off, -rate * dt, rate * dt)
			if st.speed < want then
				local acc = i.crouching and C.CrouchAccel or (st.speed < i.walk and C.WalkAccel or C.SprintAccel)
				if st.speed >= i.walk and sprinting then
					-- the last few studs/s come harder than the first
					acc *= 1.5 - 0.9 * math.clamp((st.speed - i.walk) / math.max(0.1, i.sprint - i.walk), 0, 1)
				end
				st.speed = math.min(want, st.speed + acc * dt)
			else
				st.speed = math.max(want, st.speed - C.EaseDown * dt)
			end
		end
		st.vx, st.vz = math.sin(cur) * st.speed, math.cos(cur) * st.speed
	elseif st.speed > 0 then
		local fast = st.speed > i.walk + 1
		if fast and st.cap > i.walk + 1 then st.event = "brake" end
		local new = math.max(0, st.speed - (fast and C.SprintBrake or C.Brake) * dt)
		local k = st.speed > 0 and new / st.speed or 0
		st.vx *= k; st.vz *= k; st.speed = new
		if new <= 0 then st.event = "stop" end
	end

	-- WalkSpeed only ever takes one of the three gears (the server hears about every change), and the
	-- share of it that we move at does the smoothing. The two extra studs keep it off the edge.
	local need = st.speed
	local cap = i.crouch
	if need > i.crouch + 0.01 or not i.crouching then cap = i.walk end
	if need > i.walk + 0.01 or (sprinting and need > i.walk - 0.5) then cap = i.sprint end
	st.cap = cap
	if st.speed < 0.05 then return 0, 0, 0, cap end
	return st.vx / st.speed, st.vz / st.speed, math.clamp(st.speed / math.max(0.1, cap), 0, 1), cap
end

-- landed after falling for `airTime` seconds at `fall` studs/s
function M.land(st: State, now: number, airTime: number, fall: number)
	if airTime < 0.4 and fall < 32 then return end
	local hard = math.clamp((fall - 28) / 50, 0.25, 1)
	st.landUntil = now + M.CFG.LandTime * (0.6 + hard)
	local k = 1 + (M.CFG.LandSlow - 1) * hard
	st.vx *= k; st.vz *= k; st.speed *= k
end

-- quick numbers check: returns a list of problems (empty = fine)
function M.selfTest(): { string }
	local bad: { string } = {}
	local function run(st: State, t0: number, seconds: number, over: any): number
		local dt = 1 / 60
		local t = t0
		for _ = 1, math.floor(seconds / dt + 0.5) do
			t += dt
			local inp: any = { now = t, dirX = 0, dirZ = -1, faceYaw = 0, walk = 13, sprint = 19, crouch = 6, sprinting = false, crouching = false }
			for k, v in over do inp[k] = v end
			M.step(st, dt, inp)
		end
		return t
	end
	local function expect(name: string, v: number, lo: number, hi: number)
		if v < lo or v > hi then table.insert(bad, ("%s = %.2f (wanted %.2f to %.2f)"):format(name, v, lo, hi)) end
	end
	local st = M.new()
	local t = run(st, 0, 0.1, {})
	expect("walk after 0.1 s", st.speed, 3, 8)
	t = run(st, t, 0.4, {})
	expect("walk after 0.5 s", st.speed, 12.9, 13.1)
	t = run(st, t, 0.3, { sprinting = true })
	expect("sprint after 0.3 s", st.speed, 15, 18.5)
	t = run(st, t, 1.0, { sprinting = true })
	expect("sprint after 1.3 s", st.speed, 18.9, 19.1)
	expect("sprint gear", st.cap, 19, 19)
	t = run(st, t, 0.2, { dirZ = 0 })
	expect("0.2 s after letting go of a sprint", st.speed, 6, 11)
	t = run(st, t, 0.4, { dirZ = 0 })
	expect("stopped", st.speed, 0, 0.01)
	t = run(st, t, 1, { dirZ = 1 })
	expect("backwards", st.speed, 10, 10.3)
	t = run(st, t, 1, { dirZ = 0, dirX = 1 })
	expect("sideways", st.speed, 11.5, 11.9)
	t = run(st, t, 1.5, { sprinting = true })
	t = run(st, t, 0.1, { sprinting = true, dirZ = 1 })
	expect("doubling back at a sprint, 0.1 s in", st.speed, 0, 11)
	t = run(st, t, 1.2, { sprinting = true, dirZ = 1 })
	expect("running the other way", st.vz, 17, 19.1)
	t = run(st, t, 14, { sprinting = true, dirZ = 1 })
	expect("winded sprint", st.speed, 16.5, 17)
	t = run(st, t, 0.6, { crouching = true })
	expect("crouch", st.speed, 5.9, 6.05)
	t = run(st, t, 0.1, { rooted = true })
	expect("rooted", st.speed, 0, 0)
	return bad
end

return M
