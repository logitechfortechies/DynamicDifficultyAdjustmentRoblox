-- WardInfo (shared, public)
--
-- Public numbers for the ward's economy and puzzles, read by both the server
-- (WardSecretsService) and the client UIs. Nothing secret lives here: safe
-- codes and file texts are in ServerStorage.WardSecretsData.
--
-- Yen is earned by killing the infected, cracking safes and extracting, and
-- spent at the vending machine in the Sanctuary. Prices are checked again on
-- the server, so changing this table on a client does nothing.

local WardInfo = {}

WardInfo.Currency = { symbol = "\u{00A5}", name = "YEN" }
WardInfo.StartingYen = 500
WardInfo.MaxYen = 9999999

-- yen per kill, by EnemyConfig type (the zombie's Type value)
WardInfo.KillReward = { Ganado = 12, GanadoSprint = 18, Tank = 90, Horde = 8, default = 12,
	Soldier = 20, Screamer = 16, Crawler = 14, Spitter = 22, Yomigaeri = 35 }
WardInfo.ExtractBonus = 300

WardInfo.DialNumbers = 40 -- safe dials run 0..39

WardInfo.Shop = {
	title = "SUPPLY VENDING MACHINE",
	range = 12, -- studs from the machine
	items = {
		{ key = "ammo9",    id = "Ammo9mm",        qty = 15, price = 150 },
		{ key = "shells",   id = "AmmoShotgun",    qty = 6,  price = 240 },
		{ key = "rifle",    id = "AmmoRifle",      qty = 20, price = 300 },
		{ key = "magnum",   id = "Ammo44",         qty = 3,  price = 420 },
		{ key = "ammo50",   id = "Ammo50",         qty = 5,  price = 950 }, -- the big guns
		{ key = "round84",  id = "Round84",        qty = 1,  price = 1300 },
		{ key = "rocket7",  id = "RocketPG7",      qty = 1,  price = 1300 },
		{ key = "ammo308",  id = "Ammo308",        qty = 5,  price = 380 },
		{ key = "powder",   id = "GunPowder",      qty = 2,  price = 120 },
		{ key = "scrap",    id = "Scrap",          qty = 2,  price = 90 },
		{ key = "herb",     id = "GreenHerb",      qty = 1,  price = 180 },
		{ key = "injector", id = "HealthInjector", qty = 1,  price = 520 },
		{ key = "crowbar",  id = "Crowbar",        qty = 1,  price = 250 },
		{ key = "knife",    id = "CombatKnife",    qty = 1,  price = 300 },
		{ key = "kanabo",   id = "Kanabo",         qty = 1,  price = 3200 },
		{ key = "shovel",   id = "Shovel",         qty = 1,  price = 450 }, -- (real weapons)
		{ key = "axe",      id = "FireAxe",        qty = 1,  price = 650 },
		{ key = "usp",      id = "USP",            qty = 1,  price = 1200 },
		{ key = "uzi",      id = "SMG",            qty = 1,  price = 1900 },
		{ key = "shotgun",  id = "Shotgun",        qty = 1,  price = 2200 },
		{ key = "judge",    id = "Judge",          qty = 1,  price = 2600 },
		{ key = "m4",       id = "M4",             qty = 1,  price = 3200 },
		{ key = "m95",      id = "M95",            qty = 1,  price = 14800 },
		{ key = "gustaf",   id = "Gustaf",         qty = 1,  price = 17500 },
		{ key = "rpg7",     id = "RPG7",           qty = 1,  price = 17500 },
		{ key = "type20",   id = "Type20",         qty = 1,  price = 3400 },
		{ key = "stv215",   id = "STV215",         qty = 1,  price = 3700 },
		{ key = "qbz191",   id = "QBZ191",         qty = 1,  price = 3800 },
		{ key = "pp19",     id = "PP19",           qty = 1,  price = 2300 },
		{ key = "svd",      id = "SVD",            qty = 1,  price = 4600 },
		{ key = "m249",     id = "M249",           qty = 1,  price = 7200 },
		{ key = "pkp",      id = "PKP",            qty = 1,  price = 7800 },
		{ key = "ak12",     id = "AK12",           qty = 1,  price = 3900 },
		{ key = "hunting",  id = "HuntingRifle",   qty = 1,  price = 3600 },
		{ key = "revolver", id = "Magnum44",       qty = 1,  price = 4200 },
	},
}
WardInfo.ShopByKey = {}
for _, e in ipairs(WardInfo.Shop.items) do WardInfo.ShopByKey[e.key] = e end

-- Ofuda (お札): talismans the Sanctuary's shrine purifies out of Tainted
-- Specimens (drawn from bodies in the ward by HarvestService; you have to
-- extract with them). Permanent: saved with your progress (WardSecretsService)
-- and published as the player attribute Ofuda_<key> = level, which the scripts
-- they affect read. levels[n] is the offering for level n.
WardInfo.Shrine = { title = "SHRINE OF PURIFICATION", range = 12 }
WardInfo.VigorPerLevel = 15
WardInfo.Ofuda = {
	{ key = "Vigor", name = "Ofuda of Vigor", kanji = "\u{547D}", effect = "+15 max health",
	  blurb = "Life, written in a dead priest's hand. Each level adds 15 to your maximum health.",
	  levels = { { specimens = 1, yen = 1500 }, { specimens = 2, yen = 3500 }, { specimens = 3, yen = 6000 } } },
	{ key = "Plenty", name = "Ofuda of Plenty", kanji = "\u{8C4A}", effect = "+25% Kegare from every body",
	  blurb = "Abundance. Each level draws a quarter more Kegare out of every body you harvest.",
	  levels = { { specimens = 1, yen = 1000 }, { specimens = 2, yen = 3000 } } },
	{ key = "Silence", name = "Ofuda of Silence", kanji = "\u{9759}", effect = "Harvesting 30% quieter",
	  blurb = "Stillness. Each level makes harvesting a body 30% quieter, so fewer of them come to look.",
	  levels = { { specimens = 1, yen = 1200 }, { specimens = 2, yen = 3200 } } },
}
WardInfo.OfudaByKey = {}
for _, o in ipairs(WardInfo.Ofuda) do WardInfo.OfudaByKey[o.key] = o end

function WardInfo.formatYen(n)
	local s = tostring(math.floor(tonumber(n) or 0))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then out = out:sub(2) end
	return out
end

return WardInfo

-- (real weapons 5) Dec 24 2026

-- (rifles 1) Dec 25 2026

-- (guns 2) Dec 25 2026

-- (guns 5) Jan 2 2027
