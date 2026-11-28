-- VehicleTune (shared, Nov 20 2026): handling numbers for the driveable JGSDF HMV.
-- Studs and seconds. The car is a raycast-suspension body: each wheel casts down from its
-- mount; springs hold the chassis up, tyre grip cancels sideways slide, the engine pushes
-- along the (steered) wheel direction. VehicleClient runs it on the driver's machine.
return {
	MOUNT_Y = 3.6,        -- suspension top above the ground point (vehicle space)
	REST_COMP = 0.5,      -- spring compression at rest (studs)
	TRAVEL = 1.2,         -- how far a wheel can drop below rest
	DAMP = 0.42,          -- fraction of critical damping
	MU = 1.15,            -- tyre friction (friction circle)
	GRIP = 14,            -- how fast sideways slide is cancelled (1/s)
	ACCEL = 28,           -- studs/s^2 under full throttle (0-60 in about 2 s)
	BRAKE = 75,           -- studs/s^2 braking
	ROLL = 0.55,          -- coasting drag (1/s)
	MAX_SPEED = 88,       -- ~80 km/h at 4 studs per metre
	MAX_REVERSE = 28,
	STEER_MAX = math.rad(34),
	STEER_MIN = math.rad(9), -- at top speed
	ANG_DAMP = 2.5,       -- roll / pitch spin damping (1/s)
	RUNOVER_SPEED = 24,   -- studs/s before hitting an anomaly hurts it
	NOISE_BASE = 70,      -- engine noise radius (+ speed)
}
