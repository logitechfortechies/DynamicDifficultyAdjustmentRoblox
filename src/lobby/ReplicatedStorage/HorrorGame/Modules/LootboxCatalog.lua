-- LootboxCatalog (shared, ReplicatedStorage.HorrorGame.Modules)
-- CS2-style Reliquary Case definitions, transparent drop odds, rarity tiers, and pity rules.
-- All items are high-poly 3D weapon skin models from CosmeticCatalog.ITEMS.WeaponSkins.

local Catalog = {}

Catalog.PITY_LIMIT = 20
Catalog.REEL_COUNT = 58
Catalog.WIN_INDEX  = 46

Catalog.RARITIES = {
	MilSpec    = { id = "MilSpec",    name = "MIL-SPEC",           short = "MIL-SPEC",   order = 1, color = Color3.fromRGB(75, 105, 255),  bg = Color3.fromRGB(20, 28, 56), dupeYen = 800 },
	Restricted = { id = "Restricted", name = "RESTRICTED",         short = "RESTRICTED", order = 2, color = Color3.fromRGB(136, 71, 255),  bg = Color3.fromRGB(34, 20, 58), dupeYen = 1800 },
	Classified = { id = "Classified", name = "CLASSIFIED",         short = "CLASSIFIED", order = 3, color = Color3.fromRGB(211, 44, 230),  bg = Color3.fromRGB(50, 18, 54), dupeYen = 3800 },
	Covert     = { id = "Covert",     name = "COVERT",             short = "COVERT",     order = 4, color = Color3.fromRGB(235, 75, 75),   bg = Color3.fromRGB(58, 20, 22), dupeYen = 8000 },
	Mythic     = { id = "Mythic",     name = "EXCEEDINGLY RARE ★", short = "★ MYTHIC ★", order = 5, color = Color3.fromRGB(255, 215, 0),   bg = Color3.fromRGB(60, 48, 14), dupeYen = 16000 },
}

Catalog.RARITY_ORDER = { "MilSpec", "Restricted", "Classified", "Covert", "Mythic" }

Catalog.CASES = {
	{
		id = "ShimokawaCase",
		name = "SHIMOKAWA RELIQUARY",
		jp = "下川遺物箱",
		price = 2500,
		accent = Color3.fromRGB(218, 165, 76),
		tag = "COLLECTION 01 · 14 HIGH-POLY SKINS",
		desc = "Sealed wooden reliquary recovered from Shimokawa Ward. Contains 14 bespoke high-poly firearm finishes — including 2 Exceedingly Rare ★ Mythic models.",
		odds = {
			{ rarity = "MilSpec",    weight = 54.0 },
			{ rarity = "Restricted", weight = 27.0 },
			{ rarity = "Classified", weight = 13.0 },
			{ rarity = "Covert",     weight = 4.5  },
			{ rarity = "Mythic",     weight = 1.5  },
		},
		pool = {
			MilSpec    = { "WS_Marakov_NightOps", "WS_SMG_Hazard", "WS_Judge_SakuraBrass", "WS_Rifle_CedarStalker" },
			Restricted = { "WS_USP_Printstream", "WS_Shotgun_Damascus", "WS_M4_KitsuneAzure" },
			Classified = { "WS_Magnum_Raijin", "WS_SMG_YomiCrimson", "WS_Rifle_HisameFrost" },
			Covert     = { "WS_Shotgun_Kagutsuchi", "WS_M4_OniShogun" },
			Mythic     = { "WS_Magnum_Amaterasu", "WS_M4_Futsunushi" },
		},
	},
	{
		id = "OnmyoCase",
		name = "CURSED ONMYO CASE",
		jp = "陰陽呪箱",
		price = 6000,
		accent = Color3.fromRGB(211, 44, 230),
		tag = "HIGH-TIER · GUARANTEED RESTRICTED+",
		desc = "Shrine-sealed high-roller reliquary. Zero Mil-Spec drops — tripled Covert & ★ Mythic drop rates for elite survivors.",
		odds = {
			{ rarity = "Restricted", weight = 52.0 },
			{ rarity = "Classified", weight = 31.0 },
			{ rarity = "Covert",     weight = 12.5 },
			{ rarity = "Mythic",     weight = 4.5  },
		},
		pool = {
			Restricted = { "WS_USP_Printstream", "WS_Shotgun_Damascus", "WS_M4_KitsuneAzure" },
			Classified = { "WS_Magnum_Raijin", "WS_SMG_YomiCrimson", "WS_Rifle_HisameFrost" },
			Covert     = { "WS_Shotgun_Kagutsuchi", "WS_M4_OniShogun" },
			Mythic     = { "WS_Magnum_Amaterasu", "WS_M4_Futsunushi" },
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

function Catalog.allItemsInCase(caseDef)
	local out = {}
	for _, rKey in ipairs(Catalog.RARITY_ORDER) do
		local list = caseDef.pool[rKey]
		if list then
			for _, skinId in ipairs(list) do
				table.insert(out, { skinId = skinId, rarity = rKey })
			end
		end
	end
	return out
end

return Catalog
