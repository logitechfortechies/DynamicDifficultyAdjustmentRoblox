-- SpellData (shared): the onmyodo magic system (Nov 17 2026, inspired by Far Far West).
--
-- Spells are ofuda (paper talismans) charged with the five phases (gogyo). Combos follow the
-- generating cycle: wood feeds fire (Ibara + Kitsunebi = WILDFIRE), and the fire god's breath
-- detonates anything already burning (Kitsunebi + Kagutsuchi = PYRE).
--
-- Costs (the hybrid Alex picked):
--   * the three low-level spells run on cooldowns; while one is cooling down, HOLD its key to
--     burn Kegare and halve what is left (HASTE_COST per use)
--   * the ultimate needs Kegare to charge (stats.kegare) and has its own cooldown
-- Every cast is loud (NOISE): magic is a choice, not a free win.
--
-- Progression: spells are unlocked and levelled (1-5) at the Purify Shrine in the Sanctuary
-- (ShrineMenu SPELLS tab -> WardSecretsService SpellRequest), paid in Kegare + yen (+ Tainted
-- Specimens for the ultimate). Levels are saved with the TLN_Progress profile and published as
-- player attributes SpellLv_<id>; S.stats(id, level) turns a level into numbers.
--
-- Server: ServerScriptService.SpellService   Client: StarterPlayerScripts.SpellClient
-- Models: ReplicatedStorage.HorrorGame.SpellAssets (Blender Tools\ward_kit\spell_kit.py)

local S = {}

-- input (change keys here; the Settings rebinding will write over these later)
S.SLOT_KEYS = { Enum.KeyCode.B, Enum.KeyCode.N, Enum.KeyCode.H }
S.SLOT_LABELS = { "B", "N", "H" }
S.ULT_INPUT = Enum.UserInputType.MouseButton3 -- middle mouse: hold to charge
S.ULT_KEY = Enum.KeyCode.Y -- keyboard alternative
S.ULT_LABEL = "MMB"
S.HOLD_TO_HASTE = 0.6 -- seconds to hold a cooling spell's key to burn Kegare on it

S.KEGARE_ITEM = "Kegare"
S.HASTE_COST = 4 -- Kegare per haste (a body gives 6-11)
S.HASTE_FACTOR = 0.5 -- remaining cooldown kept after a haste
S.NOISE = 70 -- studs: anomalies within this hear every cast
S.MAX_LEVEL = 5

-- three slots (B / N / H) chosen at the shrine (player attribute SpellLoadout "a,b,c"); one ultimate
S.DEFAULT_LOADOUT = { "Kitsunebi", "Ibara", "Kekkai" }
S.LOADOUT = S.DEFAULT_LOADOUT
S.ULTIMATE = "Kagutsuchi"
S.ORDER = {
	"Kitsunebi", "Onibi", "Ibara", "Kodama", "Kekkai", "Ishigaki", "Iwanami", "Kagutsuchi",
	-- Water (4)
	"Kiri", "Hisame", "Suikyo", "Mizuchi",
	-- Metal (4)
	"Yaiba", "Inazuma", "Kanashibari", "Futsunushi",
	-- Forbidden (4 — 0.5% Mythic Gacha Spells)
	"YomiBaku", "Shikigami", "Amaterasu", "Tsukuyomi",
}
S.ELEMENTS = { "ALL", "FIRE", "WOOD", "EARTH", "WATER", "METAL", "FORBIDDEN" }

-- base numbers are level 1; `per` is added for every level above 1 (fractions on damage are %)
S.SPELLS = {
	Kitsunebi = {
		name = "KITSUNEBI", jp = "狐火", glyph = "狐", element = "FIRE", start = 1,
		cooldown = 12, range = 95, speed = 85, radius = 9, damage = 45, burnDps = 8, burnTime = 4, groundTime = 5,
		per = { damage = 0.15, radius = 0.6, cooldown = -0.8, burnTime = 0.5 },
		color = Color3.fromRGB(110, 196, 255),
		desc = "Foxfire. A burning ofuda bursts where it lands, sets anomalies alight and leaves the ground burning.",
		costs = { nil, { kegare = 30, yen = 300 }, { kegare = 60, yen = 700 }, { kegare = 100, yen = 1200 }, { kegare = 160, yen = 2000 } },
	},
	Ibara = {
		name = "IBARA", jp = "茨", glyph = "茨", element = "WOOD", start = 0,
		cooldown = 18, range = 75, radius = 9, damage = 15, lifetime = 5,
		per = { damage = 0.25, radius = 0.6, cooldown = -1, lifetime = 0.6 },
		color = Color3.fromRGB(120, 200, 92),
		desc = "Thorn vines burst from the ground and hold every anomaly inside until they wither.",
		costs = { { kegare = 40, yen = 500 }, { kegare = 60, yen = 700 }, { kegare = 90, yen = 1100 }, { kegare = 130, yen = 1600 }, { kegare = 180, yen = 2400 } },
	},
	Kekkai = {
		name = "KEKKAI", jp = "結界", glyph = "結", element = "EARTH", start = 0,
		cooldown = 35, radius = 8, lifetime = 7,
		per = { radius = 0.5, cooldown = -2, lifetime = 1 },
		color = Color3.fromRGB(255, 214, 140),
		desc = "A warded circle of rope and ofuda around you. Nothing unclean crosses it.",
		costs = { { kegare = 60, yen = 800 }, { kegare = 80, yen = 1000 }, { kegare = 110, yen = 1400 }, { kegare = 150, yen = 2000 }, { kegare = 200, yen = 2800 } },
	},
	Onibi = {
		name = "ONIBI", jp = "鬼火", glyph = "鬼", element = "FIRE", start = 0,
		cooldown = 16, range = 60, life = 8, speed = 30, seek = 45, damage = 18, hits = 4, burnDps = 8, burnTime = 3,
		per = { damage = 0.15, hits = 1, cooldown = -1, life = 1 },
		color = Color3.fromRGB(150, 210, 255),
		desc = "A ghost fire that hunts on its own: it burns whatever it touches and leaps to the next anomaly. Shoot it and see what happens.",
		costs = { { kegare = 40, yen = 500 }, { kegare = 60, yen = 700 }, { kegare = 90, yen = 1100 }, { kegare = 130, yen = 1600 }, { kegare = 180, yen = 2400 } },
	},
	Kodama = {
		name = "KODAMA", jp = "木霊", glyph = "木", element = "WOOD", start = 0,
		cooldown = 30, range = 60, lifetime = 9, lure = 30, heal = 4, healRadius = 14,
		per = { lifetime = 1.5, heal = 1, lure = 3, cooldown = -2 },
		color = Color3.fromRGB(150, 220, 120),
		desc = "A tree spirit takes root. Anomalies nearby forget you and claw at it instead, and it mends anyone who stands close.",
		costs = { { kegare = 50, yen = 600 }, { kegare = 70, yen = 900 }, { kegare = 100, yen = 1300 }, { kegare = 140, yen = 1800 }, { kegare = 190, yen = 2600 } },
	},
	Ishigaki = {
		name = "ISHIGAKI", jp = "石垣", glyph = "石", element = "EARTH", start = 0,
		cooldown = 24, range = 60, lifetime = 10, width = 12,
		per = { lifetime = 2, cooldown = -1.5 },
		color = Color3.fromRGB(200, 190, 170),
		desc = "A castle wall of fitted stone rises out of the street. Nothing walks through it; bullets don't either.",
		costs = { { kegare = 50, yen = 700 }, { kegare = 70, yen = 900 }, { kegare = 100, yen = 1300 }, { kegare = 140, yen = 1900 }, { kegare = 190, yen = 2700 } },
	},
	Iwanami = {
		name = "IWANAMI", jp = "岩波", glyph = "岩", element = "EARTH", start = 0,
		cooldown = 20, length = 28, width = 10, rows = 7, damage = 30, force = 22,
		per = { damage = 0.18, length = 3, cooldown = -1 },
		color = Color3.fromRGB(210, 165, 110),
		desc = "A wave of stone spikes tears through the ground ahead and throws anomalies off their feet.",
		costs = { { kegare = 45, yen = 600 }, { kegare = 65, yen = 800 }, { kegare = 95, yen = 1200 }, { kegare = 135, yen = 1700 }, { kegare = 185, yen = 2500 } },
	},
	Kagutsuchi = {
		name = "KAGUTSUCHI", jp = "迦具土", glyph = "火", element = "FIRE", start = 0, ultimate = true,
		cooldown = 45, kegare = 12, charge = 1.0, duration = 2.6, length = 80, width = 5, tick = 0.2, damage = 34, pyre = 70,
		per = { damage = 0.12, duration = 0.2, cooldown = -3, kegare = -1, pyre = 0.15 },
		color = Color3.fromRGB(255, 128, 48),
		desc = "Ultimate. Feed Kegare to the fire god and breathe a river of flame down a line. Burning targets detonate.",
		costs = { { kegare = 100, yen = 1500, specimens = 1 }, { kegare = 140, yen = 2000 }, { kegare = 180, yen = 2800 },
			{ kegare = 240, yen = 3600, specimens = 1 }, { kegare = 300, yen = 5000, specimens = 2 } },
	},
	-- NEW WATER SPELLS (4)
	Kiri = {
		name = "KIRI", jp = "霧", glyph = "霧", element = "WATER", start = 0, isNew = true,
		cooldown = 20, range = 65, radius = 12, lifetime = 7, damage = 14, slow = 45,
		per = { radius = 0.8, lifetime = 0.8, cooldown = -1.2, damage = 0.15 },
		color = Color3.fromRGB(135, 206, 235),
		desc = "An iron shrine censer billows sacred mist that conceals survivors, douses anomalies in water and slows their advance.",
		costs = { { kegare = 50, yen = 700 }, { kegare = 75, yen = 1000 }, { kegare = 110, yen = 1400 }, { kegare = 150, yen = 2000 }, { kegare = 200, yen = 2800 } },
	},
	Hisame = {
		name = "HISAME", jp = "氷雨", glyph = "氷", element = "WATER", start = 0, isNew = true,
		cooldown = 16, range = 80, radius = 10, duration = 3.5, damage = 24, slow = 55,
		per = { damage = 0.18, radius = 0.6, cooldown = -1.0, duration = 0.4 },
		color = Color3.fromRGB(120, 224, 255),
		desc = "Freezing rain of razor ice needles lances down on the street, shredding and chilling every anomaly beneath.",
		costs = { { kegare = 55, yen = 800 }, { kegare = 80, yen = 1100 }, { kegare = 115, yen = 1500 }, { kegare = 155, yen = 2100 }, { kegare = 210, yen = 2900 } },
	},
	Suikyo = {
		name = "SUIKYO", jp = "水鏡", glyph = "鏡", element = "WATER", start = 0, isNew = true,
		cooldown = 24, range = 55, radius = 9, lifetime = 9, damage = 32, heal = 16, force = 28,
		per = { heal = 4, damage = 0.16, lifetime = 1.0, cooldown = -1.5 },
		color = Color3.fromRGB(95, 230, 220),
		desc = "A silver shrine mirror pools on the ground. It mends nearby survivors and erupts in a cleansing wave against encroaching anomalies.",
		costs = { { kegare = 60, yen = 900 }, { kegare = 85, yen = 1200 }, { kegare = 120, yen = 1600 }, { kegare = 165, yen = 2200 }, { kegare = 220, yen = 3000 } },
	},
	Mizuchi = {
		name = "MIZUCHI", jp = "蛟", glyph = "蛟", element = "WATER", start = 0, isNew = true,
		gachaOnly = true, gachaRarity = "Covert", cinematic = true,
		cooldown = 20, range = 48, length = 40, width = 11, damage = 95, force = 44,
		per = { damage = 0.2, length = 4, cooldown = -1.2 },
		color = Color3.fromRGB(68, 178, 255),
		desc = "Covert Grimoire Spell. Perform a cinematic tidal kata to unleash a horned river dragon that tears down the street, launching and soaking every anomaly.",
		costs = { { kegare = 65, yen = 1000 }, { kegare = 95, yen = 1450 }, { kegare = 135, yen = 2000 }, { kegare = 185, yen = 2800 }, { kegare = 245, yen = 3800 } },
	},
	-- NEW METAL SPELLS (4)
	Yaiba = {
		name = "YAIBA", jp = "刃", glyph = "刃", element = "METAL", start = 0, isNew = true,
		cooldown = 10, range = 85, blades = 5, damage = 28,
		per = { damage = 0.16, blades = 1, cooldown = -0.6 },
		color = Color3.fromRGB(210, 220, 235),
		desc = "Loose a razor fan of forged steel kunai that pierce straight through a crowd of anomalies at rifle velocity.",
		costs = { { kegare = 45, yen = 650 }, { kegare = 70, yen = 950 }, { kegare = 105, yen = 1350 }, { kegare = 145, yen = 1900 }, { kegare = 195, yen = 2600 } },
	},
	Inazuma = {
		name = "INAZUMA", jp = "稲妻", glyph = "雷", element = "METAL", start = 0, isNew = true,
		cooldown = 16, range = 80, radius = 16, damage = 50, hits = 4,
		per = { damage = 0.18, hits = 1, radius = 1.5, cooldown = -1.0 },
		color = Color3.fromRGB(140, 228, 255),
		desc = "Drive a brass lightning talisman into the ground to call a thunderstrike that arcs between nearby anomalies.",
		costs = { { kegare = 60, yen = 900 }, { kegare = 85, yen = 1250 }, { kegare = 125, yen = 1700 }, { kegare = 170, yen = 2300 }, { kegare = 225, yen = 3200 } },
	},
	Kanashibari = {
		name = "KANASHIBARI", jp = "金縛り", glyph = "縛", element = "METAL", start = 0, isNew = true,
		cooldown = 22, range = 70, radius = 8, damage = 26, lifetime = 6,
		per = { lifetime = 0.7, radius = 0.6, damage = 0.15, cooldown = -1.2 },
		color = Color3.fromRGB(224, 188, 108),
		desc = "Slam blessed iron shackles over the target area, chaining anomalies immobile and leaving them vulnerable to heavy strikes.",
		costs = { { kegare = 60, yen = 850 }, { kegare = 85, yen = 1200 }, { kegare = 120, yen = 1650 }, { kegare = 165, yen = 2250 }, { kegare = 220, yen = 3100 } },
	},
	Futsunushi = {
		name = "FUTSUNUSHI", jp = "布都御魂", glyph = "剣", element = "METAL", start = 0, isNew = true,
		gachaOnly = true, gachaRarity = "Covert", cinematic = true,
		cooldown = 26, range = 82, radius = 14, damage = 155, force = 52,
		per = { damage = 0.2, radius = 1.0, cooldown = -1.6 },
		color = Color3.fromRGB(245, 218, 130),
		desc = "Covert Grimoire Spell. Rise skyward and tear open a heaven portal, plunging a colossal shrine Odachi down in a blinding golden shockwave.",
		costs = { { kegare = 80, yen = 1300, specimens = 1 }, { kegare = 120, yen = 1900 }, { kegare = 165, yen = 2600 },
			{ kegare = 220, yen = 3500, specimens = 1 }, { kegare = 285, yen = 4800, specimens = 1 } },
	},
	-- FORBIDDEN MYTHIC GACHA SPELLS (4 — 0.5% ONMYO GRIMOIRE CASE)
	YomiBaku = {
		name = "YOMIBAKU", jp = "黄泉爆", glyph = "呪", element = "FORBIDDEN", start = 0, isNew = true,
		gachaOnly = true, gachaRarity = "Mythic", cinematic = true,
		cooldown = 28, range = 80, radius = 15, damage = 195, force = 58,
		per = { damage = 0.22, radius = 1.0, cooldown = -1.5 },
		color = Color3.fromRGB(204, 88, 255),
		desc = "★ 0.5% Forbidden Spell. Levitate in an abyssal seal to open a gravity singularity that drags anomalies inward before detonating in a triple-ring implosion.",
		costs = { { kegare = 90, yen = 1500, specimens = 1 }, { kegare = 130, yen = 2200 }, { kegare = 175, yen = 3000 },
			{ kegare = 230, yen = 4000, specimens = 1 }, { kegare = 300, yen = 5500, specimens = 2 } },
	},
	Shikigami = {
		name = "SHIKIGAMI", jp = "式神", glyph = "鴉", element = "FORBIDDEN", start = 0, isNew = true,
		gachaOnly = true, gachaRarity = "Mythic", cinematic = true,
		cooldown = 20, range = 85, life = 12, speed = 48, seek = 62, damage = 40, hits = 7, heal = 10, flock = 3,
		per = { damage = 0.18, hits = 1, life = 1.4, heal = 2, cooldown = -1.0 },
		color = Color3.fromRGB(232, 74, 104),
		desc = "★ 0.5% Forbidden Spell. Unleash a cinematic crimson feather-burst summoning a flock of 3 razor-winged origami crows that hunt anomalies and siphon vitality back to you.",
		costs = { { kegare = 85, yen = 1400, specimens = 1 }, { kegare = 125, yen = 2100 }, { kegare = 170, yen = 2900 },
			{ kegare = 225, yen = 3800, specimens = 1 }, { kegare = 290, yen = 5200, specimens = 2 } },
	},
	Amaterasu = {
		name = "AMATERASU", jp = "天照", glyph = "照", element = "FORBIDDEN", start = 0, isNew = true,
		gachaOnly = true, gachaRarity = "Mythic", cinematic = true,
		cooldown = 32, range = 105, radius = 16, damage = 240, burnDps = 22, burnTime = 6, heal = 35, force = 65, kegare = 10,
		per = { damage = 0.22, radius = 1.2, heal = 8, cooldown = -1.6 },
		color = Color3.fromRGB(255, 214, 72),
		desc = "★ 0.5% Forbidden Solar Rite. Levitate beneath a Solar Eclipse Halo and call down a colossal heaven-splitting Sunfire Pillar that incinerates anomalies and heals nearby survivors.",
		costs = { { kegare = 100, yen = 2000, specimens = 1 }, { kegare = 140, yen = 2600 }, { kegare = 190, yen = 3500 },
			{ kegare = 250, yen = 4800, specimens = 1 }, { kegare = 320, yen = 6500, specimens = 2 } },
	},
	Tsukuyomi = {
		name = "TSUKUYOMI", jp = "月読", glyph = "月", element = "FORBIDDEN", start = 0, isNew = true,
		gachaOnly = true, gachaRarity = "Mythic", cinematic = true,
		cooldown = 34, range = 90, radius = 22, damage = 44, slashes = 5, duration = 4.2, force = 50, kegare = 10,
		per = { damage = 0.22, radius = 1.4, duration = 0.35, cooldown = -1.6 },
		color = Color3.fromRGB(238, 42, 102),
		desc = "★ 0.5% Forbidden Eclipse Domain. Expand a 22-stud Blood-Moon Domain that freezes anomalies in time while five crimson crescent slashes carve through everything before shattering.",
		costs = { { kegare = 100, yen = 2000, specimens = 1 }, { kegare = 140, yen = 2600 }, { kegare = 190, yen = 3500 },
			{ kegare = 250, yen = 4800, specimens = 1 }, { kegare = 320, yen = 6500, specimens = 2 } },
	},
}

-- the numbers a spell has at a level (fractional `per` on damage/pyre multiply, the rest add)
local MULT = { damage = true, pyre = true }
function S.stats(id, level)
	local sp = S.SPELLS[id]
	if not sp then return nil end
	level = math.clamp(math.floor(tonumber(level) or 1), 1, S.MAX_LEVEL)
	local out = table.clone(sp)
	local n = level - 1
	for k, v in pairs(sp.per or {}) do
		if type(out[k]) == "number" then
			if MULT[k] then out[k] = sp[k] * (1 + v * n) else out[k] = sp[k] + v * n end
		end
	end
	out.level = level
	return out
end

-- a player's level for a spell (0 = still sealed). Studio QA: workspace attribute QA_AllSpells
-- (a number) overrides every level.
function S.level(player, id)
	local qa = workspace:GetAttribute("QA_AllSpells")
	if type(qa) == "number" then return math.clamp(qa, 0, S.MAX_LEVEL) end
	local v = player and player:GetAttribute("SpellLv_" .. id)
	if v == nil then return S.SPELLS[id] and S.SPELLS[id].start or 0 end
	return math.clamp(math.floor(tonumber(v) or 0), 0, S.MAX_LEVEL)
end

-- the three slotted spells (B / N / H) for a player; falls back to the default set
function S.loadout(player)
	local raw = player and player:GetAttribute("SpellLoadout")
	local out = {}
	if type(raw) == "string" and raw ~= "" then
		for id in raw:gmatch("[^,]+") do
			local sp = S.SPELLS[id]
			if sp and not sp.ultimate and not table.find(out, id) and #out < 3 then table.insert(out, id) end
		end
	end
	for _, id in ipairs(S.DEFAULT_LOADOUT) do
		if #out >= 3 then break end
		if not table.find(out, id) then table.insert(out, id) end
	end
	return out
end

-- what a level-up costs (nil at max)
function S.cost(id, toLevel)
	local sp = S.SPELLS[id]
	return sp and sp.costs[toLevel] or nil
end

-- a short line describing what the next level improves
function S.describeNext(id, level)
	if level >= S.MAX_LEVEL then return "At full strength." end
	if level <= 0 then return "Unseal to learn the spell." end
	local a, b = S.stats(id, level), S.stats(id, level + 1)
	local parts = {}
	local function add(key, label, fmt, suffix)
		if a[key] ~= b[key] then table.insert(parts, ("%s %s  >  %s%s"):format(label, fmt:format(a[key]), fmt:format(b[key]), suffix or "")) end
	end
	add("damage", "Damage", "%d")
	add("radius", "Radius", "%.1f")
	add("lifetime", "Lasts", "%.1f", "s")
	add("duration", "Breath", "%.1f", "s")
	add("life", "Lives", "%.1f", "s")
	add("hits", "Leaps", "%d")
	add("blades", "Blades", "%d")
	add("heal", "Heals", "%d", "/s")
	add("lure", "Lure", "%d")
	add("length", "Reach", "%d")
	add("burnTime", "Burn", "%.1f", "s")
	add("cooldown", "Cooldown", "%.1f", "s")
	add("kegare", "Kegare", "%d")
	return table.concat(parts, "   ·   ")
end

-- every spell takes part in at least two. "fire" = Kitsunebi, Onibi or Kagutsuchi (the banner shows
-- whichever did it). secret = hidden in the shrine's list until it has happened once.
S.COMBOS = {
	Wildfire = { name = "WILDFIRE", a = "Ibara", b = "Kitsunebi", anyFire = true, bonus = 40, color = Color3.fromRGB(255, 140, 60),
		desc = "Ibara + any fire. Wood feeds fire: the vines go up and everything they hold burns." },
	Pyre = { name = "PYRE", a = "Kitsunebi", b = "Kagutsuchi", color = Color3.fromRGB(255, 120, 40),
		desc = "Kagutsuchi's breath detonates anything already burning." },
	Magma = { name = "MAGMA", a = "Ishigaki", b = "Kitsunebi", anyFire = true, color = Color3.fromRGB(255, 90, 30),
		desc = "Ishigaki + any fire. Fire makes earth: the wall runs molten and burns whatever touches it." },
	Impale = { name = "IMPALE", a = "Ibara", b = "Iwanami", color = Color3.fromRGB(200, 150, 90),
		desc = "Iwanami's spikes through anything Ibara is holding: double damage." },
	Landslide = { name = "LANDSLIDE", a = "Ishigaki", b = "Iwanami", color = Color3.fromRGB(190, 170, 140),
		desc = "The spike wave hits your own wall and blows it apart: flying stone everywhere." },
	StoneCircle = { name = "STONE CIRCLE", a = "Kekkai", b = "Iwanami", color = Color3.fromRGB(230, 200, 140),
		desc = "Iwanami inside a Kekkai: spikes erupt all along the rope." },
	SacredFlame = { name = "SACRED FLAME", a = "Kekkai", b = "Kitsunebi", anyFire = true, color = Color3.fromRGB(255, 190, 90),
		desc = "Kekkai + any fire: the rope burns, and anything it throws out catches fire." },
	Sanctuary = { name = "SANCTUARY", a = "Kekkai", b = "Kodama", color = Color3.fromRGB(170, 230, 150),
		desc = "Kodama inside a Kekkai: the ward holds longer and the spirit's healing doubles." },
	Lantern = { name = "SPIRIT LANTERN", a = "Kodama", b = "Onibi", anyFire = true, color = Color3.fromRGB(150, 210, 255),
		desc = "Kodama + any fire: the spirit carries the flame, and whatever claws at it burns." },
	GhostRound = { name = "GHOST ROUND", a = "Onibi", b = "GUN", secret = true, color = Color3.fromRGB(170, 225, 255),
		desc = "Secret. Shoot your own Onibi: it bursts into a storm of foxfire." },
	-- NEW GOGYO & FORBIDDEN COMBOS (8)
	Scald = { name = "SCALD", a = "Kiri", b = "Kitsunebi", anyWater = true, anyFire = true, bonus = 55, color = Color3.fromRGB(255, 190, 145),
		desc = "Any Water + any Fire. Flashing steam erupts across soaked anomalies for heavy burst damage." },
	Electrolysis = { name = "ELECTROLYSIS", a = "Inazuma", b = "Kiri", anyWater = true, bonus = 65, color = Color3.fromRGB(130, 240, 255),
		desc = "Inazuma + any Water. Lightning surges through soaked targets, arcing twice as far." },
	Frostbind = { name = "FROSTBIND", a = "Hisame", b = "Ibara", bonus = 50, color = Color3.fromRGB(140, 232, 255),
		desc = "Hisame + Ibara. Thorn vines freeze brittle and shatter across pinned anomalies." },
	LightningRod = { name = "LIGHTNING ROD", a = "Kanashibari", b = "Inazuma", bonus = 80, color = Color3.fromRGB(255, 230, 130),
		desc = "Kanashibari + Inazuma. Iron chains conduct a double-voltage thunderbolt straight through bound anomalies." },
	BladeStorm = { name = "BLADE STORM", a = "Kekkai", b = "Yaiba", bonus = 45, color = Color3.fromRGB(220, 232, 248),
		desc = "Yaiba inside Kekkai. Forged kunai ricochet along the rope, slicing everything at the edge." },
	MoltenSteel = { name = "MOLTEN STEEL", a = "Futsunushi", b = "Kitsunebi", anyFire = true, bonus = 75, color = Color3.fromRGB(255, 165, 70),
		desc = "Futsunushi + any Fire. The fallen blade superheats, blasting an incandescent fire ring." },
	SoulEruption = { name = "SOUL ERUPTION", a = "YomiBaku", b = "Kanashibari", bonus = 90, color = Color3.fromRGB(220, 105, 255),
		desc = "YomiBaku on chained or pinned anomalies triggers a second underworld shockwave." },
	CursedFlock = { name = "CURSED FLOCK", a = "Shikigami", b = "Onibi", anyFire = true, bonus = 45, color = Color3.fromRGB(255, 110, 150),
		desc = "Shikigami + any Fire. The origami crow ignites with ghostfire, searing every target it dives." },
	SolarEclipse = { name = "SOLAR ECLIPSE", a = "Amaterasu", b = "Tsukuyomi", bonus = 140, color = Color3.fromRGB(255, 175, 72),
		desc = "Amaterasu + Tsukuyomi. Sun and Blood-Moon collide inside the domain, detonating a blinding eclipse nova." },
	DivineJudgment = { name = "DIVINE JUDGMENT", a = "Amaterasu", b = "Futsunushi", bonus = 110, color = Color3.fromRGB(255, 224, 96),
		desc = "Amaterasu + Futsunushi. Solar fire supercharges the fallen Odachi into a heaven-cleaving eruption." },
}
S.COMBO_ORDER = {
	"Wildfire", "Pyre", "Magma", "Impale", "Landslide", "StoneCircle", "SacredFlame", "Sanctuary", "Lantern", "GhostRound",
	"Scald", "Electrolysis", "Frostbind", "LightningRod", "BladeStorm", "MoltenSteel", "SoulEruption", "CursedFlock",
	"SolarEclipse", "DivineJudgment",
}
S.GUN = { name = "GUN", glyph = "銃", color = Color3.fromRGB(220, 220, 220) } -- the banner icon for gun combos
-- elemental sets (combos marked anyFire / anyWater accept any spell in that role)
S.FIRE = { Kitsunebi = true, Onibi = true, Kagutsuchi = true, Amaterasu = true }
S.WATER = { Kiri = true, Hisame = true, Suikyo = true, Mizuchi = true }
S.METAL = { Yaiba = true, Inazuma = true, Kanashibari = true, Futsunushi = true }
S.FORBIDDEN = { YomiBaku = true, Shikigami = true, Amaterasu = true, Tsukuyomi = true }
local function nameOf(id) return (S.SPELLS[id] and S.SPELLS[id].name) or (id == "GUN" and "GUN") or tostring(id) end
-- the combos a spell takes part in, in COMBO_ORDER: { key, name, partner = "IBARA", desc, secret }
function S.combosFor(id)
	local out = {}
	for _, key in ipairs(S.COMBO_ORDER) do
		local c = S.COMBOS[key]
		local partner
		if c.a == id or (c.anyWater and S.WATER[id] and S.WATER[c.a]) then
			partner = c.anyFire and "ANY FIRE SPELL" or (c.anyWater and S.WATER[c.b] and "ANY WATER SPELL" or nameOf(c.b))
		elseif c.b == id or (c.anyFire and S.FIRE[id] and S.FIRE[c.b]) or (c.anyWater and S.WATER[id] and S.WATER[c.b]) then
			partner = (c.anyWater and S.WATER[c.a]) and "ANY WATER SPELL" or nameOf(c.a)
		end
		if partner then table.insert(out, { key = key, name = c.name, partner = partner, desc = c.desc, secret = c.secret }) end
	end
	return out
end
-- combos a player has found (CombosSeen attribute, saved by WardSecretsService)
function S.seen(player, key)
	local raw = player and player:GetAttribute("CombosSeen")
	return type(raw) == "string" and table.find(string.split(raw, ","), key) ~= nil
end

S.SOUNDS = {
	cast        = "rbxassetid://9114446852",      -- Fire Whoosh 15 (0.83s, ProSoundEffects)
	burst       = "rbxassetid://9114446802",      -- Fire Whoosh 13 (1.15s, ProSoundEffects)
	firePass    = "rbxassetid://9114428740",      -- Fireball Pass By 1 (3.99s, ProSoundEffects)
	beam        = "rbxassetid://9114446277",      -- Fire Whoosh 6 (1.50s, ProSoundEffects)
	ward        = "rbxassetid://186311262",       -- Mystic Shrine Bell / Ward Chime (0.66s)
	thunder     = "rbxassetid://9120386436",      -- Thunder Crack 1 (0.42s, ProSoundEffects)
	thunderLow  = "rbxassetid://79476956608476",  -- Deep Thunder / Quake Boom (2.01s)
	electric    = "rbxassetid://9126218650",      -- White Light Searing Burst (1.48s, ProSoundEffects)
	blade       = "rbxassetid://9120972323",      -- Steel Blade Whoosh (0.60s, ProSoundEffects)
	bladeHeavy  = "rbxassetid://9120972444",      -- Heavy Greatsword Swing (0.65s, ProSoundEffects)
	steelRing   = "rbxassetid://9120972321",      -- Metallic Steel Ring (0.56s, ProSoundEffects)
	celestial   = "rbxassetid://136408311261279", -- Resonant Celestial Sword Chime (2.04s)
	chain       = "rbxassetid://96513227575454",  -- Iron Chain / Guard Clank (0.72s)
	earthSlam   = "rbxassetid://9114589313",      -- Heavy Seismic Ground Slam (2.99s, ProSoundEffects)
	heavyThud   = "rbxassetid://79476956608476",  -- Deep Quake Impact (2.01s)
	crack       = "rbxassetid://137212568357148", -- Crisp Ice / Bone / Stone Shatter (0.42s)
	iceFreeze   = "rbxassetid://9125611312",      -- Ice Freeze Liquid Nitrogen Crackle (6.31s, ProSoundEffects)
	glassStress = "rbxassetid://9114617899",      -- Crystalline Glass Shatter Stress (2.01s, ProSoundEffects)
	woodSnap    = "rbxassetid://9120801590",      -- Wood Break / Thorn Eruption (1.48s, ProSoundEffects)
	water       = "rbxassetid://9119482201",      -- Splash Thunking Impact 5 (2.95s, ProSoundEffects)
	waterSplash = "rbxassetid://9119481909",      -- Splash Thunking Impact 1 (2.30s, ProSoundEffects)
	waterWave   = "rbxassetid://9116324604",      -- Huge Surging Water Wave Splash (5.37s, ProSoundEffects)
	wind        = "rbxassetid://9120710054",      -- Whoosh Fast Swish By 1 (2.06s, ProSoundEffects)
	whooshFast  = "rbxassetid://9120718294",      -- Whoosh Fast Swish By 4 (1.77s, ProSoundEffects)
	voidHum     = "rbxassetid://9040280078",      -- Flashing Outburst Riser/Whoosh (6.06s, APMOfficial)
	metalWarp   = "rbxassetid://9116878215",      -- Resonant Dark Metal Stress Boom (3.57s, ProSoundEffects)
	chime       = "rbxassetid://131598496122789", -- Purification / Sanctuary Chime (0.45s)
	shimmer     = "rbxassetid://1841209502",      -- Sacred Shimmer Resonance (6.09s, APMOfficial)
	ghostSting  = "rbxassetid://9042321568",      -- Eerie Spirit Sting (5.25s, APMOfficial)
	taiko       = "rbxassetid://9125484526",      -- Deep Reverberant Boom Impact (5.41s, ProSoundEffects)
}

-- 20 Uploaded Roblox-Safe Onmyodo Tarot Card Faces (Blender + Tarot Deck)
S.CARD_IMAGES = {
	Kitsunebi   = "rbxassetid://129829872592717",
	Onibi       = "rbxassetid://89332142261131",
	Kagutsuchi  = "rbxassetid://131762332435857",
	Ibara       = "rbxassetid://99585259509492",
	Kodama      = "rbxassetid://120925674360565",
	Kekkai      = "rbxassetid://99798519694092",
	Ishigaki    = "rbxassetid://70490912504951",
	Iwanami     = "rbxassetid://106713885320455",
	Kiri        = "rbxassetid://115217244987759",
	Hisame      = "rbxassetid://105014729734277",
	Suikyo      = "rbxassetid://88768135115811",
	Mizuchi     = "rbxassetid://96849761459250",
	Yaiba       = "rbxassetid://76057804589192",
	Inazuma     = "rbxassetid://123363407019043",
	Kanashibari = "rbxassetid://129750342833419",
	Futsunushi  = "rbxassetid://89181667475883",
	YomiBaku    = "rbxassetid://80457779281046",
	Shikigami   = "rbxassetid://90994941196381",
	Amaterasu   = "rbxassetid://76707392815796",
	Tsukuyomi   = "rbxassetid://88738447203071",
}

-- Blender-authored R15 & R6 Spell Talisman Card-Throw Animations
S.CARD_ANIMS = {
	R15 = {
		standard = "rbxassetid://75761124314720",
		mythic   = "rbxassetid://138596257111725",
	},
	R6 = {
		standard = "rbxassetid://124835672140729",
		mythic   = "rbxassetid://116699891001525",
	},
}

function S.cardImage(id)
	return S.CARD_IMAGES[id]
end

function S.isMythicCard(id)
	local sp = S.SPELLS[id]
	if not sp then return false end
	return sp.ultimate == true or sp.gachaRarity == "Mythic" or sp.gachaRarity == "Covert" or sp.element == "FORBIDDEN"
end

return S
