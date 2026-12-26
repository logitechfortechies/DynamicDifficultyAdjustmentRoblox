-- CosmeticCatalog
-- Shared catalog of High-Poly 3D Weapon Skins (14 on the v3 firearms + 3 v3 melee models, all baked Blender PBR, no glow),
-- Flashlight Lenses, and Survivor Titles.
-- Used by CosmeticService, LootboxService, WeaponDisplayService, WeaponController, CosmeticClient, ArmoryUI, LootboxUI.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = {}

Catalog.CATEGORIES = { "WeaponSkins", "SpellSkins", "FlashlightLenses", "SurvivorTitles" }

Catalog.CATEGORY_META = {
	WeaponSkins      = { title = "WEAPON SKINS",      sub = "HIGH-POLY 3D CUSTOM FIREARM MODELS UNBOXED IN RELIQUARY CASES",        attr = "Cosmetic_WeaponSkin" },
	SpellSkins       = { title = "SPELL SKINS",       sub = "CUSTOM ARCANE VFX & SFX FINISHES UNBOXED IN ONMYO GRIMOIRE CASES",       attr = "Cosmetic_SpellSkin" },
	FlashlightLenses = { title = "FLASHLIGHT LENSES", sub = "TACTICAL BEAM FILTERS VISIBLE TO YOUR WHOLE SQUAD",                      attr = "Cosmetic_Flashlight" },
	SurvivorTitles   = { title = "SURVIVOR TITLES",   sub = "STANDS BEFORE YOUR NAME IN THE CHAT",                        attr = "Cosmetic_Title" },
}

-- Elemental VFX & SFX signatures for Mythic, Covert, Classified & signature Restricted weapon skins
Catalog.WEAPON_FX = {
	WS_M4_Futsunushi = {
		tier = "Mythic", style = "astral",
		primary = Color3.fromRGB(122, 255, 224), secondary = Color3.fromRGB(255, 226, 118), core = Color3.fromRGB(255, 255, 255),
		shotSound = "rbxassetid://136408311261279", shotPitch = 1.48, shotVol = 0.34,
		killSound = "rbxassetid://186311262", killPitch = 1.35,
		tracerWidth = 0.14, killPillar = true, auraRate = 22,
	},
	WS_Magnum_Amaterasu = {
		tier = "Mythic", style = "solar",
		primary = Color3.fromRGB(255, 214, 72), secondary = Color3.fromRGB(255, 134, 34), core = Color3.fromRGB(255, 252, 224),
		shotSound = "rbxassetid://186311262", shotPitch = 1.62, shotVol = 0.38,
		killSound = "rbxassetid://131598496122789", killPitch = 1.12,
		tracerWidth = 0.16, killPillar = true, auraRate = 24,
	},
	WS_Shotgun_Kagutsuchi = {
		tier = "Covert", style = "inferno",
		primary = Color3.fromRGB(255, 96, 36), secondary = Color3.fromRGB(255, 206, 74), core = Color3.fromRGB(255, 240, 195),
		shotSound = "rbxassetid://9114446852", shotPitch = 1.25, shotVol = 0.42,
		killSound = "rbxassetid://9114446802", killPitch = 0.95,
		tracerWidth = 0.11, killPillar = true, auraRate = 18,
	},
	WS_M4_OniShogun = {
		tier = "Covert", style = "crimson",
		primary = Color3.fromRGB(245, 44, 52), secondary = Color3.fromRGB(255, 198, 72), core = Color3.fromRGB(255, 225, 220),
		shotSound = "rbxassetid://9120972321", shotPitch = 1.42, shotVol = 0.30,
		killSound = "rbxassetid://9120972444", killPitch = 1.05,
		tracerWidth = 0.11, killPillar = true, auraRate = 18,
	},
	WS_Magnum_Raijin = {
		tier = "Classified", style = "thunder",
		primary = Color3.fromRGB(88, 224, 255), secondary = Color3.fromRGB(165, 246, 255), core = Color3.fromRGB(240, 252, 255),
		shotSound = "rbxassetid://9120386436", shotPitch = 1.55, shotVol = 0.34,
		tracerWidth = 0.10, killPillar = false, auraRate = 14,
	},
	WS_SMG_YomiCrimson = {
		tier = "Classified", style = "void",
		primary = Color3.fromRGB(224, 52, 168), secondary = Color3.fromRGB(142, 42, 232), core = Color3.fromRGB(255, 205, 245),
		shotSound = "rbxassetid://9120972323", shotPitch = 1.55, shotVol = 0.24,
		tracerWidth = 0.08, killPillar = false, auraRate = 14,
	},
	WS_Rifle_HisameFrost = {
		tier = "Classified", style = "frost",
		primary = Color3.fromRGB(130, 236, 255), secondary = Color3.fromRGB(220, 250, 255), core = Color3.fromRGB(255, 255, 255),
		shotSound = "rbxassetid://137212568357148", shotPitch = 1.65, shotVol = 0.30,
		tracerWidth = 0.10, killPillar = false, auraRate = 14,
	},
	WS_M4_KitsuneAzure = {
		tier = "Restricted", style = "foxfire",
		primary = Color3.fromRGB(82, 198, 255), secondary = Color3.fromRGB(185, 238, 255), core = Color3.fromRGB(240, 250, 255),
		tracerWidth = 0.07, killPillar = false, auraRate = 8,
	},
	WS_USP_Printstream = {
		tier = "Restricted", style = "prism",
		primary = Color3.fromRGB(238, 246, 255), secondary = Color3.fromRGB(115, 235, 255), core = Color3.fromRGB(255, 255, 255),
		tracerWidth = 0.07, killPillar = false, auraRate = 6,
	},
}

Catalog.WEAPONS = {
	{ id = "M4",           name = "M4 Carbine",    baseModel = "TLN_M4" },
	{ id = "Shotgun",      name = "Pump Shotgun",  baseModel = "TLN_Shotgun" },
	{ id = "Magnum44",     name = "Magnum .44",    baseModel = "TLN_Magnum" },
	{ id = "HuntingRifle", name = "Hunting Rifle", baseModel = "TLN_HuntingRifle" },
	{ id = "SMG",          name = "Uzi SMG",       baseModel = "TLN_SMG" },
	{ id = "USP",          name = "USP .45",       baseModel = "TLN_USP" },
	{ id = "Handgun",      name = "Marakov",       baseModel = "TLN_Marakov" },
	{ id = "Judge",        name = "Engraved .410", baseModel = "TLN_Judge" },
	{ id = "ASVAL",        name = "AS VAL",        baseModel = "TLN_ASVAL", admin = true },
	{ id = "Minigun",      name = "Minigun",       baseModel = "TLN_Minigun", admin = true },
	{ id = "Katana",       name = "Katana",        baseModel = nil, melee = true, admin = true },
	-- (Dec 19 2026) melee weapons take skins too: MeleeServer shows the equipped skin model (HorrorGame.WeaponSkins)
	{ id = "CombatKnife",  name = "Combat Knife",  baseModel = nil, melee = true },
	{ id = "FireAxe",      name = "Fire Axe",      baseModel = nil, melee = true },
	{ id = "Crowbar",      name = "Crowbar",       baseModel = nil, melee = true },
}

Catalog.WEAPONS_BY_ID = {}
for _, w in ipairs(Catalog.WEAPONS) do
	Catalog.WEAPONS_BY_ID[w.id] = w
end

Catalog.ITEMS = {
	WeaponSkins = {
		{
			id = "Standard",
			name = "Factory Issue",
			weapon = nil, -- applies as default for every firearm
			model = nil,
			rarity = nil,
			price = 0,
			desc = "Standard-issue factory parkerized firearm finish.",
			swatch = Color3.fromRGB(72, 76, 82),
			icon = "",
		},
		-- MIL-SPEC (BLUE)
		{
			id = "WS_Marakov_NightOps",
			name = "SDF Night Ops",
			weapon = "Handgun",
			model = "WS_Marakov_NightOps",
			rarity = "MilSpec",
			caseOnly = true,
			price = 0,
			desc = "Urban splinter-camo cerakote Marakov with blacked-out controls and a stippled black grip.",
			swatch = Color3.fromRGB(75, 105, 255),
			icon = "rbxassetid://94800956390221",
		},
		{
			id = "WS_SMG_Hazard",
			name = "Hoshizora Hazard",
			weapon = "SMG",
			model = "WS_SMG_Hazard",
			rarity = "MilSpec",
			caseOnly = true,
			price = 0,
			desc = "Subway-maintenance Uzi in worn yellow-and-black hazard paint over a black lower.",
			swatch = Color3.fromRGB(240, 178, 28),
			icon = "rbxassetid://84145902427892",
		},
		{
			id = "WS_Judge_SakuraBrass",
			name = "Sakura Brass",
			weapon = "Judge",
			model = "WS_Judge_SakuraBrass",
			rarity = "MilSpec",
			caseOnly = true,
			price = 0,
			desc = "Scroll-engraved antique brass revolver with lacquered sakura cherrywood grips.",
			swatch = Color3.fromRGB(218, 168, 74),
			icon = "rbxassetid://120047907541693",
		},
		{
			id = "WS_Rifle_CedarStalker",
			name = "Cedar Stalker",
			weapon = "HuntingRifle",
			model = "WS_Rifle_CedarStalker",
			rarity = "MilSpec",
			caseOnly = true,
			price = 0,
			desc = "Weathered mountain-cedar stock on an olive-parkerised action and scope.",
			swatch = Color3.fromRGB(150, 92, 54),
			icon = "rbxassetid://127669107673729",
		},
		{
			id = "WS_Axe_FireBrigade",
			name = "Fire Brigade",
			weapon = "FireAxe",
			model = "WS_Axe_FireBrigade",
			rarity = "MilSpec",
			caseOnly = true,
			price = 0,
			desc = "Station-issue fire axe: chipped red head, honed steel edge, ash haft with a black cloth wrap.",
			swatch = Color3.fromRGB(200, 40, 32),
			icon = "rbxassetid://133434554042619",
		},
		{
			id = "WS_Crowbar_Wrecker",
			name = "Red Wrecker",
			weapon = "Crowbar",
			model = "WS_Crowbar_Wrecker",
			rarity = "MilSpec",
			caseOnly = true,
			price = 0,
			desc = "Hex-stock wrecking bar in worn red enamel with a taped grip and bright-ground claw.",
			swatch = Color3.fromRGB(214, 58, 46),
			icon = "rbxassetid://79319287223805",
		},
		-- RESTRICTED (PURPLE)
		{
			id = "WS_Knife_Bowie",
			name = "Brass Bowie",
			weapon = "CombatKnife",
			model = "WS_Knife_Bowie",
			rarity = "Restricted",
			caseOnly = true,
			price = 0,
			desc = "Clip-point Bowie with a fullered blade, brass guard and pommel, and a stacked-leather grip.",
			swatch = Color3.fromRGB(196, 150, 70),
			icon = "rbxassetid://115927709115181",
		},
		{
			id = "WS_USP_Printstream",
			name = "Printstream Ivory",
			weapon = "USP",
			model = "WS_USP_Printstream",
			rarity = "Restricted",
			caseOnly = true,
			price = 0,
			desc = "Pearl-white slide and frame flowing with black and vermilion print lines, blacked-out controls.",
			swatch = Color3.fromRGB(232, 228, 222),
			icon = "rbxassetid://130271638090523",
		},
		{
			id = "WS_Shotgun_Damascus",
			name = "Kurogane Damascus",
			weapon = "Shotgun",
			model = "WS_Shotgun_Damascus",
			rarity = "Restricted",
			caseOnly = true,
			price = 0,
			desc = "Folded Damascus-steel receiver and barrel over a polished ebony stock.",
			swatch = Color3.fromRGB(115, 138, 165),
			icon = "rbxassetid://70715432888926",
		},
		{
			id = "WS_M4_KitsuneAzure",
			name = "Kitsune Azure",
			weapon = "M4",
			model = "WS_M4_KitsuneAzure",
			rarity = "Restricted",
			caseOnly = true,
			price = 0,
			desc = "Porcelain-white receiver brushed with indigo foxfire swirls, indigo furniture.",
			swatch = Color3.fromRGB(70, 185, 255),
			icon = "rbxassetid://114081582609576",
		},
		-- CLASSIFIED (PINK)
		{
			id = "WS_Magnum_Raijin",
			name = "Raijin Thunder",
			weapon = "Magnum44",
			model = "WS_Magnum_Raijin",
			rarity = "Classified",
			caseOnly = true,
			price = 0,
			desc = "Cobalt-blued heavy revolver engraved with copper lightning, copper cylinder and hammer.",
			swatch = Color3.fromRGB(68, 175, 255),
			icon = "rbxassetid://95321910722075",
		},
		{
			id = "WS_SMG_YomiCrimson",
			name = "Yomi Crimson",
			weapon = "SMG",
			model = "WS_SMG_YomiCrimson",
			rarity = "Classified",
			caseOnly = true,
			price = 0,
			desc = "Glossy obsidian Uzi split by crimson-lacquered Kegare fissures.",
			swatch = Color3.fromRGB(220, 46, 128),
			icon = "rbxassetid://93246670754728",
		},
		{
			id = "WS_Rifle_HisameFrost",
			name = "Hisame Frostbite",
			weapon = "HuntingRifle",
			model = "WS_Rifle_HisameFrost",
			rarity = "Classified",
			caseOnly = true,
			price = 0,
			desc = "Winter-splinter stock in ice and steel blue over a sapphire-blued action and barrel.",
			swatch = Color3.fromRGB(110, 224, 255),
			icon = "rbxassetid://105126989802326",
		},
		-- COVERT (RED)
		{
			id = "WS_Shotgun_Kagutsuchi",
			name = "Kagutsuchi Dragon",
			weapon = "Shotgun",
			model = "WS_Shotgun_Kagutsuchi",
			rarity = "Covert",
			caseOnly = true,
			price = 0,
			desc = "Crimson dragon-scale lacquered stock and forend on a scale-engraved aged-bronze receiver.",
			swatch = Color3.fromRGB(235, 75, 45),
			icon = "rbxassetid://125182786569175",
		},
		{
			id = "WS_M4_OniShogun",
			name = "Oni Shogun",
			weapon = "M4",
			model = "WS_M4_OniShogun",
			rarity = "Covert",
			caseOnly = true,
			price = 0,
			desc = "Vermilion and black urushi lacquer flecked with gold leaf, 24K gold pins.",
			swatch = Color3.fromRGB(220, 38, 42),
			icon = "rbxassetid://71668471718481",
		},
		-- EXCEEDINGLY RARE SPECIAL ITEM (GOLD ★)
		{
			id = "WS_Magnum_Amaterasu",
			name = "★ Amaterasu Sovereign",
			weapon = "Magnum44",
			model = "WS_Magnum_Amaterasu",
			rarity = "Mythic",
			caseOnly = true,
			price = 0,
			desc = "Exceedingly Rare. Hand-engraved 24K sun-gold revolver with an ivory pearl grip.",
			swatch = Color3.fromRGB(255, 215, 0),
			icon = "rbxassetid://85189040582328",
		},
		{
			id = "WS_M4_Futsunushi",
			name = "★ Futsunushi Astral",
			weapon = "M4",
			model = "WS_M4_Futsunushi",
			rarity = "Mythic",
			caseOnly = true,
			price = 0,
			desc = "Exceedingly Rare. Star-engraved white-gold receiver with a jade handguard and porcelain furniture.",
			swatch = Color3.fromRGB(255, 215, 0),
			icon = "rbxassetid://88902994979118",
		},
		-- ??? (UNKNOWN, 0.5%) - Dec 19 2026
		{
			id = "WS_M4_Tenku",
			name = "??? Tenku",
			weapon = "M4",
			model = "WS_M4_Tenku",
			rarity = "Unknown",
			caseOnly = true,
			price = 0,
			desc = "???. Cloud-marbled white cerakote over a sky-blue anodised handguard and magazine.",
			swatch = Color3.fromRGB(120, 190, 240),
			icon = "rbxassetid://76778061456948",
		},
		{
			id = "WS_Shotgun_Hanafubuki",
			name = "??? Hanafubuki",
			weapon = "Shotgun",
			model = "WS_Shotgun_Hanafubuki",
			rarity = "Unknown",
			caseOnly = true,
			price = 0,
			desc = "???. Pearl-white stock inlaid with sakura petals over an engraved rose-gold receiver.",
			swatch = Color3.fromRGB(240, 150, 180),
			icon = "rbxassetid://119765127780837",
		},
	},
	SpellSkins = {
		{
			id = "Default",
			name = "Traditional Rite",
			spell = nil,
			rarity = nil,
			price = 0,
			desc = "Original Yomikawa Onmyodo visual & audio manifestation.",
			swatch = Color3.fromRGB(130, 138, 152),
		},
		-- MIL-SPEC (BLUE)
		{
			id = "SS_Kiri_BloodMist",
			name = "Crimson Miasma",
			spell = "Kiri",
			rarity = "MilSpec",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(215, 42, 54),
			secondary = Color3.fromRGB(110, 18, 28),
			core = Color3.fromRGB(255, 165, 170),
			style = "blood",
			soundPack = { cast = "rbxassetid://9114446277", burst = "rbxassetid://186311262", pitch = 0.78 },
			desc = "Transforms Kiri's mist censer into rolling scarlet battlefield miasma with haunting shrine chimes.",
			swatch = Color3.fromRGB(215, 42, 54),
		},
		{
			id = "SS_Yaiba_NeonForge",
			name = "Plasma Edge",
			spell = "Yaiba",
			rarity = "MilSpec",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(72, 228, 255),
			secondary = Color3.fromRGB(145, 82, 255),
			core = Color3.fromRGB(240, 252, 255),
			style = "plasma",
			soundPack = { cast = "rbxassetid://9120972321", burst = "rbxassetid://9120386436", pitch = 1.45 },
			desc = "Superheated cyan-violet kunai blades that streak with plasma ribbons and electric impact snaps.",
			swatch = Color3.fromRGB(72, 228, 255),
		},
		{
			id = "SS_Ishigaki_Obsidian",
			name = "Kurogane Bastion",
			spell = "Ishigaki",
			rarity = "MilSpec",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(220, 56, 42),
			secondary = Color3.fromRGB(36, 26, 32),
			core = Color3.fromRGB(255, 150, 88),
			style = "obsidian",
			soundPack = { cast = "rbxassetid://9114589313", burst = "rbxassetid://79476956608476", pitch = 0.72 },
			desc = "Raises a volcanic obsidian rampart laced with glowing crimson fissures and deep metallic tremors.",
			swatch = Color3.fromRGB(220, 56, 42),
		},
		{
			id = "SS_Kodama_AutumnGold",
			name = "Gilded Shrine Spirit",
			spell = "Kodama",
			rarity = "MilSpec",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(255, 198, 72),
			secondary = Color3.fromRGB(235, 118, 42),
			core = Color3.fromRGB(255, 245, 200),
			style = "autumn",
			soundPack = { cast = "rbxassetid://131598496122789", burst = "rbxassetid://186311262", pitch = 1.15 },
			desc = "Bathes Kodama in warm golden autumn fireflies with radiant sanctuary bell chimes.",
			swatch = Color3.fromRGB(255, 198, 72),
		},
		-- RESTRICTED (PURPLE)
		{
			id = "SS_Kitsunebi_Soulfire",
			name = "Hitodama Soulfire",
			spell = "Kitsunebi",
			rarity = "Restricted",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(168, 92, 255),
			secondary = Color3.fromRGB(76, 195, 255),
			core = Color3.fromRGB(235, 224, 255),
			style = "soulfire",
			soundPack = { cast = "rbxassetid://9114446852", burst = "rbxassetid://186311262", pitch = 1.25 },
			desc = "Spectral violet-blue ghostfire orb & burning ground paired with eerie bell-chime detonations.",
			swatch = Color3.fromRGB(168, 92, 255),
		},
		{
			id = "SS_Ibara_BloodBriar",
			name = "Kegare Bloodbriar",
			spell = "Ibara",
			rarity = "Restricted",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(235, 38, 62),
			secondary = Color3.fromRGB(72, 12, 24),
			core = Color3.fromRGB(255, 150, 165),
			style = "blood",
			soundPack = { cast = "rbxassetid://137212568357148", burst = "rbxassetid://9114589313", pitch = 0.82 },
			desc = "Erupts cursed crimson Kegare brambles drenched in glowing scarlet ichor and bone-snap audio.",
			swatch = Color3.fromRGB(235, 38, 62),
		},
		{
			id = "SS_Hisame_BloodMoon",
			name = "Bloodmoon Hail",
			spell = "Hisame",
			rarity = "Restricted",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(245, 58, 94),
			secondary = Color3.fromRGB(160, 24, 62),
			core = Color3.fromRGB(255, 210, 224),
			style = "bloodice",
			soundPack = { cast = "rbxassetid://9120972321", burst = "rbxassetid://137212568357148", pitch = 1.48 },
			desc = "Calls down razor scarlet ruby-crystal shards from an ominous crimson halo with glass-shatter chimes.",
			swatch = Color3.fromRGB(245, 58, 94),
		},
		-- CLASSIFIED (PINK)
		{
			id = "SS_Onibi_Sakura",
			name = "Sakura Spirit",
			spell = "Onibi",
			rarity = "Classified",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(255, 134, 194),
			secondary = Color3.fromRGB(255, 206, 232),
			core = Color3.fromRGB(255, 246, 250),
			style = "sakura",
			soundPack = { cast = "rbxassetid://131598496122789", burst = "rbxassetid://186311262", pitch = 1.45 },
			desc = "Luminous cherry-blossom wisp scattering glowing pink petals and shimmering koto chimes on every leap.",
			swatch = Color3.fromRGB(255, 134, 194),
		},
		{
			id = "SS_Suikyo_Moonlight",
			name = "Tsukuyomi Mirror",
			spell = "Suikyo",
			rarity = "Classified",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(162, 178, 255),
			secondary = Color3.fromRGB(98, 72, 235),
			core = Color3.fromRGB(242, 246, 255),
			style = "moonlight",
			soundPack = { cast = "rbxassetid://186311262", burst = "rbxassetid://131598496122789", pitch = 1.32 },
			desc = "Silver-indigo lunar mirror sanctuary radiating moonlight ripples and celestial chime harmonics.",
			swatch = Color3.fromRGB(162, 178, 255),
		},
		{
			id = "SS_Kanashibari_Hellfire",
			name = "Infernal Shackles",
			spell = "Kanashibari",
			rarity = "Classified",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(255, 92, 34),
			secondary = Color3.fromRGB(255, 204, 72),
			core = Color3.fromRGB(255, 242, 200),
			style = "hellfire",
			soundPack = { cast = "rbxassetid://96513227575454", burst = "rbxassetid://9114446802", pitch = 0.88 },
			desc = "White-hot forged infernal chains wreathed in roaring flame sparks and heavy anvil-clash SFX.",
			swatch = Color3.fromRGB(255, 92, 34),
		},
		-- COVERT (RED)
		{
			id = "SS_Kekkai_Imperial",
			name = "Imperial Sanctum",
			spell = "Kekkai",
			rarity = "Covert",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(255, 212, 74),
			secondary = Color3.fromRGB(235, 58, 48),
			core = Color3.fromRGB(255, 250, 224),
			style = "imperial",
			soundPack = { cast = "rbxassetid://186311262", burst = "rbxassetid://136408311261279", pitch = 0.92 },
			desc = "24K gilded shrine barrier dome encircled by golden spirit sparks and grand temple-gong resonance.",
			swatch = Color3.fromRGB(255, 212, 74),
		},
		{
			id = "SS_Mizuchi_JadeDragon",
			name = "Jade Celestial Dragon",
			spell = "Mizuchi",
			rarity = "Covert",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(64, 242, 168),
			secondary = Color3.fromRGB(255, 222, 108),
			core = Color3.fromRGB(232, 255, 246),
			style = "jade",
			soundPack = { cast = "rbxassetid://9114446277", burst = "rbxassetid://9114446802", pitch = 1.22 },
			desc = "Luminous emerald-and-gold river dragon leaving jade mist vortexes and booming draconic cascade audio.",
			swatch = Color3.fromRGB(64, 242, 168),
		},
		{
			id = "SS_Inazuma_VoidThunder",
			name = "Amatsumikaboshi Storm",
			spell = "Inazuma",
			rarity = "Covert",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(218, 68, 255),
			secondary = Color3.fromRGB(255, 48, 92),
			core = Color3.fromRGB(255, 232, 255),
			style = "voidthunder",
			soundPack = { cast = "rbxassetid://9120386436", burst = "rbxassetid://79476956608476", pitch = 0.85 },
			desc = "Royal violet-crimson plasma lightning arcs accompanied by deep storm-drum thunderclaps.",
			swatch = Color3.fromRGB(218, 68, 255),
		},
		-- EXCEEDINGLY RARE SPECIAL ITEM (GOLD ★ MYTHIC)
		{
			id = "SS_Kagutsuchi_VoidEclipse",
			name = "★ Eclipse Supernova",
			spell = "Kagutsuchi",
			rarity = "Mythic",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(168, 52, 255),
			secondary = Color3.fromRGB(255, 212, 74),
			core = Color3.fromRGB(255, 250, 235),
			style = "eclipse",
			soundPack = { cast = "rbxassetid://136408311261279", burst = "rbxassetid://79476956608476", pitch = 0.78 },
			desc = "Exceedingly Rare. Replaces Kagutsuchi's breath with an obsidian-violet & gold eclipse beam, helical shock rings, and taiko thunder.",
			swatch = Color3.fromRGB(255, 215, 0),
		},
		{
			id = "SS_Futsunushi_Celestial",
			name = "★ Celestial Astral Blade",
			spell = "Futsunushi",
			rarity = "Mythic",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(122, 255, 224),
			secondary = Color3.fromRGB(255, 224, 96),
			core = Color3.fromRGB(255, 255, 255),
			style = "celestial",
			soundPack = { cast = "rbxassetid://136408311261279", burst = "rbxassetid://9114589313", pitch = 1.15 },
			desc = "Exceedingly Rare. Calls a prismatic white-gold & jade starlight blade from a heavens portal with celestial sword-choir impact.",
			swatch = Color3.fromRGB(255, 215, 0),
		},
		{
			id = "SS_YomiBaku_SolarNova",
			name = "★ Amaterasu Nova",
			spell = "YomiBaku",
			rarity = "Mythic",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(255, 214, 72),
			secondary = Color3.fromRGB(255, 108, 34),
			core = Color3.fromRGB(255, 255, 240),
			style = "solarnova",
			soundPack = { cast = "rbxassetid://186311262", burst = "rbxassetid://9114589313", pitch = 1.05 },
			desc = "Exceedingly Rare. Turns YomiBaku into a blinding golden solar collapse with triple celestial shockwaves and divine taiko detonation.",
			swatch = Color3.fromRGB(255, 215, 0),
		},
		{
			id = "SS_Shikigami_AstralCrow",
			name = "★ Astral Karasu",
			spell = "Shikigami",
			rarity = "Mythic",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(255, 218, 92),
			secondary = Color3.fromRGB(168, 86, 255),
			core = Color3.fromRGB(255, 252, 236),
			style = "astralcrow",
			soundPack = { cast = "rbxassetid://131598496122789", burst = "rbxassetid://186311262", pitch = 1.38 },
			desc = "Exceedingly Rare Forbidden Skin. Summons a gilded starlight spirit crow radiating cosmic feathers, violet-gold siphon arcs, and sacred shrine bells.",
			swatch = Color3.fromRGB(255, 215, 0),
		},
		{
			id = "SS_Amaterasu_BlackSun",
			name = "Obsidian Eclipse Sun",
			spell = "Amaterasu",
			rarity = "Covert",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(255, 92, 42),
			secondary = Color3.fromRGB(162, 42, 235),
			core = Color3.fromRGB(255, 238, 195),
			style = "eclipse",
			soundPack = { cast = "rbxassetid://136408311261279", burst = "rbxassetid://79476956608476", pitch = 0.82 },
			desc = "Corrupts Amaterasu's golden sun into a burning crimson-violet Black Sun halo with scorching eclipse beams.",
			swatch = Color3.fromRGB(255, 92, 42),
		},
		{
			id = "SS_Tsukuyomi_SilverMoon",
			name = "Astral Ivory Moon",
			spell = "Tsukuyomi",
			rarity = "Covert",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(158, 224, 255),
			secondary = Color3.fromRGB(235, 245, 255),
			core = Color3.fromRGB(255, 255, 255),
			style = "moonlight",
			soundPack = { cast = "rbxassetid://186311262", burst = "rbxassetid://9120972444", pitch = 1.25 },
			desc = "Transforms Tsukuyomi's Blood-Moon Domain into a frost-silver Astral Moon Sanctuary with prismatic ice-white crescent slashes.",
			swatch = Color3.fromRGB(158, 224, 255),
		},
	},
	-- GACHA-LOCKED STRONG & FORBIDDEN SPELL UNLOCKS (Unboxed exclusively in Onmyo Grimoire Case!)
	SpellUnlocks = {
		{
			id = "SPELL_Mizuchi",
			name = "MIZUCHI · RIVER DRAGON",
			spell = "Mizuchi",
			rarity = "Covert",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(58, 224, 215),
			secondary = Color3.fromRGB(28, 128, 210),
			core = Color3.fromRGB(235, 255, 255),
			soundPack = { cast = "rbxassetid://9114446277", burst = "rbxassetid://9114589313", pitch = 1.05 },
			desc = "STRONG SPELL UNLOCK. Permanently unseals Mizuchi with cinematic tidal kata & surging dragon wave. Duplicates grant +1 Spell Level & Yen!",
			swatch = Color3.fromRGB(58, 224, 215),
		},
		{
			id = "SPELL_Futsunushi",
			name = "FUTSUNUSHI · SKY ODACHI",
			spell = "Futsunushi",
			rarity = "Covert",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(255, 218, 118),
			secondary = Color3.fromRGB(165, 218, 255),
			core = Color3.fromRGB(255, 255, 255),
			soundPack = { cast = "rbxassetid://136408311261279", burst = "rbxassetid://9114589313", pitch = 1.0 },
			desc = "STRONG SPELL UNLOCK. Permanently unseals Futsunushi with heaven-portal cinematic descent & colossal Odachi cleave. Duplicates grant +1 Spell Level & Yen!",
			swatch = Color3.fromRGB(255, 218, 118),
		},
		{
			id = "SPELL_YomiBaku",
			name = "★ YOMI-BAKU · GRAVITY COLLAPSE",
			spell = "YomiBaku",
			rarity = "Mythic",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(196, 62, 255),
			secondary = Color3.fromRGB(255, 48, 92),
			core = Color3.fromRGB(255, 232, 255),
			soundPack = { cast = "rbxassetid://186311262", burst = "rbxassetid://9114589313", pitch = 0.72 },
			desc = "★ 0.5% FORBIDDEN SPELL UNLOCK. Permanently unseals Yomi-Baku with levitating seal animation, gravity singularity pull & triple-ring implosion!",
			swatch = Color3.fromRGB(255, 215, 0),
		},
		{
			id = "SPELL_Shikigami",
			name = "★ SHIKIGAMI · BLOOD FLOCK",
			spell = "Shikigami",
			rarity = "Mythic",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(245, 56, 98),
			secondary = Color3.fromRGB(255, 206, 92),
			core = Color3.fromRGB(255, 240, 244),
			soundPack = { cast = "rbxassetid://9120972323", burst = "rbxassetid://131598496122789", pitch = 1.32 },
			desc = "★ 0.5% FORBIDDEN SPELL UNLOCK. Permanently unseals Shikigami with crimson feather-burst summon & 3 diving vitality-siphon origami crows!",
			swatch = Color3.fromRGB(255, 215, 0),
		},
		{
			id = "SPELL_Amaterasu",
			name = "★ AMATERASU · SOLAR JUDGMENT",
			spell = "Amaterasu",
			rarity = "Mythic",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(255, 216, 72),
			secondary = Color3.fromRGB(255, 118, 32),
			core = Color3.fromRGB(255, 255, 240),
			soundPack = { cast = "rbxassetid://136408311261279", burst = "rbxassetid://79476956608476", pitch = 1.15 },
			desc = "★ 0.5% FORBIDDEN SPELL UNLOCK. Permanently unseals Amaterasu with skyward levitation, Solar Eclipse Halo & heaven-splitting Sunfire Pillar!",
			swatch = Color3.fromRGB(255, 215, 0),
		},
		{
			id = "SPELL_Tsukuyomi",
			name = "★ TSUKUYOMI · BLOOD-MOON DOMAIN",
			spell = "Tsukuyomi",
			rarity = "Mythic",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(238, 42, 102),
			secondary = Color3.fromRGB(108, 44, 215),
			core = Color3.fromRGB(255, 218, 232),
			soundPack = { cast = "rbxassetid://186311262", burst = "rbxassetid://9120972444", pitch = 0.85 },
			desc = "★ 0.5% FORBIDDEN SPELL UNLOCK. Permanently unseals Tsukuyomi with Blood-Moon Domain Expansion, enemy time-freeze & five crescent slashes!",
			swatch = Color3.fromRGB(255, 215, 0),
		},
		-- yokai and sacred beasts (Dec 22 2026): Modules.SpellData, ServerScriptService.SpellYokai, Modules.SpellYokaiFx
		{
			id = "SPELL_Tengu",
			name = "TENGU · FEATHER FAN",
			spell = "Tengu",
			rarity = "Covert",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(164, 190, 120),
			secondary = Color3.fromRGB(150, 58, 44),
			core = Color3.fromRGB(244, 246, 226),
			soundPack = { cast = "rbxassetid://9120710054", burst = "rbxassetid://9120718294", pitch = 0.8 },
			desc = "COVERT SPELL UNLOCK. Permanently unseals Tengu: the mountain goblin's fan throws the whole street down and carries fire with the wind.",
			swatch = Color3.fromRGB(235, 75, 75),
		},
		{
			id = "SPELL_Bonsho",
			name = "BONSHO · TEMPLE BELL",
			spell = "Bonsho",
			rarity = "Covert",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(206, 172, 108),
			secondary = Color3.fromRGB(96, 122, 104),
			core = Color3.fromRGB(255, 244, 216),
			soundPack = { cast = "rbxassetid://9114630556", burst = "rbxassetid://9118633662", pitch = 0.6 },
			desc = "COVERT SPELL UNLOCK. Permanently unseals Bonsho: a temple bell falls on the strongest one and every toll is a shockwave.",
			swatch = Color3.fromRGB(235, 75, 75),
		},
		{
			id = "SPELL_Tsuchigumo",
			name = "★ TSUCHIGUMO · EARTH SPIDER",
			spell = "Tsuchigumo",
			rarity = "Mythic",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(176, 140, 104),
			secondary = Color3.fromRGB(206, 202, 190),
			core = Color3.fromRGB(250, 244, 230),
			soundPack = { cast = "rbxassetid://9118690959", burst = "rbxassetid://9118633662", pitch = 0.9 },
			desc = "★ 0.5% MYTHIC SPELL UNLOCK. Permanently unseals Tsuchigumo: the earth spider digs out of the street, wraps the crowd in silk and stabs what it caught.",
			swatch = Color3.fromRGB(255, 215, 0),
		},
		{
			id = "SPELL_Suzaku",
			name = "★ SUZAKU · VERMILION BIRD",
			spell = "Suzaku",
			rarity = "Mythic",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(255, 96, 44),
			secondary = Color3.fromRGB(255, 186, 92),
			core = Color3.fromRGB(255, 240, 214),
			soundPack = { cast = "rbxassetid://9117889959", burst = "rbxassetid://9114554567", pitch = 1.2 },
			desc = "★ 0.5% MYTHIC SPELL UNLOCK. Permanently unseals Suzaku: a phoenix mends you, burns a lane down the street and dives on the thickest crowd.",
			swatch = Color3.fromRGB(255, 215, 0),
		},
		{
			id = "SPELL_Kuchisake",
			name = "★ KUCHISAKE · SLIT-MOUTHED WOMAN",
			spell = "Kuchisake",
			rarity = "Mythic",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(198, 44, 58),
			secondary = Color3.fromRGB(60, 24, 30),
			core = Color3.fromRGB(244, 230, 226),
			soundPack = { cast = "rbxassetid://9118830451", burst = "rbxassetid://9120972321", pitch = 0.7 },
			desc = "★ 0.5% MYTHIC SPELL UNLOCK. Permanently unseals Kuchisake: the lights go out and her shears close on one anomaly after another.",
			swatch = Color3.fromRGB(255, 215, 0),
		},
		-- ??? (Dec 22 2026): Modules.SpellData, ServerScriptService.SpellUnknown, Modules.SpellUnknownFx
		{
			id = "SPELL_Hyakki",
			name = "??? HYAKKI · NIGHT PARADE",
			spell = "Hyakki",
			rarity = "Unknown",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(214, 52, 62),
			secondary = Color3.fromRGB(112, 40, 128),
			core = Color3.fromRGB(255, 226, 220),
			soundPack = { cast = "rbxassetid://9125484526", burst = "rbxassetid://9114554567", pitch = 0.9 },
			desc = "??? 0.5% SPELL UNLOCK. Permanently unseals Hyakki: plant the Night Parade's standard and the anomalies around it fight for you.",
			swatch = Color3.fromRGB(236, 240, 255),
		},
		{
			id = "SPELL_Katashiro",
			name = "??? KATASHIRO · PAPER ARMY",
			spell = "Katashiro",
			rarity = "Unknown",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(176, 200, 118),
			secondary = Color3.fromRGB(196, 186, 150),
			core = Color3.fromRGB(255, 250, 232),
			soundPack = { cast = "rbxassetid://9120826936", burst = "rbxassetid://9120718294", pitch = 1.2 },
			desc = "??? 0.5% SPELL UNLOCK. Permanently unseals Katashiro: a squad of ofuda spearmen that marches with you and draws the dead onto itself.",
			swatch = Color3.fromRGB(236, 240, 255),
		},
		{
			id = "SPELL_Gashadokuro",
			name = "??? GASHADOKURO · STARVING GIANT",
			spell = "Gashadokuro",
			rarity = "Unknown",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(214, 190, 150),
			secondary = Color3.fromRGB(142, 112, 78),
			core = Color3.fromRGB(255, 246, 226),
			soundPack = { cast = "rbxassetid://9118690959", burst = "rbxassetid://9118633662", pitch = 0.75 },
			desc = "??? 0.5% SPELL UNLOCK. Permanently unseals Gashadokuro: the giant skeleton climbs out of the ground, breaks the street with its fists and crushes the strongest.",
			swatch = Color3.fromRGB(236, 240, 255),
		},
		{
			id = "SPELL_Oboroguruma",
			name = "??? OBOROGURUMA · DEMON CART",
			spell = "Oboroguruma",
			rarity = "Unknown",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(255, 132, 62),
			secondary = Color3.fromRGB(176, 48, 28),
			core = Color3.fromRGB(255, 232, 200),
			soundPack = { cast = "rbxassetid://9042321568", burst = "rbxassetid://9114428740", pitch = 0.85 },
			desc = "??? 0.5% SPELL UNLOCK. Permanently unseals Oboroguruma: a demon-faced ox-cart on burning wheels runs over everything in the road.",
			swatch = Color3.fromRGB(236, 240, 255),
		},
		{
			id = "SPELL_Susanoo",
			name = "??? SUSANOO · WALKING TYPHOON",
			spell = "Susanoo",
			rarity = "Unknown",
			caseOnly = true,
			price = 0,
			primary = Color3.fromRGB(116, 180, 222),
			secondary = Color3.fromRGB(64, 96, 128),
			core = Color3.fromRGB(240, 250, 255),
			soundPack = { cast = "rbxassetid://9120710054", burst = "rbxassetid://9116326720", pitch = 0.7 },
			desc = "??? 0.5% SPELL UNLOCK. Permanently unseals Susanoo: a typhoon with the sword Kusanagi in its eye drags anomalies in, soaks them and calls down the sky.",
			swatch = Color3.fromRGB(236, 240, 255),
		},
	},
	FlashlightLenses = {
		{
			id = "White",
			name = "Standard Halogen",
			price = 0,
			desc = "Warm white issue tactical beam.",
			swatch = Color3.fromRGB(255, 244, 224),
			color = Color3.fromRGB(255, 244, 224),
		},
		{
			id = "Tungsten",
			name = "Amber Tungsten",
			price = 800,
			desc = "Cuts cleanly through heavy Yomikawa rain and fog.",
			swatch = Color3.fromRGB(255, 196, 118),
			color = Color3.fromRGB(255, 196, 118),
		},
		{
			id = "CrimsonNV",
			name = "Tactical Crimson",
			price = 2500,
			desc = "Low-glare red filter for dark corridor clearing.",
			swatch = Color3.fromRGB(255, 84, 84),
			color = Color3.fromRGB(255, 84, 84),
		},
		{
			id = "JadeOnmyo",
			name = "Spectral Jade",
			price = 3500,
			desc = "Blessed emerald lens attuned to shrine fire.",
			swatch = Color3.fromRGB(115, 245, 195),
			color = Color3.fromRGB(115, 245, 195),
		},
		{
			id = "Ultraviolet",
			name = "Ultraviolet Recon",
			price = 5000,
			desc = "Cold violet-blue spectrum used by bio-containment teams.",
			swatch = Color3.fromRGB(152, 138, 255),
			color = Color3.fromRGB(152, 138, 255),
		},
	},
	SurvivorTitles = {
		{ id = "Default", name = "Rank title", price = 0, label = "", desc = "The title of your rank. It changes when you rank up.", swatch = Color3.fromRGB(200, 190, 170) },
		{ id = "SakuraOfficer", name = "Sakura Officer", price = 0, label = "SAKURA OFFICER", freeAttr = "Pass_VIP", locked = "Comes with the Sakura Officer pass.",
			desc = "The army salutes you. Comes with the Sakura Officer pass.", swatch = Color3.fromRGB(235, 186, 72) },
		{ id = "FederationMarine", name = "Federation Marine", price = 0, label = "FEDERATION MARINE", freeAttr = "Pass_Marine", locked = "Comes with the Federation Marine pass.",
			desc = "First ashore. Comes with the Federation Marine pass.", swatch = Color3.fromRGB(88, 146, 236) },
		{ id = "Comrade", name = "Comrade", price = 0, label = "COMRADE", freeAttr = "UnlockedTitle_Comrade", locked = "Reach the COMRADE ending on the Highway.",
			desc = "You put your gun down and drove on together. Reach the COMRADE ending on the Highway.", swatch = Color3.fromRGB(226, 40, 40) },
		{ id = "WardWalker", name = "Ward Walker", price = 1200, label = "WARD WALKER", desc = "You know every street in the ward.", swatch = Color3.fromRGB(172, 182, 190) },
		{ id = "ShrineGuardian", name = "Shrine Guardian", price = 3000, label = "SHRINE GUARDIAN", desc = "You keep the shrine on the hill clean and quiet.", swatch = Color3.fromRGB(126, 186, 142) },
		{ id = "DemonParrier", name = "Demon Parrier", price = 6000, label = "DEMON PARRIER", desc = "You look at the blade and do not step back.", swatch = Color3.fromRGB(176, 136, 218) },
		{ id = "ShogunSlayer", name = "Shogun Slayer", price = 10000, label = "SHOGUN SLAYER", freeAttr = "UnlockedTitle_ShogunSlayer", desc = "Free when you beat Kurogane no Oni.", swatch = Color3.fromRGB(230, 118, 62) },
		{ id = "TenguSlayer", name = "Storm Breaker", price = 12000, label = "STORM BREAKER", freeAttr = "UnlockedTitle_TenguSlayer", desc = "Free when you beat Yomi no Daitengu.", swatch = Color3.fromRGB(120, 206, 226) },
		{ id = "LastNoobian", name = "The Last Noobian", price = 25000, label = "THE LAST NOOBIAN", desc = "There is only one. Or so they say.", swatch = Color3.fromRGB(244, 238, 222) },
	},
}

Catalog.DEFAULTS = {
	WeaponSkins      = "Standard",
	SpellSkins       = "Default",
	FlashlightLenses = "White",
	SurvivorTitles   = "Default",
}

function Catalog.get(category, id)
	local list = Catalog.ITEMS[category]
	if not list then return nil end
	for _, item in ipairs(list) do
		if item.id == id then return item end
	end
	return nil
end

function Catalog.getWeapon(weaponId)
	return Catalog.WEAPONS_BY_ID[weaponId]
end

-- (Dec 19 2026) Weapon skins are real-material v3 models now (baked PBR: lacquer, engraving, Damascus, camo).
-- With SKIN_GLOW off, skins add no glowing aura, PointLight, Neon kill pillar / shock ring or tinted tracer:
-- every caller (WeaponDisplayService, WeaponJuice, RemoteWeaponPose, HitEffectClient, WeaponSkinViewport)
-- treats a nil result as the factory look. Set true to bring the old glow effects back.
Catalog.SKIN_GLOW = false

function Catalog.getWeaponFx(skinId)
	if not Catalog.SKIN_GLOW then return nil end
	if type(skinId) ~= "string" or skinId == "" or skinId == "Standard" then return nil end
	return Catalog.WEAPON_FX[skinId]
end

function Catalog.skinsForWeapon(weaponId)
	local out = { Catalog.ITEMS.WeaponSkins[1] } -- Factory Issue first
	for _, item in ipairs(Catalog.ITEMS.WeaponSkins) do
		if item.weapon == weaponId then
			table.insert(out, item)
		end
	end
	return out
end

function Catalog.skinsForSpell(spellId)
	local out = { Catalog.ITEMS.SpellSkins[1] } -- Traditional Rite first
	for _, item in ipairs(Catalog.ITEMS.SpellSkins) do
		if item.spell == spellId then
			table.insert(out, item)
		end
	end
	return out
end

function Catalog.getSpellSkin(skinId)
	if type(skinId) ~= "string" or skinId == "" or skinId == "Default" then return nil end
	return Catalog.get("SpellSkins", skinId)
end

function Catalog.resolveSpellSkin(player, spellId, overrideSkinId)
	local skinId = overrideSkinId
	if not skinId and player and spellId then
		skinId = tostring(player:GetAttribute("SpellSkin_" .. spellId) or "Default")
	end
	if not skinId or skinId == "" or skinId == "Default" then return nil end
	local sk = Catalog.get("SpellSkins", skinId)
	if sk and (sk.spell == spellId or overrideSkinId ~= nil) then
		return sk
	end
	return nil
end

-- Resolves the high-poly 3D weapon model (custom skin from HorrorGame.WeaponSkins, or base TLN_* model)
function Catalog.resolveWeaponSource(player, weaponId, fallbackModelName)
	local hg = ReplicatedStorage:FindFirstChild("HorrorGame")
	if not hg then return nil end
	if player and weaponId then
		local skinId = tostring(player:GetAttribute("WeaponSkin_" .. weaponId) or "Standard")
		if skinId ~= "" and skinId ~= "Standard" then
			local sk = Catalog.get("WeaponSkins", skinId)
			if sk and sk.weapon == weaponId and sk.model then
				local sf = hg:FindFirstChild("WeaponSkins")
				local m = sf and sf:FindFirstChild(sk.model)
				if m then return m end
			end
		end
	end
	local wm = hg:FindFirstChild("WeaponModel") or hg:FindFirstChild("WeaponModels")
	if wm and fallbackModelName then
		return wm:FindFirstChild(fallbackModelName)
	end
	return nil
end

function Catalog.flashlightColor(id)
	local item = Catalog.get("FlashlightLenses", id) or Catalog.get("FlashlightLenses", "White")
	return item and item.color or Color3.fromRGB(255, 244, 224)
end

require(script.Parent:WaitForChild("SkinSet")).cosmetics(Catalog) -- new weapons, skins and names

return Catalog

-- (real weapons 3) Dec 24 2026

-- (titles 1) Dec 24 2026: titles in the chat
