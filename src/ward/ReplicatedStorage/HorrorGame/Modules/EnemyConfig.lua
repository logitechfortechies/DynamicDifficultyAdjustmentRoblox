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
			zombieGrunt = "rbxassetid://107248587053922",
			kickImpact  = "rbxassetid://",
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
				intervalMin = 12,   -- 
				intervalMax = 25,   -- 
				chance      = 0.35, -- 
				lines = {
					"rbxassetid://7132748063",
					"rbxassetid://7173952925",
					"rbxassetid://7173954266",
					"rbxassetid://121905598120738",
				},
			},
			Combat = {
				intervalMin = 6, 
				intervalMax = 12,  
				lines = {
					"rbxassetid://6532401183",
					"rbxassetid://6816584267",
					"rbxassetid://140182609348565",
					"rbxassetid://132809903103730",
					"rbxassetid://128200360760755",
					"rbxassetid://116207248543871",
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
			zombieGrunt = "rbxassetid://107248587053922",
			kickImpact  = "rbxassetid://",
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
				intervalMin = 12,
				intervalMax = 25,
				chance      = 1,
				lines = {
					"rbxassetid://7132748063",
					"rbxassetid://7173952925",
					"rbxassetid://7173954266",
					"rbxassetid://121905598120738",
				},
			},
			Combat = {
				intervalMin = 6,
				intervalMax = 12,
				lines = {
					"rbxassetid://6532401183",
					"rbxassetid://6816584267",
					"rbxassetid://140182609348565",
					"rbxassetid://132809903103730",
					"rbxassetid://128200360760755",
					"rbxassetid://116207248543871",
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
			zombieGrunt = "rbxassetid://107248587053922",
			kickImpact  = "rbxassetid://",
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
			Idle = { intervalMin = 14, intervalMax = 28, chance = 0.3,
				lines = { "rbxassetid://7132748063", "rbxassetid://7173952925" } },
			Combat = { intervalMin = 7, intervalMax = 13,
				lines = { "rbxassetid://6532401183", "rbxassetid://6816584267" } },
		},

		LootTable = {
			{ itemId = "Scrap", chance = 0.9, minQty = 3, maxQty = 6, beamColor = Color3.fromRGB(180,180,180) },
			{ itemId = "GunPowder", chance = 0.8, minQty = 2, maxQty = 4, beamColor = Color3.fromRGB(180,180,180) },
			{ itemId = "Ammo9mm", chance = 0.5, minQty = 8, maxQty = 20, beamColor = Color3.fromRGB(255,220,60) },
			{ itemId = "HealthInjector", chance = 0.25, minQty = 1, maxQty = 1, beamColor = Color3.fromRGB(255,80,80) },
		},
	},
}

-- Infected JGSDF soldier (Anom_Soldier): moves and fights like a Ganado, but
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
	ShriekDuration = 2.2, ShriekWindup = 0.45, ShriekSound = "rbxassetid://6820337405",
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
})

-- Gaki (Anom_Gaki): spits arcing globs of Kegare that leave burning puddles,
-- and bursts into one when it dies.
EnemyConfig.Types.Spitter = variant("Ganado", {
	MaxHealth = 130, WalkSpeed = 6, RunSpeed = 8, CanRun = false,
	AttackDamage = 12, GrabChance = 0.1,
	Ability = "Spit", SpitMinRange = 9, SpitMaxRange = 46, SpitCooldown = 5, SpitDuration = 1.1, SpitRelease = 0.55,
	SpitDamage = 14, PuddleDps = 8, PuddleTime = 7, PuddleRadius = 3.6,
	SpitSound = "rbxassetid://124167895411967", SplatSound = "rbxassetid://96883255758820",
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
