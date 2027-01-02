--!nocheck
-- MountedGunData (shared, Dec 11 2026; cannons, shells and missiles Dec 26 2026): vehicle-mounted guns (MountedGunService / MountedGunClient).
-- A vehicle carries a Mounts folder; each Configuration names its Seat, Gun or Guns (keys here, "M242,M240C,TOW": the keys 1 2 3 choose) and the
-- moving parts: Yaw (turns about vehicle up) and Pitch (elevates; may be the same part as Yaw). AltSeat = who has the gun while Seat is empty.
-- Angles in degrees, in vehicle space (a gun on a turret: in the turret's space): yaw 0 = straight ahead, + = to the left.
--   kind      "bullet" (default) a ray and a hit; "cannon" fast rounds that burst; "shell" one big round, then loading; "missile" flies where you look
--   rate      rounds per second        heatPerShot / cool / overheatLock   for guns that get hot
--   mag, reload, gap                   for guns that load: rounds, seconds to load them, seconds between two
--   vehicle   damage to a vehicle (ArmourService: armour and facing change it); hurt = what the armour table calls it
--   splash    { r = radius, dmg = to people and anomalies, building = to houses, players = to players }
--   muzzle    the attachment the round leaves from
--   ammo      the kinds of rounds it carries: { id, n = how many, whatever is different from the gun itself }. The keys 1 2 choose.
--             AP goes through armour, HE is for people and houses. No ammo list and no total = it never runs dry.
--   total     how many rounds a gun with one kind carries
--   pen, heat millimetres of steel it goes through: a dart or a bullet (pen), a shaped charge (heat). ArmourData has the plates.
--   kind "lob" rockets that fly in an arc to a place the gunner chose from above (RocketClient): min, max = how near and how far
local DATA = {
	M2 = {
		label = "12.7MM HMG", kana = "12.7mm重機関銃",
		rate = 8.5, damage = 58, headMult = 1.6, spread = 0.85, range = 650, hurt = "hmg", vehicle = 58,
		building = 0.6,       -- x damage to buildings (GameHooks.WorldShot): breaches a facade in a few bursts, a block takes ~15 s of fire
		pitchMin = -12, pitchMax = 40, yawCentre = 0, yawLimit = nil,
		traverse = 150, elevate = 90,   -- deg/s the gun can follow the crosshair
		heatPerShot = 1 / 75, cool = 0.32, overheatLock = 2.6,
		noise = 210,
		sound = "rbxassetid://115357684629977", soundPitch = 0.72, soundVolume = 1.8,
		tracerEvery = 2, flash = 3.2,
		camDist = 12, camHeight = 4.2, zoom = 1.9,
	},
	M134 = {
		label = "7.62MM MINIGUN", kana = "ミニガン",
		rate = 30, damage = 16, headMult = 1.5, spread = 1.6, range = 520, hurt = "bullet", vehicle = 16,
		building = 0.5,
		pitchMin = -70, pitchMax = 15, yawCentre = 90, yawLimit = 80,
		traverse = 170, elevate = 120,
		heatPerShot = 1 / 240, cool = 0.28, overheatLock = 2.2,
		spinUp = 0.45,           -- barrels spin up before rounds come out
		noise = 240,
		sound = "rbxassetid://115357684629977", soundPitch = 1.25, soundVolume = 1.4,
		tracerEvery = 3, flash = 2.4,
		camDist = 9, camHeight = 3.2, zoom = 1.6,
	},
	---------------------------------------------------------------- the guns of the tanks
	-- roof guns: the same gun on both sides (Alex: no side has the better gun)
	M2R = { label = "12.7MM ROOF GUN", rate = 8, damage = 58, headMult = 1.6, spread = 0.7, range = 700, hurt = "hmg", vehicle = 58, building = 0.6,
		heatPerShot = 1 / 70, cool = 0.32, overheatLock = 2.6, noise = 210, sound = "rbxassetid://115357684629977", soundPitch = 0.72, soundVolume = 1.8, tracerEvery = 2, flash = 3.2, zoom = 2.6, pitchMin = -12, pitchMax = 50, traverse = 130, elevate = 80 },
	NSVT = { label = "12.7MM ROOF GUN", rate = 8, damage = 58, headMult = 1.6, spread = 0.7, range = 700, hurt = "hmg", vehicle = 58, building = 0.6,
		heatPerShot = 1 / 70, cool = 0.32, overheatLock = 2.6, noise = 210, sound = "rbxassetid://115357684629977", soundPitch = 0.66, soundVolume = 1.8, tracerEvery = 2, flash = 3.2, zoom = 2.6, pitchMin = -12, pitchMax = 50, traverse = 130, elevate = 80 },
	KORD = { label = "12.7MM ROOF GUN", rate = 8, damage = 58, headMult = 1.6, spread = 0.7, range = 700, hurt = "hmg", vehicle = 58, building = 0.6,
		heatPerShot = 1 / 70, cool = 0.32, overheatLock = 2.6, noise = 210, sound = "rbxassetid://115357684629977", soundPitch = 0.68, soundVolume = 1.8, tracerEvery = 2, flash = 3.2, zoom = 2.6, pitchMin = -12, pitchMax = 50, traverse = 130, elevate = 80 },
	-- next to the big gun
	M240C = { label = "7.62MM MACHINE GUN", muzzle = "Coax", rate = 11, damage = 26, headMult = 1.6, spread = 0.55, range = 600, hurt = "bullet", vehicle = 20, building = 0.4,
		heatPerShot = 1 / 130, cool = 0.3, overheatLock = 2.2, noise = 170, sound = "rbxassetid://115357684629977", soundPitch = 1, soundVolume = 1.3, tracerEvery = 3, flash = 1.8, zoom = 3.4 },
	PKTM = { label = "7.62MM MACHINE GUN", muzzle = "Coax", rate = 11, damage = 26, headMult = 1.6, spread = 0.55, range = 600, hurt = "bullet", vehicle = 20, building = 0.4,
		heatPerShot = 1 / 130, cool = 0.3, overheatLock = 2.2, noise = 170, sound = "rbxassetid://115357684629977", soundPitch = 0.94, soundVolume = 1.3, tracerEvery = 3, flash = 1.8, zoom = 3.4 },
	-- the Bradley
	M242 = { label = "25MM CANNON", kind = "cannon", rate = 3.4, damage = 72, headMult = 1.2, spread = 0.28, range = 900, hurt = "cannon", vehicle = 95,
		splash = { r = 6, dmg = 46, building = 70, players = 22 }, heatPerShot = 1 / 32, cool = 0.24, overheatLock = 3.2, noise = 240,
		sound = "rbxassetid://115357684629977", soundPitch = 0.5, soundVolume = 2.2, tracerEvery = 1, flash = 4.6, kick = 0.35, zoom = 4 },
	TOW = { label = "MISSILES", kind = "missile", muzzle = "Missile", mag = 2, reload = 16, gap = 1.3, spread = 0, range = 1000, speed = 210, hurt = "missile", vehicle = 1700, damage = 300,
		splash = { r = 17, dmg = 300, building = 720, players = 80 }, noise = 280, sound = "rbxassetid://122942867574393", soundPitch = 1, soundVolume = 2, flash = 6, zoom = 4 },
	-- the big ones
	M256 = { label = "120MM GUN", kind = "shell", mag = 1, reload = 6, gap = 6, spread = 0.06, range = 1200, speed = 950, hurt = "shell", vehicle = 1450, damage = 400,
		splash = { r = 18, dmg = 340, building = 760, players = 90 }, noise = 320, sound = "rbxassetid://9114361763", soundPitch = 0.82, soundVolume = 3, flash = 12, kick = 5, zoom = 5 },
	D125 = { label = "125MM GUN", kind = "shell", mag = 1, reload = 6, gap = 6, spread = 0.06, range = 1200, speed = 950, hurt = "shell", vehicle = 1450, damage = 400,
		splash = { r = 18, dmg = 340, building = 760, players = 90 }, noise = 320, sound = "rbxassetid://9114361763", soundPitch = 0.76, soundVolume = 3, flash = 12, kick = 5, zoom = 5 },
	A82 = { label = "125MM GUN", kind = "shell", mag = 1, reload = 4.6, gap = 4.6, spread = 0.03, range = 1200, speed = 1050, hurt = "shell", vehicle = 1750, damage = 450,
		splash = { r = 20, dmg = 380, building = 860, players = 100 }, noise = 330, sound = "rbxassetid://9114361763", soundPitch = 0.72, soundVolume = 3, flash = 13, kick = 4.4, zoom = 6 },
	---------------------------------------------------------------- helicopters: the same numbers on both sides
	-- under the nose
	M230 = { label = "30MM CANNON", kind = "cannon", rate = 6.5, damage = 66, headMult = 1.2, spread = 0.5, range = 900, speed = 900, hurt = "cannon", vehicle = 60, splash = { r = 5, dmg = 42, building = 55, players = 20 },
		heatPerShot = 1 / 46, cool = 0.26, overheatLock = 3, noise = 240, sound = "rbxassetid://115357684629977", soundPitch = 0.56, soundVolume = 2.1, tracerEvery = 1, flash = 4.2, kick = 0, zoom = 4, yawLimit = 100, pitchMin = -58, pitchMax = 9, total = 600 },
	-- under the wings
	HYDRA = { label = "ROCKETS", kind = "cannon", rocket = true, muzzle = "Rocket1", muzzles = { "Rocket1", "Rocket2" }, rate = 4.5, damage = 130, headMult = 1, spread = 0.5, range = 1000, speed = 430, hurt = "cannon", vehicle = 150, splash = { r = 10, dmg = 130, building = 240, players = 45 },
		noise = 250, sound = "rbxassetid://122942867574393", soundPitch = 1.35, soundVolume = 1.3, tracerEvery = 1, flash = 5, kick = 0, zoom = 1.8, yawLimit = 5, pitchMin = -20, pitchMax = 10, total = 38 },
	HELLFIRE = { label = "MISSILES", kind = "missile", muzzle = "Rail", rails = true, mag = 1, reload = 1.6, gap = 1.6, spread = 0, range = 1200, speed = 250, hurt = "missile", vehicle = 1700, damage = 300, splash = { r = 17, dmg = 300, building = 720, players = 80 },
		noise = 280, sound = "rbxassetid://122942867574393", soundPitch = 1, soundVolume = 2, flash = 6, zoom = 3, yawLimit = 35, pitchMin = -50, pitchMax = 15 },
}
-- (Jan 1 2027) the second wave
local function like(id, t) local d = table.clone(DATA[id]) for k, v in pairs(t) do d[k] = v end return d end
DATA.L55 = like("M256", { label = "120MM LONG GUN", vehicle = 1550, soundPitch = 0.78 })
DATA.D125M = like("D125", { label = "125MM GUN", vehicle = 1550, soundPitch = 0.74 })
DATA.M242L = like("M242", { label = "25MM CANNON" })
DATA.A72 = like("M242", { label = "30MM CANNON", soundPitch = 0.46 })
DATA.A42 = like("M242", { label = "TWIN 30MM CANNONS", rate = 6, heatPerShot = 1 / 52, muzzle = "MuzzleL", muzzles = { "MuzzleL", "MuzzleR" }, soundPitch = 0.47 })
DATA.MK19 = like("M242", { label = "40MM GRENADES", rate = 3, damage = 60, vehicle = 110, speed = 330, spread = 0.7, range = 700, splash = { r = 10, dmg = 90, building = 130, players = 38 }, heatPerShot = 1 / 40, soundPitch = 0.34, soundVolume = 1.7, flash = 3, zoom = 3 })
DATA.M2T = like("M2R", { label = "12.7MM MACHINE GUN", muzzle = "Coax" })
DATA.ATAKAG = like("TOW", { label = "MISSILES", muzzle = "Tube1", muzzles = { "Tube1", "Tube2", "Tube3", "Tube4" }, mag = 4, reload = 22, gap = 1.4, speed = 230 })
DATA.M197 = like("M230", { label = "20MM CANNON", soundPitch = 0.68 })
DATA.A42H = like("M230", { label = "30MM CANNON", soundPitch = 0.5, yawLimit = 30, pitchMin = -40, pitchMax = 5 })
DATA.GMLRS = { label = "HEAVY ROCKETS", kind = "lob", mag = 6, reload = 42, gap = 1.3, spread = 0, near = 9, range = 1200, min = 130, max = 1000, pace = 300, hurt = "missile", vehicle = 1300, damage = 320, total = 18,
	splash = { r = 22, dmg = 340, building = 900, players = 110 }, noise = 320, sound = "rbxassetid://122942867574393", soundPitch = 0.7, soundVolume = 2.6, flash = 10, kick = 1.4, zoom = 1 }
DATA.M21OF = { label = "ROCKET SALVO", kind = "lob", rocket = true, mag = 40, reload = 60, gap = 0.5, spread = 0, near = 26, range = 1200, min = 130, max = 1000, pace = 300, hurt = "missile", vehicle = 300, damage = 130, total = 120,
	splash = { r = 12, dmg = 140, building = 210, players = 50 }, noise = 300, sound = "rbxassetid://122942867574393", soundPitch = 1.1, soundVolume = 1.9, flash = 7, kick = 0.5, zoom = 1 }
DATA.GSH23 = table.clone(DATA.M230) DATA.GSH23.label, DATA.GSH23.soundPitch = "23MM CANNON", 0.62
DATA.S8 = table.clone(DATA.HYDRA) DATA.S8.soundPitch = 1.28
DATA.ATAKA = table.clone(DATA.HELLFIRE) DATA.ATAKA.soundPitch = 0.94
DATA.RAILS = { 1, 5, 3, 7, 2, 6, 4, 8 } -- which missile leaves first
-- (Jan 2 2027) the jets: a gun for one short pass, four missiles that fly to what is under the cross
DATA.GAU22 = like("M230", { label = "25MM CANNON", rate = 16, damage = 60, vehicle = 62, speed = 1300, range = 1500, spread = 0.35, yawLimit = 3, pitchMin = -4, pitchMax = 4, soundPitch = 1.25, zoom = 2 })
DATA.GSH301 = like("M230", { label = "30MM CANNON", rate = 16, damage = 60, vehicle = 62, speed = 1300, range = 1500, spread = 0.35, yawLimit = 3, pitchMin = -4, pitchMax = 4, soundPitch = 0.9, zoom = 2 })
DATA.AGM65 = like("HELLFIRE", { speed = 420, range = 1600, gap = 2, reload = 2, yawLimit = 30, pitchMin = -40, pitchMax = 20, zoom = 2 })
DATA.KH29 = like("HELLFIRE", { speed = 420, range = 1600, gap = 2, reload = 2, yawLimit = 30, pitchMin = -40, pitchMax = 20, zoom = 2 })
DATA.DROP = 58 -- studs/s2: how fast a big round falls on its way. The sight allows for the distance you measured with [T].
local function rounds(id, list) DATA[id].ammo = list end
rounds("M242", { { id = "AP", n = 150, line = "ARMOUR", vehicle = 95, damage = 72, splash = { r = 3.5, dmg = 16, building = 30, players = 10 } },
	{ id = "HE", n = 150, line = "PEOPLE, HOUSES", vehicle = 40, damage = 64, splash = { r = 8, dmg = 66, building = 100, players = 28 } } })
rounds("TOW", { { id = "AT", n = 6, line = "ARMOUR" } })
rounds("ATAKAG", { { id = "AT", n = 8, line = "ARMOUR" } })
for _, id in ipairs({ "M242L", "A72", "A42" }) do DATA[id].ammo = nil end
local function fast(id, n) rounds(id, { { id = "AP", n = n, line = "ARMOUR", vehicle = 95, damage = 72, splash = { r = 3.5, dmg = 16, building = 30, players = 10 } }, { id = "HE", n = n, line = "PEOPLE, HOUSES", vehicle = 40, damage = 64, splash = { r = 8, dmg = 66, building = 100, players = 28 } } }) end
fast("M242L", 150) fast("A72", 150) fast("A42", 260)
DATA.MK19.ammo, DATA.MK19.total = nil, 192
for _, id in ipairs({ "HELLFIRE", "ATAKA" }) do rounds(id, { { id = "AT", n = 8, line = "ARMOUR" } }) end
local function tankGun(id, ap) -- the same on both sides
	rounds(id, { { id = "AP", n = 20, line = "ARMOUR", vehicle = ap, damage = 420, splash = { r = 7, dmg = 130, building = 340, players = 45 } },
		{ id = "HE", n = 16, line = "PEOPLE, HOUSES", vehicle = math.floor(ap * 0.42), damage = 340, speed = 760, splash = { r = 21, dmg = 380, building = 880, players = 105 } } })
end
tankGun("M256", 1450) tankGun("D125", 1450) tankGun("A82", 1750) tankGun("L55", 1550) tankGun("D125M", 1550)
for _, id in ipairs({ "M240C", "PKTM" }) do DATA[id].total = 1400 end
for _, id in ipairs({ "M2R", "NSVT", "KORD", "M2T" }) do DATA[id].total = 600 end
for _, id in ipairs({ "M242", "M242L", "A72", "A42" }) do DATA[id].speed = 900 end
-- what it goes through, in millimetres (the same on both sides)
for id, mm in pairs({ M2 = 24, M2R = 24, M2T = 24, NSVT = 24, KORD = 24, M134 = 9, M240C = 9, PKTM = 9, M242 = 110, M242L = 110, A72 = 115, A42 = 115, M256 = 740, D125 = 740, L55 = 790, D125M = 790, A82 = 830 }) do DATA[id].pen = mm end
for id, mm in pairs({ MK19 = 60, M230 = 50, GSH23 = 50, M197 = 50, A42H = 50, HYDRA = 110, S8 = 110, TOW = 950, ATAKAG = 950, HELLFIRE = 1000, ATAKA = 1000, AGM65 = 1000, KH29 = 1000, GAU22 = 55, GSH301 = 55, GMLRS = 300, M21OF = 70 }) do DATA[id].heat = mm end
for id, mm in pairs({ M242 = 25, M242L = 25, A72 = 30, A42 = 30, M256 = 90, D125 = 90, L55 = 95, D125M = 95, A82 = 95 }) do DATA[id].ammo[2].pen = mm end -- HE: a loud bang on thick steel, the end of a thin one
-- a gun with its round: what is not in the round comes from the gun
function DATA.round(id, k)
	local d = DATA[id]
	local a = d and d.ammo and d.ammo[k or 1]
	if not a then return d end
	if not a.full then local f = table.clone(d) for x, v in pairs(a) do if x ~= "id" and x ~= "n" then f[x] = v end end f.load = a.id a.full = f end
	return a.full
end
-- the invisible walls round the map (Town.Bounds): a round and a rocket fly through them
local edges, looked = {}, -99
function DATA.edges()
	if #edges > 0 or os.clock() - looked < 20 then return edges end
	looked = os.clock()
	local w = workspace:FindFirstChild("WardDistricts") or workspace
	for _, f in ipairs(w:GetDescendants()) do
		if f.Name == "Stop" and f:IsA("BasePart") and f.Transparency >= 1 then edges[#edges + 1] = f end
	end
	return edges
end
return DATA
