-- VehicleTune (shared): the HMV's numbers. Studs and seconds; 4 studs = 1 metre; the clock shows studs/s x 1.15 as km/h.
-- (Dec 22 2026) a real drivetrain: engine torque curve, automatic gearbox, tyres that can let go. See VehicleDrive.
return {
	-- suspension
	MOUNT_Y = 3.6,        -- suspension top above the ground point (vehicle space)
	REST_COMP = 0.95,     -- spring compression at rest: softer than before, so it dives and leans
	TRAVEL = 1.35,        -- how far a wheel can drop below rest
	DAMP = 0.46,          -- fraction of critical damping
	ANTIROLL = 0.35,      -- how much of the left / right difference each axle takes out
	ANG_DAMP = 2.0,       -- roll / pitch spin damping (1/s)
	WHEELBASE = 13.2,
	-- engine and gearbox (a turbo diesel: strong low down, done at 3600)
	IDLE = 700, REDLINE = 3600,
	TORQUE = { { 0, 0.55 }, { 700, 0.72 }, { 1400, 0.96 }, { 2000, 1 }, { 2800, 0.95 }, { 3600, 0.78 }, { 3900, 0 } },
	GEARS = { 3.1, 1.85, 1.25, 0.92 }, REVERSE = 2.9,
	RPM_PER_SPEED = 39.1, -- rpm = speed x gear x this
	POWER = 8.4,          -- studs/s2 per unit of gear ratio at full torque
	SHIFT_UP = 3250, SHIFT_DOWN = 1500, KICKDOWN = 2100, SHIFT_TIME = 0.32,
	ENGINE_BRAKE = 1.5,   -- studs/s2 per unit of gear ratio with the pedal up
	ROLL_DRAG = 0.8, AIR_DRAG = 6.6e-4,
	MAX_SPEED = 88,       -- about 100 km/h on the clock
	MAX_REVERSE = 26,
	TIER_SPEED = 0.14,    -- per engine upgrade (Highway mechanic)
	-- brakes and tyres (studs/s2 the tyres can hold)
	BRAKE = 52, HANDBRAKE = 30,
	TYRE = 48,
	SIDE = 14,            -- how fast sideways slide is taken out while the tyres hold (1/s)
	SLIDE = 0.78,         -- what is left of the grip once they let go
	SURFACE = {           -- grip, and extra drag off the road
		Asphalt = { 1, 0 }, Concrete = { 1, 0 }, Pavement = { 0.98, 0 }, Cobblestone = { 0.88, 0.6 }, Brick = { 0.9, 0.4 },
		Grass = { 0.62, 3.2 }, LeafyGrass = { 0.6, 3.6 }, Ground = { 0.6, 3 }, Mud = { 0.42, 6 }, Sand = { 0.5, 6 },
		Snow = { 0.36, 3 }, Ice = { 0.18, 0.4 }, Glacier = { 0.2, 0.4 }, Rock = { 0.75, 2 }, Slate = { 0.8, 1.2 },
	},
	OTHER = { 0.92, 0.3 },
	-- steering
	STEER_MAX = math.rad(34), STEER_MIN = math.rad(3.2),
	STEER_RATE = 2.6, STEER_BACK = 4.2, -- 1/s of full lock
	RUNOVER_SPEED = 24,   -- studs/s before hitting an anomaly hurts it
	NOISE_BASE = 70,      -- engine noise radius (+ speed)
}
