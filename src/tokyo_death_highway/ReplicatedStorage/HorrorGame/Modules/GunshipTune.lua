--!nocheck
-- GunshipTune (shared, Dec 11 2026): numbers for the flyable Raijin gunship (GunshipFlightService /
-- GunshipFlightClient). Studs and seconds; angles in degrees.
return {
	-- flight (the pilot's machine drives FlightVel / FlightRot on the Chassis)
	MAX_FWD = 125, MAX_BACK = 40, MAX_SIDE = 55,  -- studs/s
	CLIMB = 42, DESCEND = 46,
	ACCEL = 42,            -- studs/s^2 the commanded velocity can change by
	YAW_RATE = 80,         -- deg/s the nose follows the camera
	TILT_FWD = 16, TILT_SIDE = 15, BANK_YAW = 10,
	SPOOL = 3.5,           -- s for the rotor to reach flight rpm (no lift before 85 %)
	CEILING = 230,         -- studs above the ground under you
	REST_HEIGHT = 4.2,     -- Chassis height above the ground when parked
	FORCE = 320,           -- LinearVelocity MaxForce = AssemblyMass x this (gravity is 196)
	-- the ward: outside BOUNDS you are pushed back; past HARD the hull burns (restricted airspace)
	BOUNDS = { minX = -260, maxX = 260, minZ = -14000, maxZ = 260 },
	HARD = 150,
	-- weapons
	MISSILES = 8, MISSILE_COOLDOWN = 1.1, MISSILE_SPEED = 230, MISSILE_RANGE = 700,
	MISSILE = { radius = 14, damage = 260, building = 900, hurtPlayers = 25, kind = "missile" },
	FIRE_ORDER = { 1, 5, 3, 7, 2, 6, 4, 8 },
	-- hull, fuel, servicing at the pad
	HULL = 1600, FUEL = 300,        -- fuel = seconds of flight
	REARM_RADIUS = 45, REARM_EVERY = 1.0, REARM_MISSILE = 1.2, REFUEL = 45, REPAIR = 70,
	CRASH_SPEED = 38,               -- a sudden stop faster than this hurts
	ROTOR_STRIKE = 45,              -- per rotor touch on something solid
	OUT_OF_BOUNDS = 160,            -- hull per second past HARD
	RESPAWN = 120,
	NOISE = 290,                    -- the rotor is loud: the dead hear it from far away
	-- camera / prompts
	PROMPTS = {
		{ name = "Fly", text = "Fly", pos = Vector3.new(6.2, 4.4, -21.4), seats = { "Pilot" } },
		{ name = "CoPilot", text = "Ride (co-pilot)", pos = Vector3.new(-6.2, 4.4, -21.4), seats = { "CoPilot" } },
		{ name = "DoorGunL", text = "Man the door gun", pos = Vector3.new(-6.4, 4.2, -17.4), seats = { "Gunner1" } },
		{ name = "DoorGunR", text = "Man the door gun", pos = Vector3.new(6.4, 4.2, -17.4), seats = { "Gunner2" } },
		{ name = "RideL", text = "Ride", pos = Vector3.new(-6.6, 3.8, -6.0), seats = { "Seat4", "Seat3", "Seat2", "Seat1" } },
		{ name = "RideR", text = "Ride", pos = Vector3.new(6.6, 3.8, -6.0), seats = { "Seat1", "Seat2", "Seat3", "Seat4" } },
	},
	EXITS = { L = Vector3.new(-9, 0, -12), R = Vector3.new(9, 0, -12), Front = Vector3.new(0, 0, -34), Rear = Vector3.new(7, 0, 6) },
}

-- (door 1) Dec 26 2026
