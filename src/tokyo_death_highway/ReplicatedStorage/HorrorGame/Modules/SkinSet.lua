-- SkinSet (shared module, Dec 24 2026): the new weapon skins, the folklore ranks and the words around them, in one place.
-- CosmeticCatalog runs cosmetics(Catalog) and LootboxCatalog runs cases(Catalog) over their own tables, SpellData reads
-- tiers(). Ids never change (saves, drop tables and trades use them): MilSpec is Kodama, Unknown is Ryujin.
local S = {}
local X = require(script.Parent:WaitForChild("Exclusives")) -- SPELLS: the admins' own
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

-- ranks, common to rarest: spirits of Japanese folklore, in the colours of old pigments
S.RANK = {
	MilSpec    = { name = "KODAMA", jp = "木霊", line = "Tree spirit",    color = rgb(150, 156, 138), bg = rgb(29, 30, 27) },
	Restricted = { name = "KAPPA",  jp = "河童", line = "River imp",      color = rgb(96, 146, 120),  bg = rgb(20, 30, 26) },
	Classified = { name = "KITSUNE", jp = "狐",  line = "Fox spirit",     color = rgb(200, 122, 62),  bg = rgb(38, 26, 17) },
	Covert     = { name = "TENGU",  jp = "天狗", line = "Mountain goblin", color = rgb(178, 58, 46),   bg = rgb(37, 18, 16) },
	Mythic     = { name = "ONI",    jp = "鬼",   line = "Demon",          color = rgb(134, 98, 158),  bg = rgb(30, 22, 36) },
	Unknown    = { name = "RYŪJIN", jp = "龍神", line = "Dragon god",     color = rgb(214, 178, 104), bg = rgb(40, 33, 20) },
}
S.ORDER = { "MilSpec", "Restricted", "Classified", "Covert", "Mythic", "Unknown" }

-- id, name, weapon, rank, line, swatch
S.NEW = {
	{ "WS_AK12M_Takemikazuchi", "Takemikazuchi", "AK12M", "Admin", "The god of thunder and swords. Violet lacquer struck with silver, folded black steel.", { 96, 58, 168 } },
	{ "WS_AK12_Morozko", "Morozko", "AK12", "Classified", "Father Frost: ice grown over pale steel, snow on the stock.", { 150, 186, 208 } },
	{ "WS_AK12_ZharPtitsa", "Zhar-Ptitsa", "AK12", "Covert", "The firebird. Ember-red feathers edged in gold, black lacquer.", { 176, 48, 24 } },
	{ "WS_QBZ191_Nian", "Nian", "QBZ191", "Classified", "The beast that comes at new year: red lacquer, gold clouds, soot.", { 168, 30, 22 } },
	{ "WS_QBZ191_Qinglong", "Qinglong", "QBZ191", "Covert", "The azure dragon. Blue-green scales edged in bronze.", { 24, 132, 138 } },
	{ "WS_SIG552_Susanoo", "Susanoo", "SIG552", "Admin", "The god of storms. Waves cut into white steel, sea foam over black, light-blue metal.", { 150, 190, 214 } },
	{ "WS_M16_Amaterasu", "Amaterasu", "M16", "Admin", "The goddess of the sun. Flames in orange lacquer, deep blue steel, gold.", { 214, 116, 36 } },
	{ "WS_VSS_Tsukuyomi", "Tsukuyomi", "VSS", "Admin", "The god of the moon. Night-blue steel, black lacquer mended with silver.", { 58, 66, 104 } },
	{ "WS_PM9_Tanuki", "Tanuki", "SMG", "MilSpec", "Burnt bronze and persimmon wood. A trickster that got old.", { 150, 98, 52 } },
	{ "WS_PM9_Kamaitachi", "Kamaitachi", "SMG", "MilSpec", "Wind-grey paint cut to bare steel, as if by sickles.", { 134, 146, 146 } },
	{ "WS_M1500_Yamabiko", "Yamabiko", "HuntingRifle", "MilSpec", "Mountain echo: four flat forest tones over the whole stock.", { 92, 104, 58 } },
	{ "WS_Shovel_Kappa", "River Child", "Shovel", "Restricted", "River-green enamel in scales, slate-dark handle.", { 40, 120, 88 } },
	{ "WS_Type20_Homeland", "Homeland", "Type20", "Restricted", "The army's own field pattern, worn at the edges.", { 104, 116, 64 } },
	{ "WS_Miroku_Tsuchigumo", "Tsuchigumo", "Judge", "Restricted", "The earth spider: web lines cut into the steel, clay-brown wood.", { 140, 122, 104 } },
	{ "WS_SFP9_Karasu", "Karasu", "USP", "Classified", "Crow-feather steel with a blue sheen and a crimson grip.", { 52, 66, 118 } },
	{ "WS_M1500_Okuri", "Okuri-okami", "HuntingRifle", "Classified", "The wolf that walks you home. Storm grey and bone.", { 150, 150, 152 } },
	{ "WS_Shovel_Daikoku", "Daikoku", "Shovel", "Classified", "Brass blade, black lacquer, red cord. The luck god's mallet.", { 198, 146, 62 } },
	{ "WS_SFP9_Hagoromo", "Hagoromo", "USP", "Covert", "The feather robe: warm white with a thin drift of gold.", { 226, 214, 186 } },
	{ "WS_Miroku_Kintsugi", "Kintsugi", "Judge", "Covert", "Black lacquer mended with gold seams.", { 206, 154, 58 } },
	{ "WS_Type20_Shuten", "Shuten-doji", "Type20", "Mythic", "Sake-red lacquer over black iron. The drunken demon king.", { 150, 24, 20 } },
	{ "WS_ASVAL_Yomotsu", "Yomotsu", "ASVAL", "Admin", "Cracked bone and ash, from the land of the dead.", { 186, 170, 140 } },
	{ "WS_ASVAL_Kagura", "Kagura", "ASVAL", "Admin", "Shrine white and vermilion.", { 206, 70, 48 } },
	{ "WS_Minigun_Raitaro", "Raitaro", "Minigun", "Admin", "Copper drums and night-blue lacquer struck with gold.", { 176, 96, 56 } },
	{ "WS_Minigun_Gashadokuro", "Gashadokuro", "Minigun", "Admin", "The great skeleton: cracked bone on rusted iron.", { 190, 176, 146 } },
	{ "WS_Katana_Muramasa", "Muramasa", "Katana", "Admin", "A smoke-dark blade and blood-red cord.", { 130, 22, 22 } },
	{ "WS_Katana_Kusanagi", "Kusanagi", "Katana", "Admin", "The grass-cutter: old bronze gone green, white cord.", { 96, 142, 112 } },
}

-- the skins players own already, now on the new models: { name or false, line }
S.OLD = {
	WS_Marakov_NightOps = { "Night Ops", "Urban splinter camo, blacked-out controls, stippled grip." },
	WS_SMG_Hazard = { "Hoshizora Hazard", "Subway-maintenance yellow and black, worn down to the metal." },
	WS_Judge_SakuraBrass = { "Sakura Brass", "Scroll-engraved brass action, lacquered cherrywood." },
	WS_Rifle_CedarStalker = { "Cedar Stalker", "Weathered mountain cedar, olive steel." },
	WS_Axe_FireBrigade = { "Station Red", "A station axe: chipped red head, honed edge, black cloth wrap." },
	WS_Crowbar_Wrecker = { "Red Wrecker", "Worn red enamel, taped grip, bright-ground claw." },
	WS_Knife_Bowie = { "Brass Bowie", "A Bowie instead of the bayonet: brass guard, stacked-leather grip." },
	WS_USP_Printstream = { "Printstream Ivory", "Pearl white with black and vermilion print lines." },
	WS_Shotgun_Damascus = { "Kurogane Damascus", "Folded steel over a polished ebony stock." },
	WS_M4_KitsuneAzure = { "Foxfire Azure", "Porcelain white brushed with indigo foxfire." },
	WS_Magnum_Raijin = { "Raijin Thunder", "Cobalt-blued steel engraved with copper lightning." },
	WS_SMG_YomiCrimson = { "Yomi Crimson", "Obsidian black split by crimson lacquer." },
	WS_Rifle_HisameFrost = { "Hisame Frostbite", "Winter splinter in ice and steel blue." },
	WS_Shotgun_Kagutsuchi = { "Kagutsuchi Dragon", "Crimson dragon-scale lacquer on aged bronze." },
	WS_M4_OniShogun = { "Crimson Shogun", "Vermilion and black lacquer flecked with gold leaf." },
	WS_Magnum_Amaterasu = { "Amaterasu Sovereign", "Hand-engraved gold with an ivory pearl grip." },
	WS_M4_Futsunushi = { "Futsunushi Astral", "Star-engraved white gold, jade handguard, porcelain furniture." },
	WS_M4_Tenku = { "Tenku", "Cloud-marbled white over a sky-blue handguard and magazine." },
	WS_Shotgun_Hanafubuki = { "Hanafubuki", "Pearl white with sakura petals over engraved rose gold." },
}

-- id -> uploaded icon, for skins (weapons are in WeaponRealism.ICONS)
S.ICONS = {}
-- SKIN_ICONS_BEGIN
S.ICONS = {
	WS_AK12M_Takemikazuchi = "110150540009396", WS_AK12_Morozko = "89522952924181", WS_AK12_ZharPtitsa = "110056615245666", WS_QBZ191_Nian = "78733798444384", WS_QBZ191_Qinglong = "92650099194668",
	WS_SIG552_Susanoo = "110572733847392", WS_M16_Amaterasu = "98882160177608",
	WS_VSS_Tsukuyomi = "138295230758326",
	WS_ASVAL_Kagura = "107583537431462", WS_ASVAL_Yomotsu = "120786965219194", WS_Judge_SakuraBrass = "119710448577860", WS_Katana_Kusanagi = "106450621160737",
	WS_Katana_Muramasa = "124308672867721", WS_M1500_Okuri = "88392621473343", WS_M1500_Yamabiko = "102654429001805", WS_M4_Futsunushi = "78385354354804",
	WS_M4_KitsuneAzure = "100313014591912", WS_M4_OniShogun = "123835911244060", WS_M4_Tenku = "123568960402675", WS_Magnum_Amaterasu = "88778847267882",
	WS_Magnum_Raijin = "119332772507777", WS_Marakov_NightOps = "133255978727939", WS_Minigun_Gashadokuro = "124991593653070", WS_Minigun_Raitaro = "99284529820429",
	WS_Miroku_Kintsugi = "88478121107096", WS_Miroku_Tsuchigumo = "132150201961589", WS_PM9_Kamaitachi = "115602350726191", WS_PM9_Tanuki = "77629878811003",
	WS_Rifle_CedarStalker = "123118417096017", WS_Rifle_HisameFrost = "71975614632873", WS_SFP9_Hagoromo = "76900450756305", WS_SFP9_Karasu = "81081996981123",
	WS_SMG_Hazard = "93738548259154", WS_SMG_YomiCrimson = "84883187863405", WS_Shotgun_Damascus = "100483505031332", WS_Shotgun_Hanafubuki = "84702427257772",
	WS_Shotgun_Kagutsuchi = "76523889069457", WS_Shovel_Daikoku = "132814578094246", WS_Shovel_Kappa = "100880684042305", WS_Type20_Homeland = "77581201181029",
	WS_Type20_Shuten = "98511459788876", WS_USP_Printstream = "74934794111794",
}
-- SKIN_ICONS_END

S.WEAPONS = { -- names in the armory and the cases
	M4 = "M4A1", Shotgun = "Remington 870", Magnum44 = "Model 29 .44", HuntingRifle = "Howa M1500", SMG = "PM-9", USP = "SFP9",
	Handgun = "Makarov PM", Judge = "Miroku Sawn-off", CombatKnife = "Type 89 Bayonet", FireAxe = "Fire Brigade Axe", Crowbar = "Steel Bar",
}

local CUT = { "^★ ", "^%?%?%? " }
local CUTD = { "^★ 0%.5%% [%u ]+UNLOCK%. ", "^%?%?%? 0%.5%% SPELL UNLOCK%. ", "^STRONG SPELL UNLOCK%. ", "^Exceedingly Rare Forbidden Skin%. ", "^Exceedingly Rare%. ", "^%?%?%?%. " }
local function cut(t, list)
	for _, p in ipairs(list) do t = t:gsub(p, "") end
	return t
end

function S.cosmetics(C)
	for _, w in ipairs(C.WEAPONS) do w.name = S.WEAPONS[w.id] or w.name end
	for _, w in ipairs({ { id = "AK12M", name = "AK-12M", baseModel = "TLN_AK12M", admin = true }, { id = "SIG552", name = "SIG 552", baseModel = "TLN_SIG552", admin = true }, { id = "M16", name = "M16A2", baseModel = "TLN_M16", admin = true }, { id = "RPG7", name = "RPG-7", baseModel = "TLN_RPG7" }, { id = "VSS", name = "VSS Vintorez", baseModel = "TLN_VSS", admin = true }, { id = "Type20", name = "Howa Type 20", baseModel = "TLN_Type20" }, { id = "AK12", name = "AK-12", baseModel = "TLN_AK12" }, { id = "M249", name = "M249", baseModel = "TLN_M249" }, { id = "PKP", name = "PKP Pecheneg", baseModel = "TLN_PKP" }, { id = "SVD", name = "SVD", baseModel = "TLN_SVD" }, { id = "PP19", name = "PP-19 Vityaz", baseModel = "TLN_PP19" }, { id = "QBZ191", name = "QBZ-191", baseModel = "TLN_QBZ191" }, { id = "STV215", name = "STV-215", baseModel = "TLN_STV215" }, { id = "M95", name = "Barrett M95", baseModel = "TLN_M95" }, { id = "Gustaf", name = "Carl Gustaf 84mm", baseModel = "TLN_Gustaf" }, { id = "Shovel", name = "Field Shovel", melee = true }, { id = "Kanabo", name = "Kanabo", melee = true } }) do
		if not C.WEAPONS_BY_ID[w.id] then
			table.insert(C.WEAPONS, w.melee and #C.WEAPONS + 1 or (w.id == "Type20" and 2 or (w.id == "AK12" or w.id == "QBZ191" or w.id == "STV215") and 3 or 6), w)
			C.WEAPONS_BY_ID[w.id] = w
		end
	end
	local list, have = C.ITEMS.WeaponSkins, {}
	for _, it in ipairs(list) do
		have[it.id] = true
		local o = S.OLD[it.id]
		if o then it.name, it.desc = o[1], o[2] end
	end
	for _, e in ipairs(S.NEW) do
		if not have[e[1]] then
			table.insert(list, { id = e[1], name = e[2], weapon = e[3], model = e[1], rarity = e[4], caseOnly = true, price = 0, desc = e[5],
				swatch = rgb(e[6][1], e[6][2], e[6][3]), icon = "" })
		end
	end
	for _, it in ipairs(list) do if S.ICONS[it.id] then it.icon = "rbxassetid://" .. S.ICONS[it.id] end end
	for _, cat in ipairs({ "SpellSkins", "SpellUnlocks" }) do
		for _, it in ipairs(C.ITEMS[cat] or {}) do it.name, it.desc = cut(it.name, CUT), cut(it.desc or "", CUTD) if cat == "SpellUnlocks" and X.SPELLS[it.spell] then it.worth, it.rarity = it.rarity, "Admin" end end
	end
	C.CATEGORY_META.WeaponSkins.sub = "REAL FINISHES FOR YOUR GUNS AND BLADES, FROM THE CASES"
	C.CATEGORY_META.SpellSkins.sub = "A NEW LOOK AND SOUND FOR A SPELL, FROM THE GRIMOIRE CASE"
	return C
end

function S.cases(L)
	for id, r in pairs(S.RANK) do
		local t = L.RARITIES[id]
		if t then t.name, t.short, t.jp, t.line, t.color, t.bg = r.name, r.name, r.jp, r.line, r.color, r.bg end
	end
	for _, c in ipairs(L.CASES) do
		for _, pool in pairs(c.pool) do -- an admin's spell, and the looks for it, are in no case
			for i = #pool, 1, -1 do
				local sp = pool[i]:match("^SPELL_(%w+)") or pool[i]:match("^SS_(%w-)_")
				if sp and X.SPELLS[sp] then table.remove(pool, i) end
			end
		end
		if c.category == "WeaponSkins" then
			local n = 0
			for rank, pool in pairs(c.pool) do
				local have = {}
				for _, id in ipairs(pool) do have[id] = true end
				for _, e in ipairs(S.NEW) do if e[4] == rank and not have[e[1]] then table.insert(pool, e[1]) end end
				n += #pool
			end
			c.count = n
			if c.pool.MilSpec then
				c.tag, c.desc = n .. " WEAPON SKINS", "Any gun or blade. The rarest two, Oni and Ryūjin, drop once in 200 cases each."
			else
				c.tag, c.desc = n .. " WEAPON SKINS  ·  NO KODAMA", "Costs more, skips the common rank. Tengu and Oni turn up three times as often."
			end
		else
			c.tag, c.desc = "SPELLS AND SPELL SKINS", "New looks for spells you know, and spells you can't learn anywhere else."
		end
	end
	return L
end

-- the spell cards' own rank line
function S.tiers(T)
	for id, t in pairs(T) do
		local r = S.RANK[id]
		if r then t.short, t.long, t.color = r.name, r.name .. "  ·  FROM THE GRIMOIRE CASE", r.color end
	end
	return T
end
local CUTS = { "^★ 0%.5%% [%u%l ]+%. ", "^%?%?%? Spell%. ", "^Covert Grimoire Spell%. " }
function S.spells(D)
	S.tiers(D.GACHA_TIERS)
	D.GACHA_TIERS.Admin = { short = "ADMIN", long = "ADMIN SPELL", color = rgb(202, 63, 55) }
	for id in pairs(X.SPELLS) do
		local sp = D.SPELLS[id]
		if sp then sp.admin, sp.look, sp.gachaRarity = true, sp.gachaRarity, "Admin" end -- look: the rank its cast is staged like
	end
	for _, sp in pairs(D.SPELLS) do
		if type(sp.desc) == "string" then sp.desc = cut(sp.desc, CUTS) end
	end
	return D
end

return S

-- (rifles 1) Dec 25 2026

-- (guns 2) Dec 25 2026

-- (exclusive 1) Jan 1 2027

-- (guns 5) Jan 2 2027

-- (ak12m 1) Jan 2 2027

-- (admin spells 1) Jan 2 2027
