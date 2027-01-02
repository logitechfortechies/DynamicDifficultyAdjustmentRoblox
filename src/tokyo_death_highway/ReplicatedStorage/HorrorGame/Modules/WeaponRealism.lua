-- WeaponRealism (shared module, Dec 24 2026): every weapon as the real thing, in one place. ItemRegistry runs this over
-- ItemRegistryData, so names, numbers and perks can be changed here without touching the big table. Item ids never change
-- (saves, shops, trades and skins use them): SMG is the PM-9, USP the SFP9, Judge the Miroku, HuntingRifle the Howa M1500.
-- New ids: Type20, Shovel. `perk` = the one thing a weapon is good at { name, line, ... numbers read by the scripts }.
local R = {}
local function id(n) return "rbxassetid://" .. n end

R.PERKS = {
	Handgun      = { name = "PAYBACK",      line = "A kill puts 2 rounds back in the gun.", refund = 2 },
	USP          = { name = "QUICK HANDS",  line = "Fast draw, fast reload.", draw = 1.9 },
	SMG          = { name = "FROM THE HIP", line = "Accurate without aiming. Shooting never slows you.", freeMove = true },
	Judge        = { name = "POINT BLANK",  line = "Knocks down anything close.", floorRange = 16 },
	Shotgun      = { name = "BREACHER",     line = "Blows open doors and walls.", world = 3 },
	M4           = { name = "STEADY",       line = "Aiming takes away half the kick.", adsRecoil = 0.5 },
	Type20       = { name = "RHYTHM",       line = "Every hit in a row does more damage.", step = 0.05, cap = 0.5, hold = 1.6 },
	Magnum44     = { name = "HEAVY ROUND",  line = "Headshots throw them off their feet.", floorHead = true },
	HuntingRifle = { name = "COLD SHOT",    line = "Wait 3 seconds: the next shot hits much harder.", wait = 3, mult = 1.6 },
	CombatKnife  = { name = "SILENT KILL",  line = "Anything that hasn't seen you dies quietly.", unseen = 6 },
	FireAxe      = { name = "BREAKER",      line = "Heavy swings smash walls and barricades.", world = 6 },
	Crowbar      = { name = "LEVER",        line = "Opens crates and trunks twice as fast.", open = 0.5 },
	Shovel       = { name = "BELL RINGER",  line = "A heavy blow leaves them stunned.", stun = 3.2 },
	M95          = { name = "THROUGH AND THROUGH", line = "One round goes through everyone in its way.", pierce = 6, world = 4 },
	RPG7         = { name = "BACKBLAST",    line = "The fire behind you burns too. Look back before you shoot.", back = 16 },
	Gustaf       = { name = "BACKBLAST",    line = "The fire behind you burns too. Look back before you shoot.", back = 16 },
	M249         = { name = "PLANTED",      line = "Aiming takes away most of the kick.", adsRecoil = 0.4 },
	PKP          = { name = "WALL BREAKER", line = "Rounds go through two bodies and tear walls open.", pierce = 3, world = 3 },
	SVD          = { name = "NEXT SHOT",    line = "Every hit in a row does more damage.", step = 0.12, cap = 0.6, hold = 2.6 },
	PP19         = { name = "POCKET LOAD",  line = "A kill puts 5 rounds back in the gun.", refund = 5 },
	AK12M        = { name = "HARD CORE",    line = "Rounds go through the first one and hit the next.", pierce = 2 },
	AK12         = { name = "HARD CORE",    line = "Rounds go through the first one and hit the next.", pierce = 2 },
	QBZ191       = { name = "FIRST SHOT",   line = "Pause for a moment: the next shot hits much harder.", wait = 0.55, mult = 1.7 },
	STV215       = { name = "ON THE MOVE",  line = "Shooting never slows you.", freeMove = true },
	Kanabo       = { name = "ONI'S CLUB",   line = "A heavy swing throws them all off their feet.", floorAll = true },
}

R.SET = {
	Handgun = { name = "Makarov PM", description = "A Union officer's 9mm. They came with the landing in the north and never went home.", magazineSize = 8 },
	USP = { name = "SFP9", description = "The Sakura Defense Force's 9mm pistol. Fifteen rounds and quick on the draw.", magazineSize = 15, damage = 8, fireRate = 3, reloadTime = 1.35 },
	SMG = { name = "PM-9", description = "The Sakura Defense Force's machine pistol. Small, loud and fast.", magazineSize = 25, fireRate = 11, reloadTime = 2.0, spread = 1.0, hipSpread = 1.7, adsSpread = 0.9 },
	Judge = { name = "Miroku Sawn-off", description = "A Kochi double barrel, cut short with a hacksaw. Two shells. Get close.",
		magazineSize = 2, damage = 13, pellets = 9, spread = 7, fireRate = 2.8, reloadTime = 0.62, range = 60, twoHanded = true, breakOpen = true },
	Shotgun = { name = "Remington 870", description = "A Federation 12-gauge pump. They brought it for doors." },
	M4 = { name = "M4A1", description = "The Federation marines' 5.56 carbine. Easy to hold on target.", adsZoom = 1.5 },
	Magnum44 = { name = "Model 29 .44", description = "A Federation pilot's own revolver. Six rounds of .44 Magnum. Stops almost anything." },
	HuntingRifle = { name = "Howa M1500", description = "The police marksman's bolt rifle. Five rounds, a real scope, very long reach.", adsZoom = 4.2, reticle = "mil" },
	CombatKnife = { name = "Type 89 Bayonet", description = "A Sakura soldier's bayonet, held in the hand. [T] to swing, hold [T] to drive it in." },
	FireAxe = { name = "Fire Brigade Axe", description = "A hook on one side, an edge on the other. Hits hard and cuts through two at once. Breaks sooner than a bar." },
	Crowbar = { name = "Steel Bar", description = "A forged wrecking bar. [T] to swing, hold [T] for an overhead blow. Wears out with use." },
	ASVAL = { description = "The Union scouts' silent rifle. The silencer is the barrel. Heavy slow rounds: they hit harder than rifle ammo, nobody hears them, and they lose power far away.", reticle = "pso" },
}

-- the two new weapons start from a gun / a bar that already works and change what is different
R.NEW = {
	AK12M = { from = "M4", set = { name = "AK-12M", weaponId = "AK12M", modelName = "TLN_AK12M", icon = id(132345244684657), hudIcon = id(132345244684657), twoHanded = true, fxClass = "silenced", silent = true, exclusive = true, admin = true,
		description = "The Union's rifle, built again by someone who was not happy with it. Silencer in the barrel, 45 rounds, and [G] fires the 40 mm launcher under it. There is one of these.",
		damage = 9, fireRate = 10, range = 130, magazineSize = 45, reloadTime = 3.3, spread = 0.4, recoilPitch = 11, recoilYawMax = 0.30, adsZoom = 1.4,
		fireSoundId = id(9119135228), fireVolume = 0.5, reloadSoundId = id(9113104176), emptySoundId = id(9120094547) } },
	-- (Jan 2 2027) the Pact's launcher; roankhoinhuyen's carbine and W1oWah's rifle (Exclusives)
	RPG7 = { from = "HuntingRifle", set = { twoHanded = true, name = "RPG-7", weaponId = "RPG7", modelName = "TLN_RPG7", icon = id(96413425639415), hudIcon = id(96413425639415),
		description = "The Iron Pact's launcher. You see the rocket sit in front, and so does everyone else. Nobody stands behind it.", ammoId = "RocketPG7", weaponClass = "rifle",
		launcher = true, reloadSoundId = "", gripPosX = 0.36, gripPosZ = -0.12, damage = 190, blast = 20, fireRate = 0.5, range = 600, magazineSize = 1, reloadTime = 4.2, scope = true, adsZoom = 2.7, reticle = "pgo", pumpAction = false, pumpAnimId = "",
		recoilPitch = 30, recoilYawMax = 1.4, recoilBack = 0.26, ragdollForce = 70, heavy = true, critChance = 0,
		fireSoundId = id(9118173988), hitMultipliers = { head = 1, upperTorso = 1, lowerTorso = 1 } } },
	RocketPG7 = { from = "Ammo308", set = { name = "PG-7 Rocket", icon = id(94251509180734), description = "One shot for the RPG-7.", maxStack = 4 } },
	SIG552 = { from = "M4", set = { name = "SIG 552", weaponId = "SIG552", modelName = "TLN_SIG552", icon = id(137256721634185), hudIcon = id(137256721634185), twoHanded = true, fxClass = "rifle", exclusive = true, admin = true,
		description = "Short, folded and loud. You count the rounds through the side of the magazine. There are only two people who have one." } },
	M16 = { from = "M4", set = { name = "M16A2", weaponId = "M16", modelName = "TLN_M16", icon = id(125371862418380), hudIcon = id(125371862418380), twoHanded = true, fxClass = "rifle", exclusive = true, admin = true,
		description = "The long one with the carry handle. Older than everyone here, and it still hits what you look at." } },
	-- (Jan 1 2027) Alex's own (Exclusives)
	VSS = { from = "ASVAL", set = { name = "VSS Vintorez", weaponId = "VSS", modelName = "TLN_VSS", icon = id(123272504200232), hudIcon = id(123272504200232), exclusive = true,
		description = "The thread cutter. A wooden stock, a silencer as long as the barrel, ten heavy rounds. Nobody hears it. There is one of these.",
		fireRate = 5, magazineSize = 10, reloadTime = 2.7, spread = 0.1, scope = true, adsZoom = 4, reticle = "pso", critChance = 0.3, recoilPitch = 12, recoilYawMax = 0.25 } },
	Type20 = { from = "M4", set = { name = "Howa Type 20", weaponId = "Type20", modelName = "TLN_Type20", icon = id(0), hudIcon = id(0),
		description = "The Sakura Defense Force's newest rifle. Stay on target and it gets better.",
		damage = 8, fireRate = 7, range = 130, magazineSize = 30, reloadTime = 3.0, spread = 0.4, recoilPitch = 9, recoilYawMax = 0.22, adsZoom = 1.6,
		reloadSoundId = id(9113104176), emptySoundId = id(9120094547) } },
	-- (Dec 25 2026) the rifles of the Union, Dragon Nation and the Great Nation
	-- (Dec 25 2026) NATO and Pact: two machine guns, a marksman rifle, a submachine gun
	M249 = { from = "M4", set = { name = "M249", weaponId = "M249", modelName = "TLN_M249", icon = id(0), hudIcon = id(0), twoHanded = true, fxClass = "rifle", heavy = true,
		description = "The Federation's light machine gun. Sakura buys it too. A hundred rounds before you have to stop.",
		damage = 7, fireRate = 11, range = 130, magazineSize = 100, reloadTime = 5.4, spread = 0.9, hipSpread = 1.8, recoilPitch = 8, recoilYawMax = 0.42, adsZoom = 1.35, adsWalk = 0.8,
		reloadSoundId = id(9113104176), emptySoundId = id(9120094547) } },
	PKP = { from = "M4", set = { name = "PKP Pecheneg", weaponId = "PKP", modelName = "TLN_PKP", icon = id(0), hudIcon = id(0), twoHanded = true, fxClass = "rifle", heavy = true,
		description = "The Iron Pact's machine gun. The thick barrel never gets hot. Slower than the M249, and it hits like a truck.",
		damage = 10, fireRate = 9, range = 150, magazineSize = 100, reloadTime = 5.8, spread = 0.9, hipSpread = 2, recoilPitch = 11, recoilYawMax = 0.5, adsZoom = 1.3, adsWalk = 0.75,
		reloadSoundId = id(9113104176), emptySoundId = id(9120094547) } },
	SVD = { from = "HuntingRifle", set = { name = "SVD", weaponId = "SVD", modelName = "TLN_SVD", icon = id(0), hudIcon = id(0), twoHanded = true, fxClass = "rifle",
		description = "The Iron Pact's marksman rifle. Ten rounds, one after the other, no bolt to pull.",
		damage = 32, fireRate = 2.6, range = 420, magazineSize = 10, reloadTime = 3.1, pumpAction = false, pumpAnimId = "", scope = true, adsZoom = 4, reticle = "pso", critChance = 0.5,
		recoilPitch = 24, recoilYawMax = 0.8, reloadSoundId = id(9113104176), emptySoundId = id(9120094547) } },
	PP19 = { from = "SMG", set = { name = "PP-19 Vityaz", weaponId = "PP19", modelName = "TLN_PP19", icon = id(0), hudIcon = id(0), twoHanded = true, fxClass = "smg",
		description = "A Pact submachine gun that takes 9mm. Easy to hold, thirty rounds, good inside.",
		damage = 7, fireRate = 9.5, range = 95, magazineSize = 30, reloadTime = 2.4, spread = 0.8, hipSpread = 1.4, adsSpread = 0.7, recoilPitch = 7, recoilYawMax = 0.24, adsZoom = 1.4 } },
	AK12 = { from = "M4", set = { name = "AK-12", weaponId = "AK12", modelName = "TLN_AK12", icon = id(0), hudIcon = id(0), twoHanded = true, fxClass = "rifle",
		description = "The Union's rifle. Kicks hard, hits hard. The only one that takes the GP-34 grenade launcher.",
		damage = 9, fireRate = 6.8, range = 130, magazineSize = 30, reloadTime = 3.2, spread = 0.5, recoilPitch = 12, recoilYawMax = 0.32, adsZoom = 1.4,
		reloadSoundId = id(9113104176), emptySoundId = id(9120094547) } },
	QBZ191 = { from = "M4", set = { name = "QBZ-191", weaponId = "QBZ191", modelName = "TLN_QBZ191", icon = id(0), hudIcon = id(0), twoHanded = true, fxClass = "rifle",
		description = "Dragon Nation's rifle. Calm and accurate, made for single shots and short bursts.",
		damage = 8, fireRate = 7.2, range = 170, magazineSize = 30, reloadTime = 2.9, spread = 0.3, recoilPitch = 8, recoilYawMax = 0.18, adsZoom = 1.4,
		reloadSoundId = id(9113104176), emptySoundId = id(9120094547) } },
	STV215 = { from = "M4", set = { name = "STV-215", weaponId = "STV215", modelName = "TLN_STV215", icon = id(0), hudIcon = id(0), twoHanded = true, fxClass = "rifle",
		description = "The Great Nation's commando carbine. Short, light and good while running.",
		damage = 10, fireRate = 6, range = 105, magazineSize = 30, reloadTime = 2.8, spread = 0.6, recoilPitch = 13, recoilYawMax = 0.3, adsZoom = 1.4,
		reloadSoundId = id(9113104176), emptySoundId = id(9120094547) } },
	Shovel = { from = "Crowbar", set = { name = "Field Shovel", icon = id(0), description = "A folding army shovel with a sharpened edge. [T] to swing, hold [T] to ring their bell.",
		meleeRank = 2, meleeLight = 12, meleeHeavy = 26, meleeStaggerLight = 0.25, meleeStaggerHeavy = 1, meleeCleave = 2, durability = 70, bladed = true, twoHanded = true } },
	-- (Alex, Dec 24 09:47) two big guns and the oni's club
	M95 = { from = "HuntingRifle", set = { twoHanded = true, name = "Barrett M95", weaponId = "M95", modelName = "TLN_M95", icon = id(0), hudIcon = id(0),
		description = "A Federation 12.7mm rifle, made to stop trucks. Five rounds. Everyone hears it.", ammoId = "Ammo50",
		damage = 130, fireRate = 0.62, range = 600, magazineSize = 5, reloadTime = 3.8, scope = true, adsZoom = 5, reticle = "mil",
		recoilPitch = 46, recoilYawMax = 2.2, recoilBack = 0.2, ragdollForce = 62, heavy = true, critChance = 0 } },
	Gustaf = { from = "HuntingRifle", set = { twoHanded = true, name = "Carl Gustaf 84mm", weaponId = "Gustaf", modelName = "TLN_Gustaf", icon = id(0), hudIcon = id(0),
		description = "A Federation 84mm launcher. One shell, then you open the back and load another. Nobody stands behind it.", ammoId = "Round84",
		launcher = true, reloadSoundId = "", gripPosX = 0.36, gripPosZ = -0.12, damage = 190, blast = 20, fireRate = 0.5, range = 600, magazineSize = 1, reloadTime = 4.2, scope = false, adsZoom = 1.7, pumpAction = false, pumpAnimId = "",
		recoilPitch = 30, recoilYawMax = 1.4, recoilBack = 0.26, ragdollForce = 70, heavy = true, critChance = 0, breakOpen = true,
		fireSoundId = id(9118173988), hitMultipliers = { head = 1, upperTorso = 1, lowerTorso = 1 } } },
	Kanabo = { from = "FireAxe", set = { name = "Kanabo", icon = id(0), description = "An iron-studded club from the castle. Slow. Whatever it hits stays hit. [T] to swing, hold [T] to flatten them.",
		meleeRank = 4, meleeLight = 22, meleeHeavy = 56, meleeStaggerLight = 0.6, meleeStaggerHeavy = 1, meleeCleave = 5, meleeCleaveLight = 2, meleeCone = -0.1, meleeReach = 1, durability = 110, bladed = false, twoHanded = true } },
	Ammo50 = { from = "Ammo308", set = { name = "12.7mm Rounds", icon = id(0), description = "Big rounds for the Barrett. Rare.", maxStack = 20 } },
	Round84 = { from = "Ammo308", set = { name = "84mm Shell", icon = id(0), description = "One shot for the Carl Gustaf.", maxStack = 4 } },
}

-- what the crafting table can make: yen + Scrap (cheaper than the machine, but you have to bring the scrap home)
R.CRAFT = {
	Crowbar = { yen = 80, scrap = 4 }, CombatKnife = { yen = 120, scrap = 4 }, Shovel = { yen = 200, scrap = 5 }, FireAxe = { yen = 300, scrap = 7 },
	Handgun = { yen = 350, scrap = 5 }, USP = { yen = 600, scrap = 8 }, SMG = { yen = 950, scrap = 12 }, Shotgun = { yen = 1100, scrap = 14 },
	Judge = { yen = 1200, scrap = 14 }, M4 = { yen = 1600, scrap = 18 }, Type20 = { yen = 1800, scrap = 20 }, HuntingRifle = { yen = 1900, scrap = 20 },
	M249 = { yen = 4200, scrap = 38 }, PKP = { yen = 4600, scrap = 40 }, SVD = { yen = 2600, scrap = 24 }, PP19 = { yen = 1300, scrap = 14 },
	AK12 = { yen = 2100, scrap = 22 }, QBZ191 = { yen = 2050, scrap = 21 }, STV215 = { yen = 1950, scrap = 21 },
	Magnum44 = { yen = 2200, scrap = 22 }, Kanabo = { yen = 1500, scrap = 20 }, M95 = { yen = 6500, scrap = 45 }, Gustaf = { yen = 8000, scrap = 55 }, RPG7 = { yen = 8000, scrap = 55 },
}

R.ICONS = {} -- id -> icon asset (filled by the build)
-- ICONS_BEGIN
R.ICONS = {
	M249 = "108310856311338", PKP = "95583481841542", SVD = "86968474749750", PP19 = "76353920280747",
	AK12 = "99549371860532", AK12M = "132345244684657", QBZ191 = "115006593805829", STV215 = "123317585878844",
	ASVAL = "125250719452429", Ammo308 = "73066886559914", Ammo44 = "138389118646594", Ammo50 = "122549274791826",
	Ammo9mm = "73197555696202", Ammo9x39 = "83928394399227", AmmoBelt = "120635927477653", AmmoRifle = "91993012232888",
	AmmoShotgun = "109454900451656", ArmoryKey = "126805133913382", CombatKnife = "121812790710638", Crowbar = "99255349082324",
	FieldRadio = "129519261577534", FireAxe = "132809754668815", FlareGun = "110316134342294", GunPowder = "76753576265014",
	Gustaf = "97312382909876", RPG7 = "96413425639415", RocketPG7 = "94251509180734", SIG552 = "137256721634185", M16 = "125371862418380", Handgun = "73763708524062", HuntingRifle = "86760272781038", Judge = "100491843888160",
	Kanabo = "99145251674180", M4 = "72948434647058", M95 = "99259214521259", Magnum44 = "85805085530996",
	PoliceKey = "111893260864194", Round84 = "105553544065502", SMG = "127279290341752", Scrap = "77251138451024",
	Shotgun = "102843735391161", Shovel = "138815243663345", Type20 = "96444051235540", USP = "87567567510137",
}
-- ICONS_END

-- (Dec 25 2026, Alex) damage in points of BodyHealth: a person has head 50, body 150, limb 100.
-- rifles with normal (sonic) rounds 45-49: the Coalition. Heavy subsonic rounds 50-70: the Pact; a head has 50, so one in the head is enough up close. Shotguns: per pellet, every pellet counts.
R.DAMAGE = { -- (Jan 1 2027, Alex) round numbers, 35 and up. The WAR uses the same ones (WarConfig.GUNS)
	SMG = 35, Handgun = 35, USP = 35, PP19 = 40,
	M4 = 45, SIG552 = 45, M16 = 47, Type20 = 47, M249 = 48, Minigun = 50, -- sonic: four in the body (150), two in the head (50)
	QBZ191 = 50, STV215 = 55, AK12 = 60, AK12M = 60, PKP = 60, ASVAL = 70, VSS = 80, -- subsonic: one in the head is enough, two or three in the body
	SVD = 120, Magnum44 = 120, HuntingRifle = 160, M95 = 450,
	Shotgun = 35, Judge = 35, -- each of six pellets
}
R.PELLETS = { Shotgun = 6, Judge = 6 }
-- subsonic rounds keep their power up to 300, sonic ones up to 750 (Alex, 18:04)
local HEAVY, LIGHT = { 300, 700, 0.75 }, { 750, 1150, 0.8 }
R.FALL = { AK12 = HEAVY, AK12M = HEAVY, QBZ191 = HEAVY, STV215 = HEAVY, PP19 = HEAVY, PKP = HEAVY, ASVAL = HEAVY, VSS = HEAVY, M4 = LIGHT, SIG552 = LIGHT, M16 = LIGHT, Type20 = LIGHT, M249 = LIGHT }
R.REACH = { AK12 = 900, AK12M = 900, QBZ191 = 900, STV215 = 900, PKP = 900, M4 = 900, SIG552 = 900, M16 = 900, Type20 = 900, M249 = 900, ASVAL = 600, VSS = 600, PP19 = 250, SVD = 1100, HuntingRifle = 1100, M95 = 1100 }
R.KICK = { AK12 = 12, AK12M = 11, STV215 = 12, QBZ191 = 11, PKP = 11, M4 = 8, SIG552 = 8, M16 = 8, Type20 = 8, M249 = 8 } -- heavy rounds kick more
function R.apply(data)
	for nid, n in pairs(R.NEW) do
		if data[n.from] and not data[nid] then
			local e = table.clone(data[n.from])
			for k, v in pairs(n.set) do e[k] = v end
			data[nid] = e
		end
	end
	for wid, set in pairs(R.SET) do
		local e = data[wid]
		if e then for k, v in pairs(set) do e[k] = v end end
	end
	for wid, p in pairs(R.PERKS) do
		local e = data[wid]
		if e then e.perk = p end
	end
	for wid, dmg in pairs(R.DAMAGE) do
		local e = data[wid]
		if e then e.damage, e.hitMultipliers = dmg, nil end -- (the parts of the body do what the multipliers did)
	end
	for wid, f in pairs(R.FALL) do if data[wid] then data[wid].falloff = f end end
	-- how far a round flies, and (loud) how far the dead hear it: that stays what it was
	for wid, m in pairs(R.REACH) do local e = data[wid] if e then e.loud = e.loud or e.range or 130 e.range = m end end
	for wid, k in pairs(R.PELLETS) do if data[wid] then data[wid].pellets = k end end
	for wid, k in pairs(R.KICK) do if data[wid] then data[wid].recoilPitch = k end end
	for wid, img in pairs(R.ICONS) do
		local e = data[wid]
		if e then
			e.icon = id(img)
			if e.isWeapon then e.hudIcon = id(img) end
		end
	end
	return data
end

function R.perk(wid) return R.PERKS[wid] end
return R

-- (rifles 1) Dec 25 2026

-- (guns 2) Dec 25 2026

-- (body 1) Dec 25 2026

-- (launcher 1) Jan 1 2027

-- (subsonic 1) Jan 1 2027

-- (subsonic 2) Jan 1 2027

-- (numbers 1) Jan 1 2027

-- (guns 5) Jan 2 2027

-- (ak12m 1) Jan 2 2027
