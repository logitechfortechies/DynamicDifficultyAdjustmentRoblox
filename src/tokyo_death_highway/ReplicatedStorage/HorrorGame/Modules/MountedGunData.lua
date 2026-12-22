--!nocheck
-- MountedGunData (shared, Dec 11 2026): vehicle-mounted guns (MountedGunService / MountedGunClient).
-- A vehicle carries a Mounts folder; each Configuration names its Seat, Gun (a key here) and the
-- moving parts: Yaw (turns about vehicle up) and Pitch (elevates; may be the same part as Yaw).
-- Angles in degrees, in vehicle space: yaw 0 = straight ahead, + = toward the vehicle's left.
--   yawCentre / yawLimit : the arc (nil limit = all the way round)
--   rate                 : rounds per second (server-simulated)
--   heatPerShot / cool   : heat 0..1; at 1 the gun locks for overheatLock s and cools to 0
return {
	M2 = {
		label = "12.7MM HMG", kana = "12.7mm重機関銃",
		rate = 8.5, damage = 58, headMult = 1.6, spread = 0.85, range = 650,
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
		rate = 30, damage = 16, headMult = 1.5, spread = 1.6, range = 520,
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
}
