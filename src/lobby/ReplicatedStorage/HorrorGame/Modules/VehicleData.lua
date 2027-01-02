--!nocheck
-- VehicleData (ReplicatedStorage.HorrorGame.Modules, Dec 26 2026): everything about a vehicle that is a choice, not code.
-- Studs, seconds, degrees. Vehicle space: right = +X, front = -Z, 0 = the road. 4 studs = 1 metre. A vehicle that is not here (the old
-- Humvee) keeps the numbers inside VehicleService and VehicleTune.
--   Pacific Coalition (Federation, Sakura, Jade): wide, flat, sharp edges     Bradley M2A4E1, Abrams M1A2
--   Iron Pact (Union, Dragon, Great Nation): low, round, sloped               T-80BVM; T-14 only in the INVASION mode (Alex, Dec 26)
-- (Jan 1 2027) Leopard 2A8 / T-90M, BMPT, AAV7 + LAV-25 / BTR-80A, HIMARS / Grad, Viper / Ka-52. Plates and APS: ArmourData.
-- The crew (Alex, Dec 26: like Cold War and Multicrew Tank Combat): everybody has one job. The driver drives, the gunner has the turret, the
-- commander the machine gun on the roof and the eyes. [C] takes the next free seat. In the story a driver who is all alone may shoot too.
local V = {}
local V3 = Vector3.new
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

-- the paint of each army (the colour of the MeshPart; the maps only add dirt, wear and camouflage on top of it)
V.PAINT = {
	Federation = rgb(156, 139, 110), Sakura = rgb(88, 86, 64), Jade = rgb(104, 112, 102),
	Union = rgb(70, 78, 62), Dragon = rgb(108, 106, 78), Great = rgb(86, 94, 58),
}
V.SIDE = { Federation = "Coalition", Sakura = "Coalition", Jade = "Coalition", Union = "Pact", Dragon = "Pact", Great = "Pact" }
V.DEFAULT = { Coalition = "Federation", Pact = "Union" }

-- how a thing on tracks drives (what is not here comes from VehicleTune)
local TRACK = {
	MOUNT_Y = 3.1, REST_COMP = 0.95, TRAVEL = 1.0, DAMP = 0.42, ANG_DAMP = 1.5, TRACKED = true,
	IDLE = 700, REDLINE = 2600, TORQUE = { { 0, 0.7 }, { 700, 0.9 }, { 1500, 1 }, { 2300, 0.94 }, { 2600, 0.8 }, { 2800, 0 } },
	GEARS = { 4.2, 2.4, 1.5, 1 }, REVERSE = 4.0, SHIFT_UP = 2350, SHIFT_DOWN = 1150, KICKDOWN = 1500, SHIFT_TIME = 0.3,
	ENGINE_BRAKE = 1.6, ROLL_DRAG = 2.4, AIR_DRAG = 9e-4, TIER_SPEED = 0,
	BRAKE = 40, HANDBRAKE = 34, TYRE = 40, SIDE = 9, MAX_REVERSE = 22,
	TURN = 0.92,        -- rad/s on the spot
	TURN_FADE = 26,     -- studs/s at which it turns half as fast
	TURN_ACC = 2.3,     -- how fast it starts and stops turning
	SURFACE = {         -- tracks hardly mind mud
		Grass = { 0.95, 1.2 }, LeafyGrass = { 0.95, 1.3 }, Ground = { 0.95, 1 }, Mud = { 0.85, 2.4 }, Sand = { 0.9, 2.2 }, Snow = { 0.8, 1.4 }, Ice = { 0.45, 0.4 }, Glacier = { 0.5, 0.4 },
	},
}
local function track(t) for k, v in pairs(TRACK) do if t[k] == nil then t[k] = v end end return t end
-- top speed (studs/s) -> what the gearbox needs; the clock shows studs/s x 1.15
local function speed(top, push) return { RPM_PER_SPEED = 2600 / top, MAX_SPEED = top, POWER = push } end
local function tune(top, push, more) local t = speed(top, push) for k, v in pairs(more or {}) do t[k] = v end return track(t) end

local ENGINE = "rbxassetid://1493012080" -- a diesel idling (loop)
local CLATTER = "rbxassetid://9112769003" -- Pro Sound Effects, Diesel Train 2: rumble and metal clatter (loop)

-- armour: what is left of the damage of a hit, by what hit it; front / side / rear multiply it again
local LIGHT = { bullet = 0.05, hmg = 0.35, cannon = 0.8, shell = 1, missile = 1, blast = 0.8 }
local HEAVY = { bullet = 0, hmg = 0.03, cannon = 0.22, shell = 1, missile = 1, blast = 0.5 }

V.LIST = {
	TLN_Bradley = {
		name = "BRADLEY", line = "M2A4E1. Six soldiers in the back.", side = "Coalition", class = "IFV", tracked = true, engineFront = true,
		hp = 3400, armour = LIGHT, facing = { front = 0.7, side = 1, rear = 1.3 }, heavy = true,
		tune = tune(54, 6.4, { TURN = 1.05 }), half = V3(7.2, 0, 14), crush = V3(14, 9, 28),
		cam = { dist = 33, height = 14.5, pitch = -12 }, engine = { id = ENGINE, low = 0.62, high = 1.05, volume = 1 }, clatter = { id = CLATTER, volume = 0.5 },
		colliders = {
			{ "Hull", 12.8, 3.4, 26.4, 0, 3.9, 0 }, { "Upper", 11.8, 2.2, 19, 0, 6.5, 3.6 }, { "Nose", 11.8, 2.2, 6.6, 0, 6.5, -9.2, wedge = true },
			{ "Turret", 9.6, 3.0, 11, -0.4, 9.4, 1.0, weld = "TurretYaw" },
		},
		chassis = { 11, 1.4, 22, 0, 2.9, -0.8, density = 2.6 }, feet = { 5.3, 8.2 },
		seats = {
			{ "DriveSeat", "drive", V3(-2.88, 3.9, -3.8), hatch = V3(-2.88, 7.7, -3.6), hidden = true, exit = "L" },
			{ "Gunner", "gunner", V3(-1.2, 5.6, 1.4), hatch = V3(-1.2, 11.2, 1.8), hidden = true, exit = "L" },
			{ "BenchL1", "ride", V3(-2.24, 4.0, 11.1), look = V3(1, 0, 0), ramp = true, hidden = true, exit = "Rear", door = "Ramp" }, { "BenchR1", "ride", V3(2.24, 4.0, 11.1), look = V3(-1, 0, 0), ramp = true, hidden = true, exit = "Rear", door = "Ramp" },
			{ "BenchL2", "ride", V3(-2.24, 4.0, 8.8), look = V3(1, 0, 0), ramp = true, hidden = true, exit = "Rear", door = "Ramp" }, { "BenchR2", "ride", V3(2.24, 4.0, 8.8), look = V3(-1, 0, 0), ramp = true, hidden = true, exit = "Rear", door = "Ramp" },
			{ "BenchL3", "ride", V3(-2.24, 4.0, 6.5), look = V3(1, 0, 0), ramp = true, hidden = true, exit = "Rear", door = "Ramp" }, { "BenchR3", "ride", V3(2.24, 4.0, 6.5), look = V3(-1, 0, 0), ramp = true, hidden = true, exit = "Rear", door = "Ramp" },
		},
		prompts = {
			{ "Left", "Get in", V3(-7.4, 4.6, -3), { "DriveSeat", "Gunner" } }, { "Right", "Get in", V3(7.4, 4.6, -1), { "DriveSeat", "Gunner" } },
			{ "Back", "Get in the back", V3(0, 4.2, 14), { "BenchL1", "BenchR1", "BenchL2", "BenchR2", "BenchL3", "BenchR3" } },
		},
		mounts = { { "Main", seat = "Gunner", alt = "DriveSeat", yaw = "TurretYaw", pitch = "TurretGun", guns = { "M242", "M240C", "TOW" }, traverse = 60, elevate = 40, low = -9, high = 45, eye = V3(2.4, 11.5, -2.6) } },
		muzzles = { Muzzle = "TurretGun", Coax = "TurretGun", Missile = "TurretYaw" }, exhaust = { V3(5.9, 7.2, -5) },
	},
	TLN_Abrams = {
		name = "ABRAMS", line = "M1A2. The Coalition's fist.", side = "Coalition", class = "TANK", tracked = true,
		hp = 5400, armour = HEAVY, facing = { front = 0.6, side = 1, rear = 1.6 }, heavy = true,
		tune = tune(56, 6.6, { TURN = 0.9 }), half = V3(7.9, 0, 16), crush = V3(15.5, 9, 32),
		cam = { dist = 36, height = 14, pitch = -12 }, engine = { id = ENGINE, low = 0.95, high = 1.7, volume = 0.85 }, clatter = { id = CLATTER, volume = 0.6 },
		colliders = {
			{ "Hull", 14.6, 3.2, 29, 0, 3.6, 0 }, { "Nose", 14, 1.2, 8, 0, 5.0, -11.4, wedge = true }, { "Deck", 14, 1.0, 22, 0, 5.4, 4.4 },
			{ "Turret", 13, 3.1, 11.6, 0, 7.6, 4.4, weld = "TurretYaw" }, { "TurretNose", 11, 2.6, 4.6, 0, 7.3, -3.6, weld = "TurretYaw", wedge = true },
		},
		chassis = { 12, 1.4, 25, 0, 2.9, -2.4, density = 4.2 }, feet = { 5.84, 9.6 },
		seats = {
			{ "DriveSeat", "drive", V3(0, 2.7, -8.4), hatch = V3(0, 5.8, -8.8), hidden = true, exit = "L" },
			{ "Gunner", "gunner", V3(2.24, 3.8, 0.6), hatch = V3(2.24, 9.1, 2.9), hidden = true, exit = "R" },
			{ "Commander", "gunner", V3(2.24, 4.0, 2.9), hatch = V3(2.24, 9.1, 2.9), hidden = true, exit = "R" },
			{ "DeckL1", "ride", V3(-4.6, 6.2, 13.9), look = V3(-1, 0, 0.3), deck = true, exit = "Rear" }, { "DeckR1", "ride", V3(4.6, 6.2, 13.9), look = V3(1, 0, 0.3), deck = true, exit = "Rear" },
			{ "DeckL2", "ride", V3(-1.6, 6.2, 14.4), look = V3(0, 0, 1), deck = true, exit = "Rear" }, { "DeckR2", "ride", V3(1.6, 6.2, 14.4), look = V3(0, 0, 1), deck = true, exit = "Rear" },
		},
		prompts = {
			{ "Left", "Get in", V3(-8.2, 4.6, -5), { "DriveSeat", "Gunner", "Commander" } }, { "Right", "Get in", V3(8.2, 4.6, -2), { "DriveSeat", "Gunner", "Commander" } },
			{ "Back", "Climb on", V3(0, 4.4, 16), { "DeckR2", "DeckL2", "DeckR1", "DeckL1" } },
		},
		mounts = {
			{ "Main", seat = "Gunner", alt = "DriveSeat", yaw = "TurretYaw", pitch = "TurretGun", guns = { "M256", "M240C" }, traverse = 42, elevate = 28, low = -8, high = 20, eye = V3(2.48, 9.2, -3.3) },
			{ "Roof", seat = "Commander", yaw = "RoofYaw", pitch = "RoofGun", guns = { "M2R" }, traverse = 130, elevate = 80, low = -14, high = 50, eye = V3(1.2, 10.7, 0.2) },
		},
		muzzles = { Muzzle = "TurretGun", Coax = "TurretGun", RoofGun = "RoofGun" }, exhaust = { V3(-3, 4.6, 15.8), V3(3, 4.6, 15.8) },
	},
	TLN_T80 = {
		name = "T-80BVM", line = "Low, fast, and it screams.", side = "Pact", class = "TANK", tracked = true,
		hp = 5400, armour = HEAVY, facing = { front = 0.6, side = 1, rear = 1.6 }, heavy = true, tosses = true,
		tune = tune(56, 6.6, { TURN = 0.9 }), half = V3(7.9, 0, 14.6), crush = V3(15.5, 8, 29),
		cam = { dist = 34, height = 12.5, pitch = -12 }, engine = { id = ENGINE, low = 1.05, high = 1.9, volume = 0.85 }, clatter = { id = CLATTER, volume = 0.6 },
		colliders = {
			{ "Hull", 14, 3.0, 26.6, 0, 3.5, -0.2 }, { "Nose", 13.6, 1.4, 6, 0, 4.6, -11, wedge = true }, { "Deck", 13.6, 0.9, 21.6, 0, 5.1, 2.6 },
			{ "Turret", 11, 2.4, 10.6, 0, 6.7, -0.9, weld = "TurretYaw" },
		},
		chassis = { 12, 1.2, 23, 0, 2.7, -1.1, density = 4.4 }, feet = { 5.84, 8.4 },
		seats = {
			{ "DriveSeat", "drive", V3(0, 2.4, -6), hatch = V3(0, 5.6, -6.6), hidden = true, exit = "L" },
			{ "Gunner", "gunner", V3(-1.84, 3.2, -0.2), hatch = V3(-1.84, 8.0, -0.2), hidden = true, exit = "L" },
			{ "Commander", "gunner", V3(1.84, 3.2, -0.1), hatch = V3(1.84, 8.3, -0.1), hidden = true, exit = "R" },
			{ "DeckL1", "ride", V3(-4.4, 5.6, 8.9), look = V3(-1, 0, 0.2), deck = true, exit = "L" }, { "DeckR1", "ride", V3(4.4, 5.6, 8.9), look = V3(1, 0, 0.2), deck = true, exit = "R" },
			{ "DeckL2", "ride", V3(-3.6, 5.6, 12), look = V3(-1, 0, 0.4), deck = true, exit = "Rear" }, { "DeckR2", "ride", V3(3.6, 5.6, 12), look = V3(1, 0, 0.4), deck = true, exit = "Rear" },
		},
		prompts = {
			{ "Left", "Get in", V3(-8.2, 4.2, -4), { "DriveSeat", "Gunner", "Commander" } }, { "Right", "Get in", V3(8.2, 4.2, -2), { "DriveSeat", "Gunner", "Commander" } },
			{ "Back", "Climb on", V3(0, 4.2, 14.8), { "DeckR2", "DeckL2", "DeckR1", "DeckL1" } },
		},
		mounts = {
			{ "Main", seat = "Gunner", alt = "DriveSeat", yaw = "TurretYaw", pitch = "TurretGun", guns = { "D125", "PKTM" }, traverse = 42, elevate = 26, low = -6, high = 16, eye = V3(-2, 8.3, -4.6) },
			{ "Roof", seat = "Commander", yaw = "RoofYaw", pitch = "RoofGun", guns = { "NSVT" }, traverse = 130, elevate = 80, low = -10, high = 60, eye = V3(1.84, 10.0, -0.9) },
		},
		muzzles = { Muzzle = "TurretGun", Coax = "TurretGun", RoofGun = "RoofGun" }, exhaust = { V3(-2, 4.6, 14.8), V3(2, 4.6, 14.8) },
	},
	TLN_T14 = {
		name = "T-14 ARMATA", line = "Nobody sits in the turret.", side = "Pact", class = "HEAVY TANK", tracked = true, only = "Invasion",
		hp = 7600, armour = HEAVY, facing = { front = 0.5, side = 0.9, rear = 1.5 }, heavy = true,
		tune = tune(60, 7, { TURN = 0.88 }), half = V3(8.4, 0, 18), crush = V3(16.4, 10, 36),
		cam = { dist = 40, height = 16, pitch = -12 }, engine = { id = ENGINE, low = 0.55, high = 0.98, volume = 1.1 }, clatter = { id = CLATTER, volume = 0.65 },
		colliders = {
			{ "Hull", 15.2, 3.6, 33.4, 0, 3.8, 0 }, { "Nose", 14, 1.6, 8, 0, 5.8, -12.6, wedge = true }, { "Deck", 14, 1.1, 25, 0, 6.1, 4 },
			{ "Turret", 11.4, 2.9, 15, 0, 9.2, 2.2, weld = "TurretYaw" },
		},
		chassis = { 12.6, 1.4, 29, 0, 3.1, -1.4, density = 4 }, feet = { 6, 11 },
		seats = {
			{ "DriveSeat", "drive", V3(2.4, 3.2, -6.4), hatch = V3(2.4, 6.8, -6.9), hidden = true, exit = "R" },
			{ "Gunner", "gunner", V3(-2.4, 3.2, -6.4), hatch = V3(-2.4, 6.8, -6.9), hidden = true, exit = "L" },
			{ "Commander", "gunner", V3(0, 3.2, -5.4), hatch = V3(-2.4, 6.8, -6.9), hidden = true, exit = "L" },
			{ "DeckL1", "ride", V3(-4.6, 7.2, 12), look = V3(-1, 0, 0.2), deck = true, exit = "L" }, { "DeckR1", "ride", V3(4.6, 7.2, 12), look = V3(1, 0, 0.2), deck = true, exit = "R" },
			{ "DeckL2", "ride", V3(-3.4, 7.2, 15), look = V3(-0.6, 0, 1), deck = true, exit = "Rear" }, { "DeckR2", "ride", V3(3.4, 7.2, 15), look = V3(0.6, 0, 1), deck = true, exit = "Rear" },
		},
		prompts = {
			{ "Left", "Get in", V3(-8.7, 4.6, -5), { "DriveSeat", "Gunner", "Commander" } }, { "Right", "Get in", V3(8.7, 4.6, -5), { "DriveSeat", "Gunner", "Commander" } },
			{ "Back", "Climb on", V3(0, 4.6, 18.6), { "DeckR2", "DeckL2", "DeckR1", "DeckL1" } },
		},
		mounts = {
			{ "Main", seat = "Gunner", alt = "DriveSeat", yaw = "TurretYaw", pitch = "TurretGun", guns = { "A82", "PKTM" }, traverse = 44, elevate = 28, low = -7, high = 18, eye = V3(-2.24, 11.4, -3.4) },
			{ "Roof", seat = "Commander", yaw = "RoofYaw", pitch = "RoofGun", guns = { "KORD" }, traverse = 130, elevate = 80, low = -12, high = 55, eye = V3(1.2, 12.4, 1.4) },
		},
		muzzles = { Muzzle = "TurretGun", Coax = "TurretGun", RoofGun = "RoofGun" }, exhaust = { V3(-4.9, 5.2, 17.2), V3(4.9, 5.2, 17.2) },
	},
}
-- things on wheels that are not trucks: the engine drives all of them, the front ones steer. No turning on the spot.
local function wheels(top, push, more)
	local t = { WHEELED = true, TURN = 0.95, TURN_FADE = 46, TURN_ACC = 2.8, LOCK = 0.034, SIDE = 11, BRAKE = 42, TYRE = 42, DAMP = 0.5, TRAVEL = 1.1, ROLL_DRAG = 2, MAX_REVERSE = 24, SURFACE = {} } -- LOCK = how tight the circle is: rad/s for each stud/s
	for k, v in pairs(more or {}) do t[k] = v end
	return tune(top, push, t)
end
local function bench(list, x, y, z, dz, n, e) -- two rows along the walls, looking at each other
	for i = 1, n do
		for _, s in ipairs({ -1, 1 }) do
			local q = { (s < 0 and "BenchL" or "BenchR") .. i, "ride", V3(x * s, y, z - (i - 1) * dz), look = V3(-s, 0, 0), hidden = true }
			for k, v in pairs(e) do if k == "hatchZ" then q.hatch = V3(1.6 * s, v[1], v[2]) elseif k == "exit" and v == "side" then q.exit = s < 0 and "L" or "R" else q[k] = v end end
			list[#list + 1] = q
		end
	end
	return list
end
local function names(list) local t = {} for _, q in ipairs(list) do if q[2] == "ride" then t[#t + 1] = q[1] end end return t end
-- (Jan 1 2027, DIRECTIVE ZERO) the second wave. Leopard 2A8 and T-90M: the heavy tanks. BMPT: no big gun, two fast ones and four missiles.
-- AAV7 (Federation), LAV-25 (Sakura, Jade) and BTR-80A (the Pact): they carry people. HIMARS and Grad: rockets from behind the lines.
V.LIST.TLN_Leopard = {
	name = "LEOPARD 2", line = "2A8. Two metres of armour in front of the gunner.", side = "Coalition", class = "HEAVY TANK", tracked = true,
	hp = 6000, armour = HEAVY, facing = { front = 0.6, side = 1, rear = 1.6 }, heavy = true,
	tune = tune(54, 6.4, { TURN = 0.9 }), half = V3(8.2, 0, 16.4), crush = V3(16.2, 9, 33),
	cam = { dist = 37, height = 14.5, pitch = -12 }, engine = { id = ENGINE, low = 0.6, high = 1.02, volume = 1.05 }, clatter = { id = CLATTER, volume = 0.6 },
	colliders = {
		{ "Hull", 15, 3.2, 29.6, 0, 3.7, 0.6 }, { "Nose", 14.4, 1.3, 7.6, 0, 5.7, -12.2, wedge = true }, { "Deck", 14.4, 1.1, 22.6, 0, 5.8, 4.6 },
		{ "Turret", 13.4, 3.1, 12.4, 0, 7.9, 4.6, weld = "TurretYaw" }, { "TurretNose", 12.6, 2.8, 5.6, 0, 7.8, -4.6, weld = "TurretYaw", wedge = true },
	},
	chassis = { 12, 1.4, 25, 0, 2.9, -1.6, density = 4.4 }, feet = { 6, 9.4 },
	seats = {
		{ "DriveSeat", "drive", V3(2.64, 3.0, -6.2), hatch = V3(2.64, 6.5, -7.0), hidden = true, exit = "R" },
		{ "Gunner", "gunner", V3(2, 3.8, 0.4), hatch = V3(2, 9.5, 2.8), hidden = true, exit = "R" },
		{ "Commander", "gunner", V3(2, 4.0, 2.8), hatch = V3(2, 9.5, 2.8), hidden = true, exit = "R" },
		{ "DeckL1", "ride", V3(-4.4, 6.64, 10.4), look = V3(-1, 0, 0.3), deck = true, exit = "Rear" }, { "DeckR1", "ride", V3(4.4, 6.64, 10.4), look = V3(1, 0, 0.3), deck = true, exit = "Rear" },
		{ "DeckL2", "ride", V3(-3, 6.64, 13.8), look = V3(-0.3, 0, 1), deck = true, exit = "Rear" }, { "DeckR2", "ride", V3(3, 6.64, 13.8), look = V3(0.3, 0, 1), deck = true, exit = "Rear" },
	},
	prompts = {
		{ "Left", "Get in", V3(-8.4, 4.6, -4), { "DriveSeat", "Gunner", "Commander" } }, { "Right", "Get in", V3(8.4, 4.6, -4), { "DriveSeat", "Gunner", "Commander" } },
		{ "Back", "Climb on", V3(0, 4.4, 16.6), { "DeckR2", "DeckL2", "DeckR1", "DeckL1" } },
	},
	mounts = {
		{ "Main", seat = "Gunner", alt = "DriveSeat", yaw = "TurretYaw", pitch = "TurretGun", guns = { "L55", "M240C" }, traverse = 42, elevate = 28, low = -8, high = 20, eye = V3(2.64, 9.76, -3.92) },
		{ "Roof", seat = "Commander", yaw = "RoofYaw", pitch = "RoofGun", guns = { "M2R" }, traverse = 130, elevate = 80, low = -12, high = 50, eye = V3(0.2, 11.6, -0.6) },
	},
	muzzles = { Muzzle = "TurretGun", Coax = "TurretGun", RoofGun = "RoofGun" }, exhaust = { V3(-3.4, 4.4, 16.2), V3(3.4, 4.4, 16.2) },
}
V.LIST.TLN_T90 = {
	name = "T-90M", line = "The wall of the Pact.", side = "Pact", class = "HEAVY TANK", tracked = true,
	hp = 6000, armour = HEAVY, facing = { front = 0.6, side = 1, rear = 1.6 }, heavy = true, tosses = true,
	tune = tune(54, 6.4, { TURN = 0.9 }), half = V3(8.2, 0, 15.8), crush = V3(16.2, 8, 31),
	cam = { dist = 35, height = 13, pitch = -12 }, engine = { id = ENGINE, low = 0.66, high = 1.14, volume = 1 }, clatter = { id = CLATTER, volume = 0.6 },
	colliders = {
		{ "Hull", 14.6, 3.0, 28, 0, 3.5, 0.5 }, { "Nose", 14, 1.5, 6.4, 0, 4.9, -11.6, wedge = true }, { "Deck", 14, 1.0, 22.4, 0, 5.4, 3.6 },
		{ "Turret", 12.2, 2.5, 9.6, 0, 6.9, -1.2, weld = "TurretYaw" }, { "Bustle", 11, 2.2, 5.4, 0, 6.9, 6.2, weld = "TurretYaw" },
	},
	chassis = { 12, 1.2, 24, 0, 2.8, -1.2, density = 4.5 }, feet = { 6, 8.6 },
	seats = {
		{ "DriveSeat", "drive", V3(0, 2.7, -6.2), hatch = V3(0, 5.9, -6.8), hidden = true, exit = "L" },
		{ "Gunner", "gunner", V3(-1.9, 3.4, -0.4), hatch = V3(-1.9, 8.3, -0.6), hidden = true, exit = "L" },
		{ "Commander", "gunner", V3(1.9, 3.4, -0.4), hatch = V3(1.9, 8.4, -0.4), hidden = true, exit = "R" },
		{ "DeckL1", "ride", V3(-4.2, 6.1, 9.4), look = V3(-1, 0, 0.2), deck = true, exit = "L" }, { "DeckR1", "ride", V3(4.2, 6.1, 9.4), look = V3(1, 0, 0.2), deck = true, exit = "R" },
		{ "DeckL2", "ride", V3(-3.4, 6.1, 12.6), look = V3(-0.6, 0, 1), deck = true, exit = "Rear" }, { "DeckR2", "ride", V3(3.4, 6.1, 12.6), look = V3(0.6, 0, 1), deck = true, exit = "Rear" },
	},
	prompts = {
		{ "Left", "Get in", V3(-8.4, 4.3, -4), { "DriveSeat", "Gunner", "Commander" } }, { "Right", "Get in", V3(8.4, 4.3, -2), { "DriveSeat", "Gunner", "Commander" } },
		{ "Back", "Climb on", V3(0, 4.2, 16.4), { "DeckR2", "DeckL2", "DeckR1", "DeckL1" } },
	},
	mounts = {
		{ "Main", seat = "Gunner", alt = "DriveSeat", yaw = "TurretYaw", pitch = "TurretGun", guns = { "D125M", "PKTM" }, traverse = 42, elevate = 26, low = -6, high = 16, eye = V3(-2.08, 8.64, -4.24) },
		{ "Roof", seat = "Commander", yaw = "RoofYaw", pitch = "RoofGun", guns = { "NSVT" }, traverse = 130, elevate = 80, low = -10, high = 60, eye = V3(-0.4, 10.4, -2) },
	},
	muzzles = { Muzzle = "TurretGun", Coax = "TurretGun", RoofGun = "RoofGun" }, exhaust = { V3(-7.6, 4.6, 8) },
}
V.LIST.TLN_BMPT = {
	name = "BMPT TERMINATOR", line = "Two fast cannons, four missiles. Made for towns.", side = "Pact", class = "IFV", tracked = true,
	hp = 4600, armour = { bullet = 0, hmg = 0.05, cannon = 0.4, shell = 1, missile = 1, blast = 0.55 }, facing = { front = 0.65, side = 1, rear = 1.5 }, heavy = true,
	tune = tune(54, 6.5, { TURN = 0.95 }), half = V3(8.2, 0, 15.8), crush = V3(16.2, 8, 31),
	cam = { dist = 34, height = 14, pitch = -12 }, engine = { id = ENGINE, low = 0.68, high = 1.16, volume = 1 }, clatter = { id = CLATTER, volume = 0.6 },
	colliders = {
		{ "Hull", 14.6, 3.0, 28, 0, 3.5, 0.5 }, { "Nose", 14, 1.5, 6.4, 0, 4.9, -11.6, wedge = true }, { "Deck", 14, 1.3, 22.4, 0, 5.5, 3.6 },
		{ "Turret", 9.4, 2.0, 9.6, 0, 7.2, -0.6, weld = "TurretYaw" }, { "Guns", 8.4, 2.6, 7.4, 0, 9.5, -2.2, weld = "TurretYaw" },
	},
	chassis = { 12, 1.2, 24, 0, 2.8, -1.2, density = 4.2 }, feet = { 6, 8.6 },
	seats = {
		{ "DriveSeat", "drive", V3(0, 2.7, -6.2), hatch = V3(0, 6.2, -6.6), hidden = true, exit = "L" },
		{ "Gunner", "gunner", V3(-1.9, 3.4, -0.8), hatch = V3(-3, 6.4, -5.2), hidden = true, exit = "L" },
		{ "DeckL1", "ride", V3(-4.2, 6.1, 9.0), look = V3(-1, 0, 0.2), deck = true, exit = "L" }, { "DeckR1", "ride", V3(4.2, 6.1, 9.0), look = V3(1, 0, 0.2), deck = true, exit = "R" },
		{ "DeckL2", "ride", V3(-3.4, 6.1, 12.4), look = V3(-0.6, 0, 1), deck = true, exit = "Rear" }, { "DeckR2", "ride", V3(3.4, 6.1, 12.4), look = V3(0.6, 0, 1), deck = true, exit = "Rear" },
	},
	prompts = {
		{ "Left", "Get in", V3(-8.4, 4.3, -4), { "DriveSeat", "Gunner" } }, { "Right", "Get in", V3(8.4, 4.3, -2), { "DriveSeat", "Gunner" } },
		{ "Back", "Climb on", V3(0, 4.2, 16.4), { "DeckR2", "DeckL2", "DeckR1", "DeckL1" } },
	},
	mounts = { { "Main", seat = "Gunner", alt = "DriveSeat", yaw = "TurretYaw", pitch = "TurretGun", guns = { "A42", "PKTM", "ATAKAG" }, traverse = 62, elevate = 42, low = -6, high = 45, eye = V3(2.48, 9.2, -4.24) } },
	points = { MuzzleL = V3(-0.72, 9.4, -12.5), MuzzleR = V3(0.72, 9.4, -12.5), Tube1 = V3(-3.6, 10.2, -6.7), Tube2 = V3(3.6, 10.2, -6.7), Tube3 = V3(-3.6, 9.0, -6.7), Tube4 = V3(3.6, 9.0, -6.7) },
	muzzles = { Muzzle = "TurretGun", Coax = "TurretGun", MuzzleL = "TurretGun", MuzzleR = "TurretGun", Tube1 = "TurretGun", Tube2 = "TurretGun", Tube3 = "TurretGun", Tube4 = "TurretGun" }, exhaust = { V3(-7.6, 4.6, 8) },
}
local aavB = bench({}, 2.2, 4.3, 12, 2.3, 5, { ramp = true, exit = "Rear", door = "Ramp" })
V.LIST.TLN_AAV7 = {
	name = "AAV7", line = "Ten marines and a ramp.", side = "Coalition", nation = "Federation", class = "CARRIER", tracked = true, engineFront = true, ramped = true,
	hp = 3200, armour = LIGHT, facing = { front = 0.8, side = 1, rear = 1.2 }, heavy = true,
	tune = tune(50, 5.9, { TURN = 1 }), half = V3(7.1, 0, 15.6), crush = V3(14, 9, 31),
	cam = { dist = 35, height = 15.5, pitch = -12 }, engine = { id = ENGINE, low = 0.64, high = 1.08, volume = 1 }, clatter = { id = CLATTER, volume = 0.55 },
	colliders = {
		{ "Hull", 12.6, 3.0, 27.6, 0, 3.6, 0.4 }, { "Upper", 12.4, 4.0, 22.4, 0, 7.1, 3.2 }, { "Nose", 12.4, 4.0, 7.6, 0, 7.1, -11.8, wedge = true },
		{ "Turret", 6, 2.8, 5.6, 3.1, 10.6, -5, weld = "TurretYaw" },
	},
	chassis = { 10.6, 1.4, 23, 0, 2.9, -1, density = 2.8 }, feet = { 5.4, 8.2 },
	seats = (function()
		local t = { { "DriveSeat", "drive", V3(-3.36, 4.6, -7.4), hatch = V3(-3.36, 9.4, -7.2), hidden = true, exit = "L" }, { "Gunner", "gunner", V3(3.12, 5.4, -4.4), hatch = V3(3.12, 12.2, -4.2), hidden = true, exit = "R" } }
		for _, q in ipairs(aavB) do t[#t + 1] = q end
		return t
	end)(),
	prompts = {
		{ "Left", "Get in", V3(-7.3, 4.6, -6), { "DriveSeat", "Gunner" } }, { "Right", "Get in", V3(7.3, 4.6, -5), { "Gunner", "DriveSeat" } },
		{ "Back", "Get in the back", V3(0, 4.2, 15.8), names(aavB) },
	},
	mounts = { { "Main", seat = "Gunner", alt = "DriveSeat", yaw = "TurretYaw", pitch = "TurretGun", guns = { "MK19", "M2T" }, traverse = 70, elevate = 50, low = -8, high = 45, eye = V3(3.12, 11.9, -7.3) } },
	muzzles = { Muzzle = "TurretGun", Coax = "TurretGun" }, exhaust = { V3(5.2, 9.4, -3) },
}
local lavB = bench({}, 1.7, 4.0, 9.4, 2.2, 3, { hatchZ = { 8.2, 9.2 }, exit = "Rear" })
V.LIST.TLN_LAV25 = {
	name = "LAV-25", line = "Eight wheels, one cannon, six soldiers.", side = "Coalition", nation = "Sakura", class = "CARRIER", tracked = true, wheeled = true, engineFront = true,
	hp = 2500, armour = LIGHT, facing = { front = 0.8, side = 1, rear = 1.2 }, heavy = true,
	tune = wheels(68, 7.4), half = V3(5.3, 0, 13.2), crush = V3(10.6, 8, 26.6),
	cam = { dist = 31, height = 13.5, pitch = -12 }, engine = { id = ENGINE, low = 0.8, high = 1.4, volume = 0.9 }, clatter = { id = CLATTER, volume = 0 },
	colliders = {
		{ "Hull", 8.8, 2.4, 23.4, 0, 4.0, 0.4 }, { "Upper", 9.2, 2.4, 17.4, 0, 6.3, 4.2 }, { "Nose", 9.2, 2.4, 7.8, 0, 6.3, -8.4, wedge = true },
		{ "Turret", 6.8, 3.0, 8.0, 0, 8.9, 1.8, weld = "TurretYaw" },
	},
	chassis = { 8, 1.4, 21, 0, 3.0, -0.4, density = 2.5 }, feet = { 4.3, 7.6 },
	seats = (function()
		local t = { { "DriveSeat", "drive", V3(-2, 3.6, -4), hatch = V3(-2, 7.6, -4.2), hidden = true, exit = "L" }, { "Gunner", "gunner", V3(-1.4, 4.4, 2.5), hatch = V3(-1.4, 10.3, 3.0), hidden = true, exit = "L" } }
		for _, q in ipairs(lavB) do t[#t + 1] = q end
		return t
	end)(),
	prompts = {
		{ "Left", "Get in", V3(-5.6, 4.6, -3), { "DriveSeat", "Gunner" } }, { "Right", "Get in", V3(5.6, 4.6, -1), { "DriveSeat", "Gunner" } },
		{ "Back", "Get in the back", V3(0, 4.2, 13.8), names(lavB) },
	},
	mounts = { { "Main", seat = "Gunner", alt = "DriveSeat", yaw = "TurretYaw", pitch = "TurretGun", guns = { "M242L", "M240C" }, traverse = 66, elevate = 46, low = -9, high = 50, eye = V3(1.6, 9.88, -0.8) } },
	muzzles = { Muzzle = "TurretGun", Coax = "TurretGun" }, exhaust = { V3(4.8, 6.6, -2) },
}
local btrB = bench({}, 1.9, 4.2, 6.6, 2.3, 4, { hatchZ = { 8.5, 1.4 }, exit = "side" })
V.LIST.TLN_BTR80 = {
	name = "BTR-80A", line = "Eight wheels, one cannon, eight soldiers.", side = "Pact", nation = "Union", class = "CARRIER", tracked = true, wheeled = true,
	hp = 2500, armour = LIGHT, facing = { front = 0.8, side = 1, rear = 1.2 }, heavy = true,
	tune = wheels(66, 7.2), half = V3(6, 0, 15.6), crush = V3(12, 8, 31),
	cam = { dist = 33, height = 14, pitch = -12 }, engine = { id = ENGINE, low = 0.76, high = 1.32, volume = 0.9 }, clatter = { id = CLATTER, volume = 0 },
	colliders = {
		{ "Hull", 10.4, 2.6, 28.4, 0, 4.4, 0.4 }, { "Upper", 9.6, 2.5, 22, 0, 6.9, 3.6 }, { "Nose", 9.6, 2.5, 7.2, 0, 6.9, -11, wedge = true },
		{ "Turret", 5.2, 2.8, 5.8, 0, 9.5, -2.5, weld = "TurretYaw" },
	},
	chassis = { 9, 1.4, 24, 0, 3.1, -0.2, density = 2.5 }, feet = { 4.9, 9.4 },
	seats = (function()
		local t = { { "DriveSeat", "drive", V3(-1.92, 3.9, -7.6), hatch = V3(-1.92, 8.3, -7.2), hidden = true, exit = "L" }, { "Gunner", "gunner", V3(0, 4.6, -1.7), hatch = V3(1.9, 8.4, -1.2), hidden = true, exit = "R" } }
		for _, q in ipairs(btrB) do t[#t + 1] = q end
		return t
	end)(),
	prompts = {
		{ "Left", "Get in", V3(-6.2, 4.8, -7), { "DriveSeat", "Gunner" } }, { "Right", "Get in", V3(6.2, 4.8, -7), { "DriveSeat", "Gunner" } },
		{ "SideL", "Get in the back", V3(-6.2, 4.8, 1.2), names(btrB) }, { "SideR", "Get in the back", V3(6.2, 4.8, 1.2), names(btrB) },
	},
	mounts = { { "Main", seat = "Gunner", alt = "DriveSeat", yaw = "TurretYaw", pitch = "TurretGun", guns = { "A72", "PKTM" }, traverse = 66, elevate = 46, low = -6, high = 60, eye = V3(1.92, 10.4, -4.4) } },
	muzzles = { Muzzle = "TurretGun", Coax = "TurretGun" }, exhaust = { V3(-4.4, 7.4, 13.6), V3(4.4, 7.4, 13.6) },
}
-- rockets from behind the lines: the gunner picks a place from above (RocketClient), the tubes do the rest. Thin skin: keep them away from the front.
local SOFT = { bullet = 0.12, hmg = 0.5, cannon = 1, shell = 1.3, missile = 1.3, blast = 1 }
local function rocketTruck(t)
	local d = { side = "Coalition", class = "ROCKETS", tracked = true, wheeled = true, soft = true, engineFront = true, hp = 1700, armour = SOFT, facing = { front = 1, side = 1, rear = 1 }, heavy = true, lob = true,
		tune = wheels(62, 6.6, { LOCK = 0.03 }), half = V3(5.2, 0, 15.4), crush = V3(10, 8, 30), engine = { id = ENGINE, low = 0.72, high = 1.22, volume = 0.9 }, clatter = { id = CLATTER, volume = 0 },
		cam = { dist = 36, height = 15, pitch = -12 }, chassis = { 8, 1.4, 24, 0, 3.0, -0.4, density = 2.3 }, feet = { 3.9, 9.6 }, muzzles = { Muzzle = "TurretGun" } }
	for k, v in pairs(t) do d[k] = v end
	return d
end
V.LIST.TLN_HIMARS = rocketTruck({
	name = "HIMARS", line = "Six heavy rockets. Far away is close enough.", nation = "Federation",
	colliders = { { "Hull", 8.6, 2.2, 28, 0, 4.2, 0 }, { "Cab", 8.8, 5.6, 9, 0, 7.6, -10.2 }, { "Box", 5.4, 4.2, 16, 0, 8.2, 5.4, weld = "TurretYaw" } },
	seats = { { "DriveSeat", "drive", V3(-2, 5.2, -8.8), exit = "L", cab = true, hidden = true }, { "Gunner", "gunner", V3(2, 5.2, -8.8), exit = "R", cab = true, hidden = true }, { "Seat1", "ride", V3(0, 5.2, -8.2), exit = "R", cab = true, hidden = true } },
	prompts = { { "Left", "Drive", V3(-5.2, 4.4, -8.6), { "DriveSeat", "Gunner", "Seat1" } }, { "Right", "Get in", V3(5.2, 4.4, -8.6), { "Gunner", "Seat1", "DriveSeat" } } },
	mounts = { { "Main", seat = "Gunner", alt = "DriveSeat", yaw = "TurretYaw", pitch = "TurretGun", guns = { "GMLRS" }, traverse = 34, elevate = 18, low = 0, high = 58, eye = V3(0, 10.8, -10.4) } },
	exhaust = { V3(3.4, 9.4, -5.2) },
})
V.LIST.TLN_Grad = rocketTruck({
	name = "GRAD", line = "Forty rockets in twenty seconds. The street is gone.", side = "Pact", nation = "Union",
	colliders = { { "Hull", 8.6, 2.2, 28.6, 0, 4.2, -0.6 }, { "Cab", 8.2, 5.0, 7, 0, 7.5, -6.2 }, { "Bonnet", 7, 2.6, 6.4, 0, 6.2, -12.8 }, { "Box", 6.2, 4.0, 12.4, 0, 8.4, 5.8, weld = "TurretYaw" } },
	seats = { { "DriveSeat", "drive", V3(-1.84, 5.2, -5.8), exit = "L", cab = true, hidden = true }, { "Gunner", "gunner", V3(1.84, 5.2, -5.8), exit = "R", cab = true, hidden = true }, { "Seat1", "ride", V3(0, 5.2, -5.2), exit = "R", cab = true, hidden = true } },
	prompts = { { "Left", "Drive", V3(-5.0, 4.4, -5.8), { "DriveSeat", "Gunner", "Seat1" } }, { "Right", "Get in", V3(5.0, 4.4, -5.8), { "Gunner", "Seat1", "DriveSeat" } } },
	mounts = { { "Main", seat = "Gunner", alt = "DriveSeat", yaw = "TurretYaw", pitch = "TurretGun", guns = { "M21OF" }, traverse = 30, elevate = 16, low = 0, high = 55, eye = V3(0, 10.0, -7.6) } },
	exhaust = { V3(3.9, 3.4, 1) },
})
-- the trucks (Dec 26): they drive, board and shoot the way the Humvee always did (VehicleService, VehicleTune). Here: what is different.
V.CARS = {
	TLN_HMV = { template = "TLN_HMV", from = "TLN_HMV2", name = "Humvee", side = "Coalition", nation = "Sakura", color = V.PAINT.Sakura, hp = 1400, smoke = V3(0, 5.4, -6) },
	TLN_Tigr = { template = "TLN_Tigr", from = "TLN_Tigr", name = "Tigr", side = "Pact", nation = "Union", color = V.PAINT.Union, hp = 1400, smoke = V3(0, 5.4, -6),
		mirror = true, lift = 0.7, gun = "KORD", plates = false,
		colliders = { { "Hull", 8.9, 3.0, 19.8, 0, 3.9, 0.1 }, { "Cab", 8.4, 3.0, 13.2, 0, 6.9, 3.4 } },
		prompts = {
			{ "Drive", "Drive", V3(-5.4, 4.4, -0.6), { "DriveSeat" } }, { "RideL", "Get in", V3(-5.4, 4.4, 3.0), { "RearL", "RearR", "Passenger" } },
			{ "RideR", "Get in", V3(5.4, 4.4, 0.6), { "Passenger", "RearR", "RearL" } }, { "RideBack", "Get in the back", V3(-1.6, 4.2, 11.2), { "BenchL1", "BenchR1", "BenchL2", "BenchR2" } },
			{ "Hatch", "Roof gun", V3(1.8, 4.2, 11.2), { "Gunner" } },
		} },
}
---------------------------------------------------------------- helicopters (Dec 26: AircraftService flies them, AircraftClient has the physics)
--   Coalition: AH-64 type gunship, UH-60 type transport     Pact: Mi-24 type gunship, Mi-8 type transport
--   Gunship: the pilot has the rockets and the missiles, the gunner the cannon under the nose. Transport: rockets, two door guns, soldiers.
--   fly = how it flies: lift (thrust at full collective against its own weight), top speed, how fast it tilts and turns
local AIRSKIN = { bullet = 0.22, hmg = 0.75, cannon = 1, shell = 1.6, missile = 1.6, blast = 0.9 }
local function side(x, z) return V3(x, 0, z) end
local GUNSHIP_FLY = { lift = 1.52, top = 128, pitch = 26, roll = 38, rate = 62, yaw = 78, spool = 9, rotor = 29, fuel = 420 }
local HUNTER_FLY = { lift = 1.56, top = 128, pitch = 27, roll = 42, rate = 70, yaw = 88, spool = 8, rotor = 29, fuel = 400 }
local TRANSPORT_FLY = { lift = 1.38, top = 112, pitch = 22, roll = 30, rate = 42, yaw = 58, spool = 10, rotor = 32, fuel = 520 }
local function wings(guns, at) return { "Wings", seat = "Pilot", yaw = "WingYaw", pitch = "WingYaw", guns = guns, at = at } end
local function nose(gun, eye) return { "Nose", seat = "Gunner", yaw = "TurretYaw", pitch = "TurretGun", guns = { gun }, traverse = 120, elevate = 90, eye = eye } end
local function doors(l, r) return { "DoorL", seat = l, yaw = "DoorGunL", pitch = "DoorGunL", spin = "SpinL", guns = { "M134" }, centre = 90 }, { "DoorR", seat = r, yaw = "DoorGunR", pitch = "DoorGunR", spin = "SpinR", guns = { "M134" }, centre = -90 } end
local bhL, bhR = doors("Gunner1", "Gunner2")
local hpL, hpR = doors("Gunner1", "Gunner2")
V.AIR = {
	TLN_Apache = {
		air = true, name = "APACHE", line = "Two seats, one cannon, eight missiles.", side = "Coalition", nation = "Federation", class = "GUNSHIP", hp = 1700, armour = AIRSKIN, half = V3(4.2, 0, 17), fly = GUNSHIP_FLY,
		chassis = { 6.4, 2, 24, 0, 4.4, -1.5 }, disc = { 56, 0, 14.6, 0 }, feet = { V3(-4.2, 1, -8.7), V3(4.2, 1, -8.7), V3(0, 1, 33.8) },
		colliders = { { "Cabin", 7.2, 7.4, 29, 0, 6.8, -7 }, { "Boom", 2.4, 2.8, 27, 0, 7.2, 20.6 }, { "Fin", 0.8, 8, 4, 0, 12, 30.5 }, { "Wings", 20.4, 1.4, 4.4, 0, 5.8, 2.6 }, { "Engine", 9.6, 3.2, 11, 0, 9.4, 3 } },
		seats = { { "Pilot", "drive", V3(0, 6.5, -9.6), exit = "R" }, { "Gunner", "gunner", V3(0, 4.7, -16.4), exit = "L" } },
		prompts = { { "Left", "Get in", V3(-5, 4.2, -12.6), { "Pilot", "Gunner" } }, { "Right", "Get in", V3(5, 4.2, -12.6), { "Pilot", "Gunner" } } },
		mounts = { wings({ "HYDRA", "HELLFIRE" }, V3(0, 4.4, 1)), nose("M230", V3(0, 5, -24.6)) }, rockets = 2, missiles = 8, cam = { dist = 58, height = 23, pitch = -11 },
	},
	TLN_Hind = {
		air = true, name = "HIND", line = "A flying tank with room for eight.", side = "Pact", nation = "Union", class = "GUNSHIP", hp = 1700, armour = AIRSKIN, half = V3(4.6, 0, 20), fly = GUNSHIP_FLY,
		chassis = { 6.4, 2, 26, 0, 4.4, -1.5 }, disc = { 64, 0, 16.1, 0 }, feet = { V3(-6.3, 1, 4.3), V3(6.3, 1, 4.3), V3(0, 1, -13.8) },
		colliders = { { "Cabin", 7, 8.4, 30, 0, 6.6, -8 }, { "Engine", 5.4, 3.6, 18, 0, 12.4, -1 }, { "Boom", 2.6, 2.8, 33, 0, 7.9, 24 }, { "Fin", 0.8, 8, 6, 0, 12, 38 }, { "Wings", 24.6, 1.2, 5, 0, 7.2, 1.2 } },
		seats = { { "Pilot", "drive", V3(0, 7.0, -12), exit = "R" }, { "Gunner", "gunner", V3(0, 5.2, -17.4), exit = "L" } },
		rows = { 8, V3(1.2, 4.6, -6), 3.2, 1 },
		prompts = { { "Left", "Get in", V3(-5, 4.2, -14.6), { "Pilot", "Gunner" } }, { "Right", "Get in", V3(5, 4.2, -14.6), { "Pilot", "Gunner" } }, { "BackL", "Get in the back", V3(-5.4, 4, -4.2), "rideL" }, { "BackR", "Get in the back", V3(5.4, 4, -4.2), "rideR" } },
		mounts = { wings({ "S8", "ATAKA" }, V3(0, 4.9, 1)), nose("GSH23", V3(1.32, 2.6, -23)) }, rockets = 4, missiles = 8, cam = { dist = 64, height = 25, pitch = -11 },
	},
	TLN_Blackhawk = {
		air = true, name = "BLACK HAWK", line = "Two door guns, rockets, four soldiers.", side = "Coalition", nation = "Sakura", class = "TRANSPORT", hp = 1600, armour = AIRSKIN, half = V3(5.2, 0, 17), fly = TRANSPORT_FLY,
		chassis = { 8, 2, 24, 0, 4.2, -8 }, disc = { 62, 0, 14.6, -7 }, feet = { V3(-5.2, 1, -17.5), V3(5.2, 1, -17.5), V3(0, 1, 26) },
		colliders = { { "Cabin", 9.2, 6.4, 22, 0, 5.6, -14 }, { "Rear", 6.6, 5.6, 10, 0, 6.6, 2 }, { "Boom", 2.4, 2.6, 25, 0, 9.4, 19.5 }, { "Fin", 0.8, 8, 5, 0, 14, 30 }, { "Wings", 23, 1.2, 4.2, 0, 8.6, -10.2 }, { "Engine", 9, 3.2, 14, 0, 11.4, -4 } },
		seats = { { "Pilot", "drive", V3(2, 4.6, -21.4), exit = "R" }, { "CoPilot", "ride", V3(-2, 4.6, -21.4), exit = "L" }, { "Gunner1", "gunner", V3(-2.2, 4.6, -17.4), look = V3(-1, 0, 0), exit = "L", cam = { -2.2, 10, 3.6 } }, { "Gunner2", "gunner", V3(2.2, 4.6, -17.4), look = V3(1, 0, 0), exit = "R", cam = { 2.2, 10, 3.6 } },
			{ "Seat1", "ride", V3(3.36, 4.6, 2.2), exit = "R" }, { "Seat2", "ride", V3(1.16, 4.6, 2.2), exit = "R" }, { "Seat3", "ride", V3(-1.16, 4.6, 2.2), exit = "L" }, { "Seat4", "ride", V3(-3.36, 4.6, 2.2), exit = "L" } },
		prompts = { { "Fly", "Fly", V3(6.2, 4.4, -21.4), { "Pilot", "CoPilot" } }, { "Fly2", "Sit in front", V3(-6.2, 4.4, -21.4), { "CoPilot", "Pilot" } }, { "DoorGunL", "Door gun", V3(-6.4, 4.2, -17.0), { "Gunner1" } }, { "DoorGunR", "Door gun", V3(6.4, 4.2, -17.0), { "Gunner2" } },
			{ "RideL", "Get in the back", V3(-6.6, 3.8, -7), { "Seat4", "Seat3", "Seat2", "Seat1" } }, { "RideR", "Get in the back", V3(6.6, 3.8, -7), { "Seat1", "Seat2", "Seat3", "Seat4" } } },
		mounts = { wings({ "HYDRA" }, V3(0, 7.3, -11)), bhL, bhR }, rockets = 2, open = true, cam = { dist = 60, height = 22, pitch = -11 },
	},
	TLN_Hip = {
		air = true, name = "HIP", line = "Two door guns, rockets, eight soldiers.", side = "Pact", nation = "Union", class = "TRANSPORT", hp = 1600, armour = AIRSKIN, half = V3(5.6, 0, 21), fly = TRANSPORT_FLY,
		chassis = { 8, 2, 26, 0, 4.4, -1 }, disc = { 69, 0, 16.1, 0 }, feet = { V3(-7.5, 1, 5.5), V3(7.5, 1, 5.5), V3(0, 1, -16.4) },
		colliders = { { "Cabin", 9.6, 8.6, 36, 0, 6.4, -4 }, { "Engine", 5.6, 3.6, 18, 0, 12.4, -1 }, { "Boom", 2.8, 2.8, 32, 0, 9, 28 }, { "Fin", 0.8, 8, 6, 0, 13, 40 }, { "Tanks", 14.6, 3.4, 12, 0, 4.4, -0.2 }, { "Wings", 19.6, 1, 4, 0, 7.4, 0 } },
		seats = { { "Pilot", "drive", V3(2, 4.9, -17.2), exit = "R" }, { "CoPilot", "ride", V3(-2, 4.9, -17.2), exit = "L" }, { "Gunner1", "gunner", V3(-2.5, 4.0, -12.2), look = V3(-1, 0, 0), exit = "L", cam = { -2.2, 10, 3.6 } }, { "Gunner2", "gunner", V3(2.5, 4.0, -12.2), look = V3(1, 0, 0), exit = "R", cam = { 2.2, 10, 3.6 } } },
		rows = { 8, V3(3.6, 4.8, -5), 3.4, -1 },
		prompts = { { "Fly", "Fly", V3(6.4, 4.4, -18), { "Pilot", "CoPilot" } }, { "Fly2", "Sit in front", V3(-6.4, 4.4, -18), { "CoPilot", "Pilot" } }, { "DoorGunL", "Door gun", V3(-6.6, 4.2, -13.2), { "Gunner1" } }, { "DoorGunR", "Door gun", V3(6.6, 4.2, -13.2), { "Gunner2" } },
			{ "RideL", "Get in the back", V3(-6.6, 3.8, -8.6), "rideL" }, { "RideR", "Get in the back", V3(6.6, 3.8, -8.6), "rideR" } },
		mounts = { wings({ "S8" }, V3(0, 5.4, -1)), hpL, hpR }, rockets = 2, cam = { dist = 66, height = 25, pitch = -11 },
	},
	-- (Jan 1 2027) the second pair: lighter, quicker to turn, the same guns and the same skin on both sides
	TLN_Viper = {
		air = true, name = "VIPER", line = "AH-1Z. Thin as a knife, turns like one.", side = "Coalition", nation = "Federation", class = "GUNSHIP", hp = 1700, armour = AIRSKIN, half = V3(4.2, 0, 17), fly = HUNTER_FLY,
		chassis = { 6, 2, 24, 0, 4.0, -1.5 }, disc = { 58, 0, 14.6, 0 }, feet = { V3(-4.2, 1, -8.6), V3(4.2, 1, -8.6), V3(0, 1, 10) },
		colliders = { { "Cabin", 5.4, 7.2, 26, 0, 6.2, -9 }, { "Engine", 8.4, 3.4, 13, 0, 9.6, 3 }, { "Boom", 2.4, 2.8, 26, 0, 8.4, 22 }, { "Fin", 0.8, 8, 4, 0, 12.4, 34.5 }, { "Wings", 18.4, 1.2, 4.2, 0, 5.8, 0.8 } },
		seats = { { "Pilot", "drive", V3(0, 6.9, -11), exit = "R" }, { "Gunner", "gunner", V3(0, 6.0, -17), exit = "L" } },
		prompts = { { "Left", "Get in", V3(-4.6, 4.2, -13.4), { "Pilot", "Gunner" } }, { "Right", "Get in", V3(4.6, 4.2, -13.4), { "Pilot", "Gunner" } } },
		mounts = { wings({ "HYDRA", "HELLFIRE" }, V3(0, 4.2, 1)), nose("M197", V3(0, 5.2, -24)) }, rockets = 2, missiles = 8, cam = { dist = 58, height = 22, pitch = -11 },
	},
	TLN_Ka52 = {
		air = true, name = "KA-52", line = "Two rotors, no tail rotor, two men side by side.", side = "Pact", nation = "Union", class = "GUNSHIP", hp = 1700, armour = AIRSKIN, half = V3(4.6, 0, 18), fly = HUNTER_FLY, coaxial = true,
		chassis = { 6.4, 2, 24, 0, 4.2, -1.5 }, disc = { 58, 0, 17.8, 0 }, feet = { V3(-5, 1, 6.2), V3(5, 1, 6.2), V3(0, 1, -16) },
		colliders = { { "Cabin", 7, 7.4, 28, 0, 6.2, -11 }, { "Engine", 11, 3.4, 15, 0, 10, 2 }, { "Boom", 3, 3.4, 24, 0, 7.6, 18 }, { "Fin", 0.8, 8, 7, 0, 11.6, 31 }, { "Wings", 27.4, 1.2, 4.6, 0, 6.0, 1.2 } },
		seats = { { "Pilot", "drive", V3(1.44, 5.9, -13), exit = "R" }, { "Gunner", "gunner", V3(-1.44, 5.9, -13), exit = "L" } },
		prompts = { { "Left", "Get in", V3(-5.2, 4.2, -13), { "Gunner", "Pilot" } }, { "Right", "Get in", V3(5.2, 4.2, -13), { "Pilot", "Gunner" } } },
		mounts = { wings({ "S8", "ATAKA" }, V3(0, 4.4, 1)), (function() local n = nose("A42H", V3(0, 3, -21.2)) n.guns = { "A42H" } return n end)() }, rockets = 2, missiles = 8, cam = { dist = 60, height = 24, pitch = -11 },
	},
	-- (Jan 2 2027) the jets: they come in over your own start and never land. JetClient flies them; gun and four missiles
	TLN_F35 = {
		air = true, jet = true, name = "F-35", line = "You hear it after it has fired.", side = "Coalition", nation = "Sakura", class = "JET", hp = 1500, armour = AIRSKIN, half = V3(5, 0, 30), paint = Color3.fromRGB(104, 110, 116), fly = { top = 330, slow = 120, turn = 74, roll = 200, spool = 1, fuel = 240 },
		chassis = { 6, 3, 30, 0, 9, -2 }, feet = { V3(-5.6, 1, 4), V3(5.6, 1, 4), V3(0, 1, -17) },
		colliders = { { "Cabin", 7.4, 6.6, 58, 0, 8.8, -1 }, { "Wings", 42, 1.2, 13, 0, 9.4, 5 }, { "Tail", 27, 1, 8, 0, 9, 24 }, { "Fin", 14, 7.6, 8, 0, 13.6, 20 } },
		seats = { { "Pilot", "drive", V3(0, 9.6, -16.6), exit = "L" } }, prompts = { { "Fly", "Fly", V3(-5.4, 6, -16.6), { "Pilot" } } },
		mounts = { { "Wings", seat = "Pilot", yaw = "WingYaw", pitch = "WingYaw", guns = { "GAU22", "AGM65" }, at = V3(0, 4.8, -12.2) } }, missiles = 4, cam = { dist = 84, height = 24, pitch = -8 },
	},
	TLN_MiG29 = {
		air = true, jet = true, name = "MIG-29", line = "Two engines, no patience.", side = "Pact", nation = "Union", class = "JET", hp = 1500, armour = AIRSKIN, half = V3(5, 0, 32), paint = Color3.fromRGB(112, 124, 132), fly = { top = 330, slow = 120, turn = 74, roll = 200, spool = 1, fuel = 240 },
		chassis = { 6, 3, 30, 0, 9, -2 }, feet = { V3(-6, 1, 5), V3(6, 1, 5), V3(0, 1, -15) },
		colliders = { { "Cabin", 7, 6.4, 62, 0, 9, -2 }, { "Wings", 45, 1.2, 14, 0, 9.4, 6 }, { "Tail", 30, 1, 9, 0, 8.6, 26 }, { "Fin", 13, 9, 9, 0, 14.6, 22 } },
		seats = { { "Pilot", "drive", V3(0, 9.84, -17.12), exit = "L" } }, prompts = { { "Fly", "Fly", V3(-5.4, 6, -17), { "Pilot" } } },
		mounts = { { "Wings", seat = "Pilot", yaw = "WingYaw", pitch = "WingYaw", guns = { "GSH301", "KH29" }, at = V3(-3.6, 9.76, -18.2) } }, missiles = 4, cam = { dist = 88, height = 25, pitch = -8 },
	},
}
-- rows of soldiers: { how many, first seat (left and right of it), step back, +1 = back to back, looking out, -1 = along the walls, looking in }
for _, d in pairs(V.AIR) do
	local l, r = {}, {}
	if d.rows then
		for i = 1, d.rows[1] do
			local s = i % 2 == 1 and -1 or 1
			local p = d.rows[2]
			local n = "Seat" .. i
			d.seats[#d.seats + 1] = { n, "ride", V3(p.X * s, p.Y, p.Z + math.floor((i - 1) / 2) * d.rows[3]), look = V3(s * d.rows[4], 0, 0), exit = s < 0 and "L" or "R" }
			table.insert(s < 0 and l or r, n)
		end
	end
	for _, q in ipairs(d.prompts) do if type(q[4]) == "string" then local a, b_ = q[4] == "rideL" and l or r, q[4] == "rideL" and r or l local t = table.clone(a) for _, n in ipairs(b_) do t[#t + 1] = n end q[4] = t end end
end
function V.air(m) return m and V.AIR[m:GetAttribute("Vehicle") or m.Name] end
function V.any(m) return V.of(m) or V.air(m) or V.car(m) end
local CARSEATS = { { "DriveSeat", "drive" }, { "Gunner", "gunner" }, { "Passenger", "ride" }, { "RearR", "ride" }, { "RearL", "ride" }, { "BenchL1", "ride" }, { "BenchR1", "ride" }, { "BenchL2", "ride" }, { "BenchR2", "ride" } }
for _, c in pairs(V.CARS) do c.car, c.seats, c.half, c.class = true, CARSEATS, V3(4.6, 0, 10.4), "TRUCK" end
function V.car(model) return model and V.CARS[model:GetAttribute("Vehicle") or model.Name] end
-- the truck of an army
function V.carOf(nation) return V.SIDE[nation or ""] == "Pact" and "TLN_Tigr" or "TLN_HMV" end
function V.get(name) return V.LIST[name or ""] end
function V.of(model) return model and V.LIST[model:GetAttribute("Vehicle") or model.Name] end
-- where people stand when they get out: beside it, behind it, in front of it
function V.exits(d) return { L = V3(-d.half.X - 2.6, 0, -1), R = V3(d.half.X + 2.6, 0, -1), Rear = V3(0, 0, d.half.Z + ((d.ramped or d.name == "BRADLEY") and 7.8 or 3)), Front = V3(0, 0, -d.half.Z - 4) } end
function V.boardTime(d, seatName) -- how long getting in takes (VehicleBoarding draws it, VehicleService waits for it)
	for _, s in ipairs(d and d.seats or {}) do if s[1] == seatName then return s.ramp and 1.5 or s.deck and 1.4 or s.cab and 1.3 or 2.1 end end
	return 1.15
end
-- pictures (Dec 26): every vehicle from above, hull and turret apart, 256 px = 54 studs, nose up; and what the gunner looks through
V.TOP = { image = "rbxassetid://127877198954174", cell = 256,
	TLN_Bradley = { hull = { 0, 0 }, turret = { 1, 0 }, pivot = { 0.4, 0.88 } }, TLN_Abrams = { hull = { 0, 1 }, turret = { 1, 1 }, pivot = { 0, 0.24 } },
	TLN_T80 = { hull = { 0, 2 }, turret = { 1, 2 }, pivot = { 0, -0.88 } }, TLN_T14 = { hull = { 0, 3 }, turret = { 1, 3 }, pivot = { 0, 1.68 } },
	TLN_HMV = { hull = { 2, 0 }, turret = { 3, 0 }, pivot = { 0, 2 }, zoom = 1.55 }, TLN_Tigr = { hull = { 2, 1 }, turret = { 3, 1 }, pivot = { 0, 2 }, zoom = 1.55 },
	TLN_Apache = { hull = { 2, 2 }, span = 84 }, TLN_Blackhawk = { hull = { 3, 2 }, span = 84 }, TLN_Hind = { hull = { 2, 3 }, span = 84 }, TLN_Hip = { hull = { 3, 3 }, span = 84 } }
local T2, T3 = "rbxassetid://113338604498742", "rbxassetid://107550579067656"
for i, q in ipairs({ { "TLN_Leopard", 0, -0.4 }, { "TLN_T90", 0, -1.04 }, { "TLN_BMPT", 0, -1.2 }, { "TLN_BTR80", 0, -2.48 }, { "TLN_LAV25", 0, 1.68 }, { "TLN_AAV7", 3.12, -4.88 }, { "TLN_HIMARS", 0, 6.48 }, { "TLN_Grad", 0, 6 } }) do
	local c, r = (i - 1) % 2 * 2, math.floor((i - 1) / 2)
	V.TOP[q[1]] = { image = T2, hull = { c, r }, turret = { c + 1, r }, pivot = { q[2], q[3] } }
end
for i, n in ipairs({ "TLN_Viper", "TLN_Ka52", "TLN_F35", "TLN_MiG29" }) do V.TOP[n] = { image = T3, hull = { i - 1, 0 }, span = 84 } end
V.SIGHT = { Coalition = "rbxassetid://92851934765157", Pact = "rbxassetid://71814645620380" }
V.ROLE = { DriveSeat = "DRIVER", Gunner = "GUNNER", Commander = "COMMANDER", Pilot = "PILOT", Gunner1 = "LEFT GUN", Gunner2 = "RIGHT GUN" }
V.LOCKS = { "EVERYONE", "FRIENDS", "LOCKED" } -- who may get in: [L]
V.HATCH = { DriveSeat = true, Commander = true } -- who can put his head out: [F]
function V.isCrew(d, seatName) for _, s in ipairs(d and d.seats or {}) do if s[1] == seatName then return s[2] ~= "ride" end end return false end
function V.seat(d, seatName) for _, s in ipairs(d and d.seats or {}) do if s[1] == seatName then return s end end return nil end

return V
