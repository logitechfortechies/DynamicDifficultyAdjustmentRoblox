-- LootboxCatalog (shared, ReplicatedStorage.HorrorGame.Modules)
-- CS2-style Reliquary Case definitions: Weapon Skins (¥25k / ¥65k) & Onmyo Spell VFX/SFX Skins (¥50k).

local Catalog = {}

Catalog.PITY_LIMIT        = 20
Catalog.COVERT_PITY_LIMIT = 20
Catalog.MYTHIC_PITY_LIMIT = 60
Catalog.REEL_COUNT        = 58
Catalog.WIN_INDEX         = 46

Catalog.RARITIES = {
	MilSpec    = { id = "MilSpec",    name = "MIL-SPEC",           short = "MIL-SPEC",   order = 1, color = Color3.fromRGB(145, 185, 204),  bg = Color3.fromRGB(20, 28, 56), dupeYen = 8000 },
	Restricted = { id = "Restricted", name = "RESTRICTED",         short = "RESTRICTED", order = 2, color = Color3.fromRGB(172, 109, 128),  bg = Color3.fromRGB(34, 20, 58), dupeYen = 16000 },
	Classified = { id = "Classified", name = "CLASSIFIED",         short = "CLASSIFIED", order = 3, color = Color3.fromRGB(172, 109, 128),  bg = Color3.fromRGB(50, 18, 54), dupeYen = 28000 },
	Covert     = { id = "Covert",     name = "COVERT",             short = "COVERT",     order = 4, color = Color3.fromRGB(202, 63, 55),   bg = Color3.fromRGB(58, 20, 22), dupeYen = 48000 },
	Mythic     = { id = "Mythic",     name = "EXCEEDINGLY RARE ★", short = "★ MYTHIC ★", order = 5, color = Color3.fromRGB(216, 182, 122),   bg = Color3.fromRGB(60, 48, 14), dupeYen = 90000 },
	-- (Dec 19 2026) ??? tier above Mythic: 0.5% in the weapon cases (Tenku M4, Hanafubuki shotgun)
	Unknown    = { id = "Unknown",    name = "???",                short = "???",        order = 6, color = Color3.fromRGB(236, 240, 255), bg = Color3.fromRGB(34, 36, 50), dupeYen = 150000 },
	-- (Dec 23 2026) the owner's weapons and their skins: never in a case (not in RARITY_ORDER)
	Admin      = { id = "Admin",      name = "ADMIN",              short = "ADMIN",      order = 9, color = Color3.fromRGB(202, 63, 55),   bg = Color3.fromRGB(44, 16, 14), dupeYen = 0 },
}

Catalog.RARITY_ORDER = { "MilSpec", "Restricted", "Classified", "Covert", "Mythic", "Unknown" }

Catalog.CASES = {
	{
		id = "ShimokawaCase",
		line = "Any gun or blade",
		category = "WeaponSkins",
		pityTrack = "Weapon",
		name = "YOMIKAWA RELIQUARY",
		jp = "夜見川遺物箱",
		price = 25000,
		accent = Color3.fromRGB(216, 182, 122),
		tag = "WEAPONS · 19 HIGH-POLY SKINS",
		desc = "Sealed weapon reliquary: 19 high-poly skins for firearms and melee — 2 ★ Mythic and 2 ??? at 0.5%.",
		odds = {
			{ rarity = "MilSpec",    weight = 55.5 },
			{ rarity = "Restricted", weight = 27.0 },
			{ rarity = "Classified", weight = 12.5 },
			{ rarity = "Covert",     weight = 4.0  },
			{ rarity = "Mythic",     weight = 0.5  },
			{ rarity = "Unknown",    weight = 0.5  },
		},
		pool = {
			MilSpec    = { "WS_Marakov_NightOps", "WS_SMG_Hazard", "WS_Judge_SakuraBrass", "WS_Rifle_CedarStalker", "WS_Axe_FireBrigade", "WS_Crowbar_Wrecker" },
			Restricted = { "WS_USP_Printstream", "WS_Shotgun_Damascus", "WS_M4_KitsuneAzure", "WS_Knife_Bowie" },
			Classified = { "WS_Magnum_Raijin", "WS_SMG_YomiCrimson", "WS_Rifle_HisameFrost" },
			Covert     = { "WS_Shotgun_Kagutsuchi", "WS_M4_OniShogun" },
			Mythic     = { "WS_Magnum_Amaterasu", "WS_M4_Futsunushi" },
			Unknown    = { "WS_M4_Tenku", "WS_Shotgun_Hanafubuki" },
		},
	},
	{
		id = "GrimoireCase",
		line = "Spells and looks for spells",
		category = "SpellSkins",
		pityTrack = "Spell",
		name = "ONMYO GRIMOIRE CASE",
		jp = "陰陽霊装箱",
		price = 50000,
		accent = Color3.fromRGB(145, 185, 204),
		tag = "FORBIDDEN SPELLS · 0.5% MYTHIC · 0.5% ???",
		desc = "Unbox 19 Spell VFX/SFX Skins, 4 Covert Strong Spells (Mizuchi, Futsunushi, Tengu, Bonsho), 7 ★ Mythic Spells at 0.5% (YomiBaku, Shikigami, Amaterasu, Tsukuyomi, Tsuchigumo, Suzaku, Kuchisake) & 5 ??? Spells at 0.5%.",
		odds = {
			{ rarity = "MilSpec",    weight = 47.5 },
			{ rarity = "Restricted", weight = 29.0 },
			{ rarity = "Classified", weight = 17.0 },
			{ rarity = "Covert",     weight = 5.5  },
			{ rarity = "Mythic",     weight = 0.5  },
			{ rarity = "Unknown",    weight = 0.5  }, -- (Dec 22) the five ??? spells
		},
		pool = {
			MilSpec    = { "SS_Kiri_BloodMist", "SS_Yaiba_NeonForge", "SS_Ishigaki_Obsidian", "SS_Kodama_AutumnGold" },
			Restricted = { "SS_Kitsunebi_Soulfire", "SS_Ibara_BloodBriar", "SS_Hisame_BloodMoon" },
			Classified = { "SS_Onibi_Sakura", "SS_Suikyo_Moonlight", "SS_Kanashibari_Hellfire", "SS_Kekkai_Imperial", "SS_Mizuchi_JadeDragon", "SS_Inazuma_VoidThunder" },
			Covert     = { "SPELL_Mizuchi", "SPELL_Futsunushi", "SPELL_Tengu", "SPELL_Bonsho", "SS_Kagutsuchi_VoidEclipse", "SS_Futsunushi_Celestial", "SS_YomiBaku_SolarNova", "SS_Shikigami_AstralCrow", "SS_Amaterasu_BlackSun", "SS_Tsukuyomi_SilverMoon" },
			Mythic     = { "SPELL_YomiBaku", "SPELL_Shikigami", "SPELL_Amaterasu", "SPELL_Tsukuyomi", "SPELL_Tsuchigumo", "SPELL_Suzaku", "SPELL_Kuchisake" },
			Unknown    = { "SPELL_Hyakki", "SPELL_Katashiro", "SPELL_Gashadokuro", "SPELL_Oboroguruma", "SPELL_Susanoo" },
		},
	},
	{
		id = "OnmyoCase",
		line = "No common ones",
		category = "WeaponSkins",
		pityTrack = "Weapon",
		name = "CURSED ONMYO CASE",
		jp = "陰陽呪箱",
		price = 65000,
		accent = Color3.fromRGB(172, 109, 128),
		tag = "ELITE WEAPONS · RESTRICTED+",
		desc = "High-roller weapon reliquary. Zero Mil-Spec drops — tripled Covert & ★ Mythic rates, ??? at 0.5%.",
		odds = {
			{ rarity = "Restricted", weight = 54.0 },
			{ rarity = "Classified", weight = 31.5 },
			{ rarity = "Covert",     weight = 12.5 },
			{ rarity = "Mythic",     weight = 1.5  },
			{ rarity = "Unknown",    weight = 0.5  },
		},
		pool = {
			Restricted = { "WS_USP_Printstream", "WS_Shotgun_Damascus", "WS_M4_KitsuneAzure", "WS_Knife_Bowie" },
			Classified = { "WS_Magnum_Raijin", "WS_SMG_YomiCrimson", "WS_Rifle_HisameFrost" },
			Covert     = { "WS_Shotgun_Kagutsuchi", "WS_M4_OniShogun" },
			Mythic     = { "WS_Magnum_Amaterasu", "WS_M4_Futsunushi" },
			Unknown    = { "WS_M4_Tenku", "WS_Shotgun_Hanafubuki" },
		},
	},
}

Catalog.BY_ID = {}
for _, c in ipairs(Catalog.CASES) do
	Catalog.BY_ID[c.id] = c
end

function Catalog.getCase(id)
	return Catalog.BY_ID[id]
end

function Catalog.getRarity(id)
	return Catalog.RARITIES[id] or Catalog.RARITIES.MilSpec
end

function Catalog.salvageValue(rarityId)
	local rm = Catalog.getRarity(rarityId)
	return rm and rm.dupeYen or 8000
end

function Catalog.resolveCategory(skinId, fallbackCat)
	if type(skinId) == "string" then
		if skinId:sub(1, 6) == "SPELL_" then return "SpellUnlocks" end
		if skinId:sub(1, 3) == "SS_" then return "SpellSkins" end
		if skinId:sub(1, 3) == "WS_" then return "WeaponSkins" end
	end
	return fallbackCat or "WeaponSkins"
end

function Catalog.allItemsInCase(caseDef)
	local out = {}
	local cat = caseDef.category or "WeaponSkins"
	for _, rKey in ipairs(Catalog.RARITY_ORDER) do
		local list = caseDef.pool[rKey]
		if list then
			for _, skinId in ipairs(list) do
				table.insert(out, { skinId = skinId, rarity = rKey, category = Catalog.resolveCategory(skinId, cat) })
			end
		end
	end
	return out
end

require(script.Parent:WaitForChild("SkinSet")).cases(Catalog) -- folklore ranks, new skins in the pools

return Catalog

-- (real weapons 3) Dec 24 2026

-- (colours 1) Dec 24 2026: pigments, not neon
