--!nocheck
-- HighwayConfig (ModuleScript, ReplicatedStorage/HorrorGame/Modules/HighwayConfig)
-- Master specification for TOKOYO DEATH HIGHWAY (常世死道) — 360 KM Massive Roadtrip Overhaul!
--   * Full 360 km the Northern Province-to-Tokoyo Bay expedition (7 distinct Japanese highway biomes!)
--   * 100% ground-level enterable roadside buildings + lush non-barebones canyon/forest/skyline scenery
--   * Helpful Blocky R15 NPCs along the entire highway (Traders, Soldiers, Police, Riot, Medics,
--     Doctors, Paramedics, Mechanics, Cooks, Hunters, Marksmen, Shrine Keepers)
--   * Real animated Kestrel 2 Helicopter Extraction + Raijin 1-1 Gunship Close Air Support
--   * Zero floating-point jitter via 10 km Torii Fog Tunnel seamless Z -> 0 re-origin.

local HighwayConfig = {}

HighwayConfig.MODE_NAME        = "Endless"
HighwayConfig.TITLE            = "TOKOYO DEATH HIGHWAY"
HighwayConfig.JP_TITLE         = "常世死道"
HighwayConfig.STUDS_PER_KM     = 750       -- 10 km = 7,500 studs (crisp driving pace & zero float drift!)
HighwayConfig.WAYSTATION_KM    = 10        -- Safe Shrine Waystation + Helipad + Torii Tunnel every 10 km
HighwayConfig.BARRIER_ZERO_KM  = 360       -- 360 KM Tokoyo Bay Quarantine Gate final climax (then ∞ Overdrive!)
HighwayConfig.CHUNK_LEN        = 240       -- studs per expressway chunk along -Z
HighwayConfig.ROAD_WIDTH       = 48        -- spacious 4-lane Japanese expressway deck
HighwayConfig.SHOULDER_WIDTH   = 16        -- smooth paved pull-off shoulders
HighwayConfig.GROUND_Y         = 3         -- exact road & interior floor datum
HighwayConfig.STREAM_AHEAD     = 5         -- chunks generated ahead of convoy (~1,200 studs)
HighwayConfig.STREAM_BEHIND    = 3         -- chunks retained behind convoy (~720 studs)
HighwayConfig.MAX_WELDED_CARGO = 16        -- max physical welded items on HMV roof/bed

-- Hero Vehicle tuning (extends existing TLN_HMV + TLN_Turret)
HighwayConfig.VEHICLE = {
	TemplateName          = "TLN_HMV",
	TurretTemplate        = "TLN_Turret",
	MaxFuel               = 100,
	FuelTankBonusPerTier  = 45,        -- Tank Expansion upgrade (+45 capacity per tier!)
	MaxSpiritFuel         = 100,
	FuelBurnPerStud       = 0.0055,    -- ~65% tank per 10 km leg -> encourages fun gas/konbini pit stops
	IdleFuelBurnPerSec    = 0.035,
	SpiritFuelBurnMul     = 1.22,
	SpiritSpeedBonus      = 1.28,      -- +28% top speed when burning Kegare Spirit Oil
	EngineSpeedPerTier    = 0.14,      -- +14% base speed per Turbo Diesel tune tier
	BaseHullHP            = 1100,
	ArmorHPPerTier        = 500,       -- Tier 0=1100, 1=1600, 2=2100, 3=2600
	PlowDamageReduction   = { 0.0, 0.45, 0.78 },
	TurretAmmoPerRefill   = 220,
}

-- Day / Dusk / Nightfall (Hyakki Yagyo) Cycle
HighwayConfig.CYCLE = {
	DayDurationSec        = 260,
	DuskWarningSec        = 30,
	NightDurationSec      = 145,
	BloodMoonEveryLeg     = 3,         -- Blood Moon every 3rd 10 km leg (30, 60, 90... & 300+ km!)
}

-- Air Support & Helicopter Extraction tuning
HighwayConfig.AIR_SUPPORT = {
	GunshipCostYen        = 1200,      -- Any player can call Raijin 1-1 for ¥1,200 (FREE for Gunship pass!)
	GunshipCooldownSec    = 75,
	HeliExtractDuration   = 60,        -- 60s Kestrel 2 inbound + door gunner cover fire
	HeliBoardDuration     = 9,         -- 9s on the Helipad/LZ for squad boarding
	FlareExtractCostYen   = 0,         -- Free if holding FlareGun or at a Waystation Helipad!
}

-- 0 -> 360 km Biome Progression (7 Iconic Japanese Highway Regions + ∞ Overdrive beyond 360 km!)
HighwayConfig.BIOMES = {
	{
		id = "ShimokawaPass",
		minKm = 0, maxKm = 40,
		name = "YOMIKAWA SNOWY CEDAR PASS",
		jp = "夜見川針葉峠",
		weather = "NightDrizzle",
		fogColor = Color3.fromRGB(54, 64, 82),
		fogEnd = 520,
		groundColor = Color3.fromRGB(92, 102, 108),
		groundMat = Enum.Material.Snow,
		cliffColor = Color3.fromRGB(62, 68, 74),
		treeStyle = "hokkaido",
		skyline = "rural",
		poiWeights = { Konbini = 4, GasStation = 4, Koban = 3, ServiceArea = 3, Shrine = 2, Motel = 2, MilitaryPost = 2 },
		hostiles = {
			{ tpl = "Anom_OfficeLady", typ = "Ganado",       w = 24 },
			{ tpl = "Anom_Tourist",    typ = "Ganado",       w = 22 },
			{ tpl = "Anom_Chef",       typ = "Cook",         w = 16 },
			{ tpl = "Anom_Courier",    typ = "GanadoSprint", w = 18 },
			{ tpl = "Anom_Soldier",    typ = "Soldier",      w = 12 },
			{ tpl = "Anom_Crawler",    typ = "Crawler",      w = 8  },
		},
		bossAtEnd = "Shogun",
	},
	{
		id = "AsahikawaIndustrial",
		minKm = 40, maxKm = 90,
		name = "NORTHERN FREIGHT LINE",
		jp = "北部貨物線",
		weather = "SteadyRain",
		fogColor = Color3.fromRGB(46, 54, 68),
		fogEnd = 460,
		groundColor = Color3.fromRGB(64, 68, 62),
		groundMat = Enum.Material.Ground,
		cliffColor = Color3.fromRGB(58, 60, 64),
		treeStyle = "pine",
		skyline = "industrial",
		poiWeights = { GasStation = 4, MilitaryPost = 3, Koban = 3, ServiceArea = 3, Konbini = 3, DeadTown = 2, Clinic = 2 },
		hostiles = {
			{ tpl = "Anom_Courier",    typ = "GanadoSprint", w = 22 },
			{ tpl = "Anom_Yakuza",     typ = "Enforcer",     w = 18 },
			{ tpl = "Anom_Chef",       typ = "Cook",         w = 14 },
			{ tpl = "Anom_OfficeLady", typ = "Ganado",       w = 14 },
			{ tpl = "Anom_Riot",       typ = "Riot",         w = 12 },
			{ tpl = "Anom_Hazmat",     typ = "Bloater",      w = 10 },
			{ tpl = "Anom_Screamer",   typ = "Screamer",     w = 10 },
		},
		bossAtEnd = "Tengu",
	},
	{
		id = "TohokuAutumnGorge",
		minKm = 90, maxKm = 150,
		name = "THE AUTUMN GORGE",
		jp = "紅葉渓谷",
		weather = "NightDrizzle",
		fogColor = Color3.fromRGB(58, 48, 52),
		fogEnd = 440,
		groundColor = Color3.fromRGB(68, 72, 50),
		groundMat = Enum.Material.Grass,
		cliffColor = Color3.fromRGB(70, 62, 56),
		treeStyle = "autumn",
		skyline = "shrine_hills",
		poiWeights = { Shrine = 4, Motel = 3, ServiceArea = 3, GasStation = 3, Konbini = 3, Clinic = 2, MilitaryPost = 2 },
		hostiles = {
			{ tpl = "Anom_Drowned",    typ = "Drowned",      w = 20 },
			{ tpl = "Anom_Bride",      typ = "Hanayome",     w = 16 },
			{ tpl = "Anom_Yakuza",     typ = "Enforcer",     w = 16 },
			{ tpl = "Anom_Riot",       typ = "Riot",         w = 14 },
			{ tpl = "Anom_Hazmat",     typ = "Bloater",      w = 14 },
			{ tpl = "Anom_Gaki",       typ = "Gaki",         w = 12 },
			{ tpl = "Anom_Brute",      typ = "Tank",         w = 8  },
		},
		bossAtEnd = "Shogun",
	},
	{
		id = "SendaiStormViaduct",
		minKm = 150, maxKm = 210,
		name = "THE STORM BRIDGE",
		jp = "暴風高架",
		weather = "HeavyStorm",
		fogColor = Color3.fromRGB(34, 44, 62),
		fogEnd = 390,
		groundColor = Color3.fromRGB(54, 62, 58),
		groundMat = Enum.Material.Slate,
		cliffColor = Color3.fromRGB(50, 56, 64),
		treeStyle = "pine",
		skyline = "industrial",
		poiWeights = { MilitaryPost = 4, Clinic = 3, GasStation = 3, ServiceArea = 3, Koban = 3, DeadTown = 2, Shrine = 2 },
		hostiles = {
			{ tpl = "Anom_Drowned",     typ = "Drowned",    w = 18 },
			{ tpl = "Anom_Firefighter", typ = "Smokeeater", w = 14 },
			{ tpl = "Anom_Riot",        typ = "Riot",       w = 16 },
			{ tpl = "Anom_Hazmat",      typ = "Bloater",    w = 16 },
			{ tpl = "Anom_Bride",       typ = "Hanayome",   w = 14 },
			{ tpl = "Anom_Yakuza",      typ = "Enforcer",   w = 12 },
			{ tpl = "Anom_Brute",       typ = "Tank",       w = 10 },
		},
		bossAtEnd = "Tengu",
	},
	{
		id = "KantoDeadSuburbs",
		minKm = 210, maxKm = 270,
		name = "THE DEAD SUBURBS",
		jp = "廃墟郊外",
		weather = "SteadyRain",
		fogColor = Color3.fromRGB(44, 46, 58),
		fogEnd = 410,
		groundColor = Color3.fromRGB(62, 64, 62),
		groundMat = Enum.Material.Concrete,
		cliffColor = Color3.fromRGB(60, 62, 68),
		treeStyle = "sakura",
		skyline = "suburbs",
		poiWeights = { DeadTown = 4, Konbini = 4, Koban = 3, Clinic = 3, ServiceArea = 3, GasStation = 3, MilitaryPost = 2 },
		hostiles = {
			{ tpl = "Anom_Yakuza",      typ = "Enforcer",   w = 18 },
			{ tpl = "Anom_Firefighter", typ = "Smokeeater", w = 16 },
			{ tpl = "Anom_Riot",        typ = "Riot",       w = 16 },
			{ tpl = "Anom_Hazmat",      typ = "Bloater",    w = 16 },
			{ tpl = "Anom_Bride",       typ = "Hanayome",   w = 14 },
			{ tpl = "Anom_Courier",     typ = "GanadoSprint", w = 10 },
			{ tpl = "Anom_Brute",       typ = "Tank",       w = 10 },
		},
		bossAtEnd = "Shogun",
	},
	{
		id = "ShutoBloodMoonRing",
		minKm = 270, maxKm = 330,
		name = "BLOOD MOON EXPRESSWAY",
		jp = "紅月環状線",
		weather = "KegareMist",
		fogColor = Color3.fromRGB(64, 28, 34),
		fogEnd = 360,
		groundColor = Color3.fromRGB(52, 50, 56),
		groundMat = Enum.Material.Concrete,
		cliffColor = Color3.fromRGB(54, 46, 52),
		treeStyle = "sakura",
		skyline = "tokyo",
		poiWeights = { DeadTown = 4, MilitaryPost = 4, Koban = 3, Clinic = 3, ServiceArea = 3, Shrine = 2, GasStation = 3 },
		hostiles = {
			{ tpl = "Anom_Firefighter", typ = "Smokeeater", w = 18 },
			{ tpl = "Anom_Riot",        typ = "Riot",       w = 18 },
			{ tpl = "Anom_Hazmat",      typ = "Bloater",    w = 16 },
			{ tpl = "Anom_Bride",       typ = "Hanayome",   w = 16 },
			{ tpl = "Anom_Yakuza",      typ = "Enforcer",   w = 14 },
			{ tpl = "Anom_Drowned",     typ = "Drowned",    w = 10 },
			{ tpl = "Anom_Brute",       typ = "Tank",       w = 8  },
		},
		bossAtEnd = "DualEclipse",
	},
	{
		id = "TokyoBayBarrierZero",
		minKm = 330, maxKm = 99999,
		name = "TOKOYO BAY · BARRIER ZERO",
		jp = "常世湾封鎖零門",
		weather = "KegareMist",
		fogColor = Color3.fromRGB(72, 22, 28),
		fogEnd = 340,
		groundColor = Color3.fromRGB(48, 48, 54),
		groundMat = Enum.Material.Asphalt,
		cliffColor = Color3.fromRGB(46, 44, 52),
		treeStyle = "sakura",
		skyline = "tokyo",
		poiWeights = { MilitaryPost = 5, DeadTown = 3, Clinic = 3, ServiceArea = 3, Shrine = 3, GasStation = 3 },
		hostiles = {
			{ tpl = "Anom_Firefighter", typ = "Smokeeater", w = 18 },
			{ tpl = "Anom_Riot",        typ = "Riot",       w = 18 },
			{ tpl = "Anom_Hazmat",      typ = "Bloater",    w = 16 },
			{ tpl = "Anom_Bride",       typ = "Hanayome",   w = 16 },
			{ tpl = "Anom_Yakuza",      typ = "Enforcer",   w = 14 },
			{ tpl = "Anom_Brute",       typ = "Tank",       w = 10 },
			{ tpl = "Anom_Gaki",        typ = "Gaki",       w = 8  },
		},
		bossAtEnd = "DualEclipse",
	},
}

-- Blocky R15 Waystation Garrison (full squad of helpful Allies!)
HighwayConfig.WAYSTATION_CAST = {
	{ role = "Mechanic",  callsign = "Daichi",    template = "R15_Mechanic",  kit = "Mechanic",  offset = Vector3.new(-30, 0, -14), yaw = 90  },
	{ role = "Trader",    callsign = "Aoi",       template = "Keeper_R15",    kit = "Keeper",    offset = Vector3.new(30,  0, -16), yaw = -90 },
	{ role = "Cook",      callsign = "Goro",      template = "R15_Cook",      kit = "Cook",      offset = Vector3.new(32,  0,  12), yaw = -90 },
	{ role = "Paramedic", callsign = "Saki",      template = "R15_Paramedic", kit = "Paramedic", offset = Vector3.new(-28, 0,  14), yaw = 90  },
	{ role = "GuardGate", callsign = "Inoue",     template = "R15_Riot",      kit = "Riot",      offset = Vector3.new(-18, 0,  42), yaw = 180 },
	{ role = "Officer",   callsign = "Capt. Arai",template = "R15_Officer",   kit = "Officer",   offset = Vector3.new(18,  0,  42), yaw = 180 },
	{ role = "Sniper",    callsign = "Kuroda",    template = "R15_Marksman",  kit = "Marksman",  offset = Vector3.new(26,  0,  28), yaw = 180 },
	{ role = "Soldier",   callsign = "Sgt. Sato", template = "R15_Soldier_1", kit = "Soldier",   offset = Vector3.new(-22, 0, -40), yaw = 0   },
}

-- Weldable Physical Cargo & Survival Carryables
HighwayConfig.CARGO_ITEMS = {
	GasCan = {
		label = "Gasoline Jerrycan", jp = "ガソリン携行缶", kind = "fuel",
		fuelAmount = 42, sellYen = 250, size = Vector3.new(1.2, 1.8, 0.8),
		color = Color3.fromRGB(168, 34, 28), mat = Enum.Material.Metal,
		template = "TDH_GasCan",
	},
	SpiritFuelCan = {
		label = "Kegare Spirit Oil", jp = "穢れ精霊油", kind = "spirit_fuel",
		fuelAmount = 50, sellYen = 650, size = Vector3.new(1.1, 1.9, 1.1),
		color = Color3.fromRGB(54, 18, 28), mat = Enum.Material.Metal,
		template = "TDH_SpiritFuelCan",
	},
	RepairKit = {
		label = "Repair Kit", jp = "整備工具箱", kind = "repair",
		repairAmount = 480, sellYen = 320, size = Vector3.new(1.8, 0.9, 1.0),
		color = Color3.fromRGB(68, 78, 56), mat = Enum.Material.Metal,
		template = "TDH_RepairKit",
	},
	ArmorPlate = {
		label = "Steel Armor Plate", jp = "装甲板", kind = "armor",
		armorBonus = 300, sellYen = 450, size = Vector3.new(2.4, 1.4, 0.25),
		color = Color3.fromRGB(82, 86, 92), mat = Enum.Material.DiamondPlate,
		template = "TDH_ArmorPlate",
	},
	TurretAmmoBox = {
		label = "Roof Gun Ammo", jp = "重機弾薬箱", kind = "turret_ammo",
		ammoAmount = 140, sellYen = 380, size = Vector3.new(1.5, 1.0, 0.9),
		color = Color3.fromRGB(62, 72, 48), mat = Enum.Material.Metal,
		template = "Loot_AmmoCan",
	},
	ShrineRelic = {
		label = "Gilded Shrine Relic", jp = "神宝遺物", kind = "relic",
		sellYen = 1250, size = Vector3.new(1.3, 1.5, 1.3),
		color = Color3.fromRGB(186, 148, 62), mat = Enum.Material.Metal,
		template = "TDH_ShrineRelic",
	},
	KegareCore = {
		label = "Purified Kegare Core", jp = "浄化穢れ核", kind = "relic",
		sellYen = 2100, size = Vector3.new(1.2, 1.6, 1.2),
		color = Color3.fromRGB(112, 24, 34), mat = Enum.Material.Glass,
		template = "TaintedSpecimen",
	},
}

-- (the time loop) what the people on the road need
HighwayConfig.CARGO_ITEMS.CarJack = { label = "Car jack", jp = "ジャッキ", kind = "quest", sellYen = 60, size = Vector3.new(1.5, 1.9, 1.5), color = Color3.fromRGB(120, 40, 34), mat = Enum.Material.Metal, template = "TDH_JackStand" }
HighwayConfig.CARGO_ITEMS.Medicine = { label = "Medicine case", jp = "薬箱", kind = "quest", sellYen = 80, size = Vector3.new(1.9, 1.4, 0.9), color = Color3.fromRGB(200, 200, 194), mat = Enum.Material.Metal, template = "Loot_FirstAid" }

-- Daichi & Roadside Mechanic Upgrade Shop
HighwayConfig.UPGRADES = {
	RefuelFull   = { name = "Full Tank Refuel",           cost = 350,  desc = "The truck is faster for a long while." },
	RepairHull   = { name = "Full Hull Overhaul",         cost = 500,  desc = "Body back to full." },
	TurretAmmo   = { name = "M2 Turret Belt (+220)",      cost = 420,  desc = "220 rounds for the gun on the roof." },
	FuelTank1    = { name = "Aux Fuel Tank (+45 Cap)",    cost = 850,  tier = 1, desc = "The boost lasts half as long again." },
	FuelTank2    = { name = "Long-Haul Tank (+90 Cap)",   cost = 1800, tier = 2, desc = "The boost lasts twice as long." },
	EngineTier1  = { name = "Turbo Diesel I (+14% SPD)",  cost = 1100, tier = 1, desc = "The truck goes faster (+14%)." },
	EngineTier2  = { name = "Twin-Turbo II (+28% SPD)",   cost = 2400, tier = 2, desc = "Fast enough to outrun anything at night (+28%)." },
	ArmorTier1   = { name = "Armor I: Timber Planks",     cost = 850,  tier = 1, desc = "They hurt you less inside (-25%)." },
	ArmorTier2   = { name = "Armor II: Army Steel",      cost = 1900, tier = 2, desc = "They hurt you less inside (-50%)." },
	ArmorTier3   = { name = "Armor III: Ofuda Wards",     cost = 3600, tier = 3, desc = "They hardly hurt you inside (-75%)." },
	PlowTier1    = { name = "Front Bullbar Plow",         cost = 1100, tier = 1, desc = "The big ones go down in two hits." },
	PlowTier2    = { name = "Spiked Ofuda Ram Plow",      cost = 2500, tier = 2, desc = "The big ones go down in one hit." },
}

-- Highway Roadside & Waystation Trader Market (Buy Weapons, Ammo, Meds, Cargo, Flare Guns & Air Support!)
HighwayConfig.TRADER_STOCK = {
	{ key = "buy_gas",      name = "Gasoline Jerrycan",     cat = "CARGO",   cargo = "GasCan",         cost = 220,  desc = "Pour it in the truck: faster for a short while." },
	{ key = "buy_spirit",   name = "Kegare Spirit Oil",     cat = "CARGO",   cargo = "SpiritFuelCan",  cost = 550,  desc = "Pour it in the truck: faster for a long while." },
	{ key = "buy_armor",   name = "Armor Plate",      cat = "CARGO",   cargo = "ArmorPlate",      cost = 700,  desc = "Bolt it on the truck: they hurt you less inside." },
	{ key = "buy_ammo_m2",  name = "Roof Gun Ammo",    cat = "CARGO",   cargo = "TurretAmmoBox",  cost = 350,  desc = "140 rounds for the gun on the roof." },
	{ key = "buy_injector", name = "Health Injector",       cat = "MEDICAL", item = "HealthInjector",  qty = 1, cost = 420,  desc = "Heals you right away." },
	{ key = "buy_herb",     name = "Green Herb",   cat = "MEDICAL", item = "GreenHerb",       qty = 2, cost = 240,  desc = "Two herbs. Each heals a little." },
	{ key = "buy_ammo9",    name = "9mm Ammo ×24",    cat = "AMMO",    item = "Ammo9mm",         qty = 24, cost = 180, desc = "For pistols and the SMG." },
	{ key = "buy_shells",   name = "Shotgun Shells ×10", cat = "AMMO", item = "AmmoShotgun",     qty = 10, cost = 260, desc = "For the shotgun." },
	{ key = "buy_rifle",    name = "Rifle Ammo ×30", cat = "AMMO",  item = "AmmoRifle",       qty = 30, cost = 320, desc = "For the M4." },
	{ key = "buy_308",      name = ".308 Rounds ×8", cat = "AMMO",  item = "Ammo308",         qty = 8,  cost = 360, desc = "For the hunting rifle." },
	{ key = "buy_shotgun",  name = "Pump Shotgun",          cat = "WEAPON",  item = "Shotgun",         qty = 1,  cost = 1800, desc = "Clears a room." },
	{ key = "buy_m4",       name = "M4 Carbine",            cat = "WEAPON",  item = "M4",              qty = 1,  cost = 2800, desc = "The army's rifle." },
	{ key = "buy_flare",    name = "Flare Gun", cat = "SUPPORT", item = "FlareGun",        qty = 1,  cost = 650,  desc = "Calls the helicopter home from anywhere on the road." },
	{ key = "buy_gunship",  name = "Gunship Strike",cat = "SUPPORT", special = "gunship",                cost = 1200, desc = "The gunship clears the road around you, right now." },
}

-- Helper: return biome definition for a given km
function HighwayConfig.getBiome(km)
	km = math.max(0, tonumber(km) or 0)
	for _, b in ipairs(HighwayConfig.BIOMES) do
		if km >= b.minKm and km < b.maxKm then
			return b
		end
	end
	return HighwayConfig.BIOMES[#HighwayConfig.BIOMES]
end

-- Helper: loot multiplier per 10 km milestone (scales up richly across 360 km!)
function HighwayConfig.lootMultiplier(km)
	local n = tonumber(workspace:GetAttribute("Loop_N"))
	if n then return 1 + (n - 1) * 0.25 end -- the time loop: every loop pays more
	local legs = math.floor(math.max(0, tonumber(km) or 0) / HighwayConfig.WAYSTATION_KM)
	return math.floor((1.0 + legs * 0.25) * 100 + 0.5) / 100
end

function HighwayConfig.pickWeighted(rng, list)
	local total = 0
	for _, item in ipairs(list) do total += (item.w or 1) end
	local r = rng:NextNumber() * total
	local acc = 0
	for _, item in ipairs(list) do
		acc += (item.w or 1)
		if r <= acc then return item end
	end
	return list[#list]
end

return HighwayConfig

-- (loop 8) Dec 24 2026

-- (road 1) Dec 24 2026: the Highway's notes and endings

-- (drive 1) Dec 26 2026
