local EnemyConfig = {}

EnemyConfig.DefaultType = "Ganado"

EnemyConfig.Types = {
	Ganado = {
		MaxHealth = 100,
		WalkSpeed = 8,
		RunSpeed = 13,
		CanRun   = false,
		SightRange = 45,
		SightFovDegrees = 100,
		HearingRange = 85,
		LoseSightTime = 12,
		AttackRange = 5.2,
		AttackDamage = 12,
		AttackCooldown = 2.2,
		AttackWindup = 0.42,
		AttackRecovery = 0.65,
		RepathInterval = 2.0,
		DirectMoveDistance = 18,
		PatrolEnabled = true,
		PatrolRadius = 32,
		PatrolMinRadius = 12,
		PatrolPauseMin = 1.2,
		PatrolPauseMax = 3.5,
		PatrolReachDistance = 3.5,
		StaggerTime      = 2,

		HitStunTime    = 0.18,
		HitStunSpeed   = 3.0,
		KickRange      = 5.2,
		KickDamage     = 50,
		KickWindup     = 0.28,
		KickRecovery   = 0.50,
		KickCooldown     = 3.5,
		KickForce        = 25,
		KickRagdollTime  = 2.2,
		KickDeathForce   = 60,
		AttackSlotWeight = 1,
		CanBeKicked      = true,

		KickSounds = {
			kickSwing   = "rbxassetid://110560270330687",
			kickVoice   = "rbxassetid://140497435604422",
			zombieGrunt = "rbxassetid://9113636490", -- ProSoundEffects Bull Monster Groan 1
			kickImpact  = "rbxassetid://9117969584", -- ProSoundEffects Punch Kit Beefy Hit 1
		},
		AttackSounds = {
			bite = { "rbxassetid://9125467298", "rbxassetid://9125466463", "rbxassetid://9125466770" },
			hit  = { "rbxassetid://9117969687", "rbxassetid://9117969717" },
		},

		GrabChance           = 0.2,
		GrabWindup           = 0.6,
		GrabDuration         = 7,
		GrabDamagePerSecond  = 4,
		GrabEscapeThreshold  = 14,
		GrabCooldown         = 8,
		GrabFailCooldown     = 6,
		GrabWeldOffset       = CFrame.new(0, 0, -1.5),

		GrabAnimations = {
			playerGrabStart = "rbxassetid://0",
			playerGrabLoop  = "rbxassetid://0",
			playerGrabEnd   = "rbxassetid://0",
			escapeKickSound = "rbxassetid://110560270330687",
		},

		Animations = {
			idle       = "rbxassetid://0",
			walkFwd    = "rbxassetid://0",
			walkBack   = "rbxassetid://0",
			strafeL    = "rbxassetid://0",
			strafeR    = "rbxassetid://0",
			run        = "rbxassetid://0",
			hit1       = "rbxassetid://0",
			hit2       = "rbxassetid://0",
			hit3       = "rbxassetid://0",
			stagger    = "rbxassetid://0",
			getUp      = "rbxassetid://0",
			attack     = "rbxassetid://0",
			death      = "rbxassetid://0",
			grabStart  = "rbxassetid://0",
			grabLoop   = "rbxassetid://0",
		},

		VoiceLines = {
			Idle = {
				intervalMin = 18,
				intervalMax = 32,
				chance      = 0.28,
				lines = {
					"rbxassetid://9114628818", -- ProSoundEffects Goliath Deep Growling Voice 22
					"rbxassetid://9114628321", -- ProSoundEffects Goliath Deep Growling Voice 17
					"rbxassetid://9114628620", -- ProSoundEffects Goliath Deep Growling Voice 21
					"rbxassetid://9114628113", -- ProSoundEffects Goliath Deep Growling Voice 15
					"rbxassetid://9114629311", -- ProSoundEffects Goliath Deep Growling Voice 28
				},
			},
			Combat = {
				intervalMin = 11,
				intervalMax = 20,
				lines = {
					"rbxassetid://9116966503", -- ProSoundEffects Monster Vocals 1
					"rbxassetid://9116967303", -- ProSoundEffects Monster Vocals 2
					"rbxassetid://9116966789", -- ProSoundEffects Monster Vocals 3
					"rbxassetid://9114624345", -- ProSoundEffects Goblin Growl 1
					"rbxassetid://9114624510", -- ProSoundEffects Goblin Growl 4
					"rbxassetid://9114624768", -- ProSoundEffects Goblin Growl 7
				},
			},
		},

		LootTable = {
			{ itemId = "Scrap",       chance = 0.7,  minQty = 1, maxQty = 4,  beamColor = Color3.fromRGB(180, 180, 180) },
			{ itemId = "GunPowder",       chance = 0.7,  minQty = 1, maxQty = 3,  beamColor = Color3.fromRGB(180, 180, 180) },
			{ itemId = "GreenHerb",   chance = 0.35,  minQty = 1, maxQty = 1,  beamColor = Color3.fromRGB(80, 220, 80)   },
			{ itemId = "Ammo9mm",     chance = 0.35, minQty = 5, maxQty = 15, beamColor = Color3.fromRGB(255, 220, 60)  },
			{ itemId = "AmmoShotgun", chance = 0.15, minQty = 2, maxQty = 4,  beamColor = Color3.fromRGB(220, 100, 50)  },
		},
	},

	GanadoSprint = {
		MaxHealth = 100,
		WalkSpeed = 8,
		RunSpeed = 13,
		CanRun   = true,
		SightRange = 45,
		SightFovDegrees = 100,
		HearingRange = 85,
		LoseSightTime = 12,
		AttackRange = 5.2,
		AttackDamage = 12,
		AttackCooldown = 2.2,
		AttackWindup = 0.42,
		AttackRecovery = 0.65,
		RepathInterval = 2.0,
		DirectMoveDistance = 18,
		PatrolEnabled = true,
		PatrolRadius = 32,
		PatrolMinRadius = 12,
		PatrolPauseMin = 1.2,
		PatrolPauseMax = 3.5,
		PatrolReachDistance = 3.5,
		StaggerTime      = 2,

		HitStunTime    = 0.18,
		HitStunSpeed   = 3.0,
		KickRange      = 5.2,
		KickDamage     = 37,
		KickWindup     = 0.28,
		KickRecovery   = 0.50,
		KickCooldown     = 3.5,
		KickForce        = 25,
		KickRagdollTime  = 2.2,
		KickDeathForce   = 60,
		AttackSlotWeight = 1,
		CanBeKicked      = true,

		KickSounds = {
			kickSwing   = "rbxassetid://110560270330687",
			kickVoice   = "rbxassetid://140497435604422",
			zombieGrunt = "rbxassetid://9113636490", -- ProSoundEffects Bull Monster Groan 1
			kickImpact  = "rbxassetid://9117969584", -- ProSoundEffects Punch Kit Beefy Hit 1
		},
		AttackSounds = {
			bite = { "rbxassetid://9125467298", "rbxassetid://9125466463", "rbxassetid://9125466770" },
			hit  = { "rbxassetid://9117969687", "rbxassetid://9117969717" },
		},

		GrabChance           = 0.2,
		GrabWindup           = 0.6,
		GrabDuration         = 7,
		GrabDamagePerSecond  = 4,
		GrabEscapeThreshold  = 14,
		GrabCooldown         = 8,
		GrabFailCooldown     = 6,
		GrabWeldOffset       = CFrame.new(0, 0, -1.5),

		GrabAnimations = {
			playerGrabStart = "rbxassetid://0",
			playerGrabLoop  = "rbxassetid://0",
			playerGrabEnd   = "rbxassetid://0",
			escapeKickSound = "rbxassetid://110560270330687",
		},

		Animations = {
			idle       = "rbxassetid://0",
			walkFwd    = "rbxassetid://0",
			walkBack   = "rbxassetid://0",
			strafeL    = "rbxassetid://0",
			strafeR    = "rbxassetid://0",
			run        = "rbxassetid://0",
			hit1       = "rbxassetid://0",
			hit2       = "rbxassetid://0",
			hit3       = "rbxassetid://0",
			stagger    = "rbxassetid://0",
			getUp      = "rbxassetid://0",
			attack     = "rbxassetid://0",
			death      = "rbxassetid://0",
			grabStart  = "rbxassetid://0",
			grabLoop   = "rbxassetid://0",
		},

		
		VoiceLines = {
			Idle = {
				intervalMin = 16,
				intervalMax = 28,
				chance      = 0.35,
				lines = {
					"rbxassetid://9113984056", -- ProSoundEffects Weird Deep Monster Breathing 1
					"rbxassetid://9113984054", -- ProSoundEffects Weird Deep Monster Breathing 2
					"rbxassetid://9114628818", -- ProSoundEffects Goliath Deep Growling Voice 22
					"rbxassetid://9114628620", -- ProSoundEffects Goliath Deep Growling Voice 21
				},
			},
			Combat = {
				intervalMin = 10,
				intervalMax = 18,
				lines = {
					"rbxassetid://9116966808", -- ProSoundEffects Monster Vocals 5
					"rbxassetid://9116967966", -- ProSoundEffects Monster Vocals 6
					"rbxassetid://9116967076", -- ProSoundEffects Monster Vocals 7
					"rbxassetid://9114624343", -- ProSoundEffects Goblin Growl 2
					"rbxassetid://9114624507", -- ProSoundEffects Goblin Growl 5
					"rbxassetid://9114624768", -- ProSoundEffects Goblin Growl 7
				},
			},
		},

		LootTable = {
			{ itemId = "Scrap",       chance = 0.7,  minQty = 1, maxQty = 4,  beamColor = Color3.fromRGB(180, 180, 180) },
			{ itemId = "GunPowder",       chance = 0.7,  minQty = 1, maxQty = 3,  beamColor = Color3.fromRGB(180, 180, 180) },
			{ itemId = "GreenHerb",   chance = 0.35,  minQty = 1, maxQty = 1,  beamColor = Color3.fromRGB(80, 220, 80)   },
			{ itemId = "Ammo9mm",     chance = 0.35, minQty = 5, maxQty = 15, beamColor = Color3.fromRGB(255, 220, 60)  },
			{ itemId = "AmmoShotgun", chance = 0.15, minQty = 2, maxQty = 4,  beamColor = Color3.fromRGB(220, 100, 50)  },
		},
	},
	Tank = {
		MaxHealth = 420,
		WalkSpeed = 5,
		RunSpeed = 7,
		CanRun   = false,
		SightRange = 50,
		SightFovDegrees = 120,
		HearingRange = 90,
		LoseSightTime = 14,
		AttackRange = 6.5,
		AttackDamage = 28,
		AttackCooldown = 2.6,
		AttackWindup = 0.5,
		AttackRecovery = 0.7,
		RepathInterval = 2.0,
		DirectMoveDistance = 18,
		PatrolEnabled = true,
		PatrolRadius = 28,
		PatrolMinRadius = 10,
		PatrolPauseMin = 1.5,
		PatrolPauseMax = 4,
		PatrolReachDistance = 4,
		StaggerTime = 2,

		HitStunTime    = 0.12,
		HitStunSpeed   = 2.0,
		KickRange      = 6.5,
		KickDamage     = 60,
		KickWindup     = 0.3,
		KickRecovery   = 0.55,
		KickCooldown   = 3.8,
		KickForce      = 30,
		KickRagdollTime = 2.4,
		KickDeathForce  = 70,
		AttackSlotWeight = 2,
		CanBeKicked      = true,

		KickSounds = {
			kickSwing   = "rbxassetid://110560270330687",
			kickVoice   = "rbxassetid://140497435604422",
			zombieGrunt = "rbxassetid://9113636490", -- ProSoundEffects Bull Monster Groan 1
			kickImpact  = "rbxassetid://9117969584", -- ProSoundEffects Punch Kit Beefy Hit 1
		},
		AttackSounds = {
			bite = { "rbxassetid://9125467298", "rbxassetid://9125466463", "rbxassetid://9125466770" },
			hit  = { "rbxassetid://9117969687", "rbxassetid://9117969717" },
		},

		GrabChance = 0,
		GrabWindup = 0.6,
		GrabDuration = 7,
		GrabDamagePerSecond = 4,
		GrabEscapeThreshold = 14,
		GrabCooldown = 8,
		GrabFailCooldown = 6,
		GrabWeldOffset = CFrame.new(0, 0, -1.8),

		GrabAnimations = {
			playerGrabStart = "rbxassetid://0",
			playerGrabLoop  = "rbxassetid://0",
			playerGrabEnd   = "rbxassetid://0",
			escapeKickSound = "rbxassetid://110560270330687",
		},

		Animations = {
			idle = "rbxassetid://0", walkFwd = "rbxassetid://0", walkBack = "rbxassetid://0",
			strafeL = "rbxassetid://0", strafeR = "rbxassetid://0", run = "rbxassetid://0",
			hit1 = "rbxassetid://0", hit2 = "rbxassetid://0", hit3 = "rbxassetid://0",
			stagger = "rbxassetid://0", getUp = "rbxassetid://0", attack = "rbxassetid://0",
			death = "rbxassetid://0", grabStart = "rbxassetid://0", grabLoop = "rbxassetid://0",
		},

		VoiceLines = {
			Idle = { intervalMin = 16, intervalMax = 28, chance = 0.35,
				lines = { "rbxassetid://9114630030", "rbxassetid://9114629895", "rbxassetid://9113984056" } },
			Combat = { intervalMin = 10, intervalMax = 18,
				lines = { "rbxassetid://9113980319", "rbxassetid://9113980644", "rbxassetid://9113987603", "rbxassetid://9113985604" } },
		},

		LootTable = {
			{ itemId = "Scrap", chance = 0.9, minQty = 3, maxQty = 6, beamColor = Color3.fromRGB(180,180,180) },
			{ itemId = "GunPowder", chance = 0.8, minQty = 2, maxQty = 4, beamColor = Color3.fromRGB(180,180,180) },
			{ itemId = "Ammo9mm", chance = 0.5, minQty = 8, maxQty = 20, beamColor = Color3.fromRGB(255,220,60) },
			{ itemId = "HealthInjector", chance = 0.25, minQty = 1, maxQty = 1, beamColor = Color3.fromRGB(255,80,80) },
		},
	},
}

-- Infected SDF soldier (Anom_Soldier): moves and fights like a Ganado, but
-- the plate carrier soaks bullets and the pouches still hold ammo.
-- Shares Ganado's Animations table, so the director's clips apply to it too.
do
	local s = table.clone(EnemyConfig.Types.Ganado)
	s.MaxHealth    = 170
	s.AttackDamage = 14
	s.KickDamage   = 40
	s.GrabChance   = 0.15
	s.LootTable = {
		{ itemId = "Ammo9mm",        chance = 0.6,  minQty = 8, maxQty = 16, beamColor = Color3.fromRGB(255, 220, 60) },
		{ itemId = "AmmoShotgun",    chance = 0.3,  minQty = 2, maxQty = 4,  beamColor = Color3.fromRGB(220, 100, 50) },
		{ itemId = "Scrap",          chance = 0.5,  minQty = 1, maxQty = 3,  beamColor = Color3.fromRGB(180, 180, 180) },
		{ itemId = "HealthInjector", chance = 0.08, minQty = 1, maxQty = 1,  beamColor = Color3.fromRGB(255, 80, 80) },
	}
	EnemyConfig.Types.Soldier = s
end

-- Special anomalies. Each gets its own Animations table (filled at runtime by
-- ZombieRoundDirector) so their extra clips don't leak onto other types.
local function variant(baseName, overrides)
	local s = table.clone(EnemyConfig.Types[baseName])
	s.Animations = table.clone(s.Animations)
	for k, v in pairs(overrides) do s[k] = v end
	return s
end

-- Onryo screamer (Anom_Screamer): fragile, but her shriek (AnomalyAbilities)
-- is a huge noise that calls everything nearby and pushes the threat meter.
EnemyConfig.Types.Screamer = variant("Ganado", {
	MaxHealth = 70, WalkSpeed = 7, RunSpeed = 10, CanRun = false,
	AttackDamage = 8, GrabChance = 0, SightRange = 55,
	Ability = "Shriek", ShriekRange = 50, ShriekRadius = 150, ShriekCooldown = 16,
	ShriekDuration = 2.2, ShriekWindup = 0.45, ShriekSound = "rbxassetid://9125478014", -- ProSoundEffects Spider Screech Attack
	VoiceLines = {
		Idle = { intervalMin = 16, intervalMax = 30, chance = 0.30,
			lines = { "rbxassetid://9113984054", "rbxassetid://9113983944", "rbxassetid://9113436640" } },
		Combat = { intervalMin = 10, intervalMax = 18,
			lines = { "rbxassetid://9125474863", "rbxassetid://9125474505", "rbxassetid://9113987655" } },
	},
	LootTable = {
		{ itemId = "GreenHerb", chance = 0.5, minQty = 1, maxQty = 1, beamColor = Color3.fromRGB(80, 220, 80) },
		{ itemId = "Ammo9mm",   chance = 0.4, minQty = 6, maxQty = 12, beamColor = Color3.fromRGB(255, 220, 60) },
	},
})

-- Haiyori crawler (Anom_Crawler): legless, drags itself along the ground (low
-- and hard to hit), lunges and grabs ankles. Crawler = true makes EnemyBrain
-- drop the torso/head collision so the prone body doesn't fight the floor.
EnemyConfig.Types.Crawler = variant("Ganado", {
	MaxHealth = 70, WalkSpeed = 7, RunSpeed = 12, CanRun = true,
	AttackRange = 4.6, AttackDamage = 10, KickRange = 4.6,
	GrabChance = 0.45, GrabWindup = 0.45, GrabWeldOffset = CFrame.new(0, 0, -1.2),
	Crawler = true,
	VoiceLines = {
		Idle = { intervalMin = 16, intervalMax = 28, chance = 0.30,
			lines = { "rbxassetid://9113991846", "rbxassetid://9114625205", "rbxassetid://9113971531" } },
		Combat = { intervalMin = 10, intervalMax = 18,
			lines = { "rbxassetid://9114625189", "rbxassetid://9114625192", "rbxassetid://9113991080", "rbxassetid://9113983330" } },
	},
})

-- Gaki (Anom_Gaki): spits arcing globs of Kegare that leave burning puddles,
-- and bursts into one when it dies.
EnemyConfig.Types.Spitter = variant("Ganado", {
	MaxHealth = 130, WalkSpeed = 6, RunSpeed = 8, CanRun = false,
	AttackDamage = 12, GrabChance = 0.1,
	Ability = "Spit", SpitMinRange = 9, SpitMaxRange = 46, SpitCooldown = 5, SpitDuration = 1.1, SpitRelease = 0.55,
	SpitDamage = 14, PuddleDps = 8, PuddleTime = 7, PuddleRadius = 3.6,
	SpitSound = "rbxassetid://9113983449", SplatSound = "rbxassetid://9120590829", -- ProSoundEffects Whippy Spit + Hard Surface Splat
	VoiceLines = {
		Idle = { intervalMin = 16, intervalMax = 28, chance = 0.30,
			lines = { "rbxassetid://9113991846", "rbxassetid://9113991963", "rbxassetid://9114624129" } },
		Combat = { intervalMin = 10, intervalMax = 18,
			lines = { "rbxassetid://9125475729", "rbxassetid://9125475724", "rbxassetid://9125475751", "rbxassetid://9113983544" } },
	},
})

-- Yomigaeri: a body nobody drained of its Kegare, risen again (HarvestService).
-- Faster and tougher; moves like the runners (shares their Animations).
do
	local y = table.clone(EnemyConfig.Types.GanadoSprint)
	y.MaxHealth = 220
	y.WalkSpeed = 9
	y.RunSpeed = 15
	y.CanRun = true
	y.AttackDamage = 18
	y.GrabChance = 0.3
	y.LootTable = {
		{ itemId = "Ammo9mm",        chance = 0.5,  minQty = 8, maxQty = 16, beamColor = Color3.fromRGB(255, 220, 60) },
		{ itemId = "HealthInjector", chance = 0.12, minQty = 1, maxQty = 1,  beamColor = Color3.fromRGB(255, 80, 80) },
	}
	EnemyConfig.Types.Yomigaeri = y
end

-- Dec 21 2026 roster. like() is a shallow clone, so each new type shares its base
-- type's Animations table and picks up the clips ZombieRoundDirector registers for it.
local function like(baseName, overrides)
	local s = table.clone(EnemyConfig.Types[baseName])
	for k, v in pairs(overrides) do s[k] = v end
	return s
end

-- Izakaya cook (Anom_Chef): heavier hands, still swings like a cleaver.
EnemyConfig.Types.Cook = like("Ganado", {
	MaxHealth = 120, AttackDamage = 17, AttackCooldown = 1.9, KickDamage = 45,
	LootTable = {
		{ itemId = "GreenHerb", chance = 0.5, minQty = 1, maxQty = 1, beamColor = Color3.fromRGB(80, 220, 80) },
		{ itemId = "Scrap",     chance = 0.6, minQty = 1, maxQty = 3, beamColor = Color3.fromRGB(180, 180, 180) },
		{ itemId = "Ammo9mm",   chance = 0.3, minQty = 5, maxQty = 12, beamColor = Color3.fromRGB(255, 220, 60) },
	},
})

-- Drowned fisherman (Anom_Drowned): up from the river. Slow, half-blind,
-- but it hears everything and it never lets go.
EnemyConfig.Types.Drowned = like("Ganado", {
	MaxHealth = 150, WalkSpeed = 6.5, RunSpeed = 10, SightRange = 32, HearingRange = 110,
	AttackDamage = 13, GrabChance = 0.5, GrabWindup = 0.45, GrabDamagePerSecond = 5, GrabEscapeThreshold = 18,
	LootTable = {
		{ itemId = "GreenHerb", chance = 0.35, minQty = 1, maxQty = 1, beamColor = Color3.fromRGB(80, 220, 80) },
		{ itemId = "GunPowder", chance = 0.6,  minQty = 1, maxQty = 3, beamColor = Color3.fromRGB(180, 180, 180) },
	},
})

-- Kumi enforcer (Anom_Yakuza): fast, mean, carries a full mag on him.
EnemyConfig.Types.Enforcer = like("GanadoSprint", {
	MaxHealth = 190, RunSpeed = 14, AttackDamage = 20, KickDamage = 35, GrabChance = 0.25,
	LootTable = {
		{ itemId = "Ammo9mm",        chance = 0.7,  minQty = 8, maxQty = 18, beamColor = Color3.fromRGB(255, 220, 60) },
		{ itemId = "HealthInjector", chance = 0.12, minQty = 1, maxQty = 1,  beamColor = Color3.fromRGB(255, 80, 80) },
	},
})

-- Kidotai riot officer (Anom_Riot): the duralumin shield on its left arm stops
-- rounds (WeaponServer, BulletShield parts). Flank it, or shoot over the shield.
EnemyConfig.Types.Riot = like("Ganado", {
	MaxHealth = 180, WalkSpeed = 7, RunSpeed = 10, AttackDamage = 18, KickDamage = 30, GrabChance = 0,
	AttackSlotWeight = 2, Shielded = true,
	LootTable = {
		{ itemId = "Ammo9mm",     chance = 0.7, minQty = 8, maxQty = 16, beamColor = Color3.fromRGB(255, 220, 60) },
		{ itemId = "AmmoShotgun", chance = 0.3, minQty = 2, maxQty = 4,  beamColor = Color3.fromRGB(220, 100, 50) },
	},
})

-- SDF decon trooper (Anom_Hazmat): swollen with Kegare under the suit. When it
-- dies the suit tears: gas burst, a wide burning puddle and a noise (AnomalyAbilities.Burst).
EnemyConfig.Types.Bloater = like("Ganado", {
	MaxHealth = 150, WalkSpeed = 6, RunSpeed = 9, AttackDamage = 12, GrabChance = 0.1,
	Ability = "Burst", BurstRadius = 9, BurstDamage = 24, BurstNoise = 90, BurstPuddleScale = 2.1,
	PuddleDps = 10, PuddleTime = 9, PuddleRadius = 3.6,
	BurstSound = "rbxassetid://9116326720", SplatSound = "rbxassetid://9120590829",
	LootTable = {
		{ itemId = "HealthInjector", chance = 0.2,  minQty = 1, maxQty = 1, beamColor = Color3.fromRGB(255, 80, 80) },
		{ itemId = "GreenHerb",      chance = 0.45, minQty = 1, maxQty = 1, beamColor = Color3.fromRGB(80, 220, 80) },
	},
})

-- Station 2 firefighter (Anom_Firefighter): turnout gear and an air tank. A
-- slow wall of a thing; fire barely touches it (FireResist, SpellService).
EnemyConfig.Types.Smokeeater = like("Tank", {
	MaxHealth = 360, WalkSpeed = 5.5, AttackDamage = 26, FireResist = 0.25,
	LootTable = {
		{ itemId = "Scrap",          chance = 0.9,  minQty = 3, maxQty = 6, beamColor = Color3.fromRGB(180, 180, 180) },
		{ itemId = "GunPowder",      chance = 0.8,  minQty = 2, maxQty = 4, beamColor = Color3.fromRGB(180, 180, 180) },
		{ itemId = "HealthInjector", chance = 0.25, minQty = 1, maxQty = 1, beamColor = Color3.fromRGB(255, 80, 80) },
	},
})

-- Hanayome, the bride (Anom_Bride): an onryo in her shiromuku. Faster than the
-- screamer, louder, and she reaches for you.
EnemyConfig.Types.Hanayome = like("Screamer", {
	MaxHealth = 90, WalkSpeed = 8.5, RunSpeed = 13, CanRun = true, AttackDamage = 11, GrabChance = 0.25,
	ShriekCooldown = 14, ShriekRadius = 170,
})

-- Dec 22 2026: the dead of the Tokoyo Death Highway.
-- Long-haul trucker (Anom_Trucker): big arms, still holding the wheel he tore off.
EnemyConfig.Types.Trucker = like("Ganado", {
	MaxHealth = 175, WalkSpeed = 6.5, RunSpeed = 9.5, AttackDamage = 21, AttackCooldown = 2.0, AttackRange = 6, KickDamage = 40, GrabChance = 0.2,
	LootTable = {
		{ itemId = "Scrap",          chance = 0.8,  minQty = 2, maxQty = 4, beamColor = Color3.fromRGB(180, 180, 180) },
		{ itemId = "GunPowder",      chance = 0.45, minQty = 1, maxQty = 2, beamColor = Color3.fromRGB(180, 180, 180) },
		{ itemId = "HealthInjector", chance = 0.12, minQty = 1, maxQty = 1, beamColor = Color3.fromRGB(255, 80, 80) },
	},
})
-- Bosozoku (Anom_Bosozoku): white tokko-fuku, nail bat, long reach. Runs in a pack and side-steps your aim.
EnemyConfig.Types.Bosozoku = like("GanadoSprint", {
	MaxHealth = 130, RunSpeed = 15.5, AttackDamage = 19, AttackRange = 6.5, AttackCooldown = 1.5, KickDamage = 40, GrabChance = 0, Agile = true,
	LootTable = {
		{ itemId = "Ammo9mm", chance = 0.6, minQty = 6, maxQty = 14, beamColor = Color3.fromRGB(255, 220, 60) },
		{ itemId = "Scrap",   chance = 0.4, minQty = 1, maxQty = 2,  beamColor = Color3.fromRGB(180, 180, 180) },
	},
})
-- Racer (Anom_Racer): the fastest thing on the road. The helmet takes three rounds, then it flies off (WeaponServer, ShieldHP).
EnemyConfig.Types.Racer = like("GanadoSprint", {
	MaxHealth = 105, RunSpeed = 18, AttackDamage = 14, KickDamage = 50, GrabChance = 0.15, Agile = true,
	LootTable = {
		{ itemId = "AmmoRifle",      chance = 0.4,  minQty = 5, maxQty = 12, beamColor = Color3.fromRGB(120, 200, 120) },
		{ itemId = "HealthInjector", chance = 0.15, minQty = 1, maxQty = 1,  beamColor = Color3.fromRGB(255, 80, 80) },
	},
})
-- Pump attendant (Anom_PumpMan): two full cans on his back. Dead or alive he goes up like a barrel, and takes the pack with him.
EnemyConfig.Types.PumpMan = like("Ganado", {
	MaxHealth = 135, WalkSpeed = 7, RunSpeed = 11, AttackDamage = 13, GrabChance = 0.35,
	Ability = "Burst", BurstExplode = true, BurstRadius = 14, BurstDamage = 150, BurstHurt = 36, BurstFuse = 0.55, BurstNoise = 140,
	BurstPuddleScale = 2.2, PuddleDps = 11, PuddleTime = 8, PuddleRadius = 3.6,
	BurstSound = "rbxassetid://9116326720", SplatSound = "rbxassetid://9120590829",
	LootTable = {
		{ itemId = "GunPowder", chance = 0.7, minQty = 2, maxQty = 4, beamColor = Color3.fromRGB(180, 180, 180) },
	},
})
-- the quick ones side-step out of a survivor's aim (EnemyBrain)
for _, t in ipairs({ "GanadoSprint", "Enforcer", "Hanayome", "Yomigaeri" }) do
	if EnemyConfig.Types[t] then EnemyConfig.Types[t].Agile = true end
end

-- Mukuro (Jan 2 2027): infected so long that nothing of a person is left. One kind walks and hits hard, the other runs on all fours and jumps.
-- Their Animations are their own (ZombieRoundDirector fills them).
for name, d in pairs({
	Mukuro = { "Ganado", { MaxHealth = 110, WalkSpeed = 8.5, RunSpeed = 14, CanRun = true, AttackDamage = 15, AttackRange = 5.6, GrabChance = 0.15 } },
	MukuroQuad = { "GanadoSprint", { MaxHealth = 75, WalkSpeed = 9, RunSpeed = 18, CanRun = true, AttackDamage = 13, AttackRange = 5.8, GrabChance = 0, SightRange = 60 } },
}) do
	local t = like(d[1], d[2])
	t.Animations = table.clone(EnemyConfig.Types[d[1] ].Animations)
	EnemyConfig.Types[name] = t
end

function EnemyConfig.get(enemyType)
	local resolved = enemyType or EnemyConfig.DefaultType
	local cfg = EnemyConfig.Types[resolved]
	if not cfg then
		cfg = EnemyConfig.Types[EnemyConfig.DefaultType]
	end
	return cfg
end

function EnemyConfig.rollLoot(enemyType)
	local cfg = EnemyConfig.get(enemyType)
	local results = {}

	if not cfg.LootTable then return results end

	for _, entry in ipairs(cfg.LootTable) do
		if math.random() <= entry.chance then
			local minQty = entry.minQty or 1
			local maxQty = entry.maxQty or minQty
			local qty = math.random(minQty, maxQty)
			table.insert(results, { itemId = entry.itemId, quantity = qty, beamColor = entry.beamColor })
		end
	end

	return results
end

return EnemyConfig

-- (blocks 1) Jan 2 2027
