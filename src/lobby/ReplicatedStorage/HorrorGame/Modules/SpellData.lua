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
-- drop tiers a gachaOnly spell can have (gachaRarity): how the menus name them
S.GACHA_TIERS = {
	Covert = { short = "COVERT GACHA", long = "COVERT STRONG GACHA SPELL", color = Color3.fromRGB(235, 75, 75) },
	Mythic = { short = "\u{2605} 0.5% GACHA", long = "\u{2605} MYTHIC SPELL  \u{00B7}  0.5% GACHA", color = Color3.fromRGB(255, 215, 0) },
	Unknown = { short = "??? 0.5% GACHA", long = "??? SPELL  \u{00B7}  0.5% GACHA", color = Color3.fromRGB(236, 240, 255) },
}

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
	-- yokai and sacred beasts (5, Dec 22 2026; server: SpellYokai, looks: Modules.SpellYokaiFx)
	"Tengu", "Bonsho", "Tsuchigumo", "Suzaku", "Kuchisake",
	-- ??? (5 - the 0.5% tier above Mythic, Dec 22 2026; server: SpellUnknown, looks: Modules.SpellUnknownFx)
	"Hyakki", "Katashiro", "Gashadokuro", "Oboroguruma", "Susanoo",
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
	-- YOKAI AND SACRED BEASTS (5, Dec 22 2026: two Covert, three Mythic in the ONMYO GRIMOIRE CASE)
	Tengu = {
		name = "TENGU", jp = "天狗", glyph = "風", element = "WOOD", start = 0, isNew = true,
		gachaOnly = true, gachaRarity = "Covert", cinematic = true,
		cooldown = 22, range = 46, angle = 70, sweeps = 2, damage = 88, force = 60,
		per = { damage = 0.18, range = 3, sweeps = 0.25, cooldown = -1.2 },
		color = Color3.fromRGB(164, 190, 120),
		desc = "Covert Grimoire Spell. The mountain goblin swings its feather fan: gales roll down the street, throw everything off its feet and carry any fire along with them.",
		costs = { { kegare = 70, yen = 1100 }, { kegare = 100, yen = 1550 }, { kegare = 140, yen = 2150 }, { kegare = 190, yen = 3000 }, { kegare = 250, yen = 4000 } },
	},
	Bonsho = {
		name = "BONSHO", jp = "梵鐘", glyph = "鐘", element = "METAL", start = 0, isNew = true,
		gachaOnly = true, gachaRarity = "Covert", cinematic = true,
		cooldown = 28, range = 85, radius = 20, tolls = 3, damage = 58, crush = 240,
		per = { damage = 0.18, tolls = 0.5, radius = 1.2, crush = 45, cooldown = -1.4 },
		color = Color3.fromRGB(206, 172, 108),
		desc = "Covert Grimoire Spell. A temple bell drops out of the sky onto the strongest one near your mark, then tolls. Every stroke is a shockwave, and it is loudest inside.",
		costs = { { kegare = 80, yen = 1300, specimens = 1 }, { kegare = 120, yen = 1900 }, { kegare = 165, yen = 2600 },
			{ kegare = 220, yen = 3500, specimens = 1 }, { kegare = 285, yen = 4800, specimens = 1 } },
	},
	Tsuchigumo = {
		name = "TSUCHIGUMO", jp = "土蜘蛛", glyph = "蛛", element = "EARTH", start = 0, isNew = true,
		gachaOnly = true, gachaRarity = "Mythic", cinematic = true,
		cooldown = 36, kegare = 10, range = 80, radius = 15, duration = 6.5, count = 6, damage = 70,
		per = { damage = 0.2, count = 1, duration = 0.5, radius = 0.7, cooldown = -1.6 },
		color = Color3.fromRGB(176, 140, 104),
		desc = "★ 0.5% Mythic Spell. The earth spider digs itself out of the street, wraps the crowd in silk and stabs whatever is stuck. Silk burns: set the web alight and it all goes up.",
		costs = { { kegare = 100, yen = 2000, specimens = 1 }, { kegare = 140, yen = 2600 }, { kegare = 190, yen = 3500 },
			{ kegare = 250, yen = 4800, specimens = 1 }, { kegare = 320, yen = 6500, specimens = 2 } },
	},
	Suzaku = {
		name = "SUZAKU", jp = "朱雀", glyph = "朱", element = "FIRE", start = 0, isNew = true,
		gachaOnly = true, gachaRarity = "Mythic", cinematic = true,
		cooldown = 34, kegare = 10, range = 95, width = 11, speed = 58, radius = 13, damage = 110, finish = 190, burnDps = 16, burnTime = 5, heal = 35,
		per = { damage = 0.2, finish = 35, radius = 0.8, heal = 6, burnTime = 0.4, cooldown = -1.6 },
		color = Color3.fromRGB(255, 96, 44),
		desc = "★ 0.5% Mythic Spell. The vermilion bird rises from its own ashes and mends you, burns a lane down the street, climbs, then falls on the thickest crowd.",
		costs = { { kegare = 100, yen = 2000, specimens = 1 }, { kegare = 140, yen = 2600 }, { kegare = 190, yen = 3500 },
			{ kegare = 250, yen = 4800, specimens = 1 }, { kegare = 320, yen = 6500, specimens = 2 } },
	},
	Kuchisake = {
		name = "KUCHISAKE", jp = "口裂け女", glyph = "裂", element = "FORBIDDEN", start = 0, isNew = true,
		gachaOnly = true, gachaRarity = "Mythic", cinematic = true,
		cooldown = 30, kegare = 10, range = 90, radius = 26, cuts = 4, damage = 125,
		per = { damage = 0.2, cuts = 1, radius = 1.5, cooldown = -1.5 },
		color = Color3.fromRGB(198, 44, 58),
		desc = "★ 0.5% Forbidden Spell. The lights go out and she leans in to ask her question. Giant shears close on one anomaly after another; the badly hurt are cut in two.",
		costs = { { kegare = 100, yen = 2000, specimens = 1 }, { kegare = 140, yen = 2600 }, { kegare = 190, yen = 3500 },
			{ kegare = 250, yen = 4800, specimens = 1 }, { kegare = 320, yen = 6500, specimens = 2 } },
	},
	-- ??? SPELLS (5 - 0.5% in the ONMYO GRIMOIRE CASE, Dec 22 2026)
	Hyakki = {
		name = "HYAKKI", jp = "百鬼夜行", glyph = "軍", element = "FORBIDDEN", start = 0, isNew = true,
		gachaOnly = true, gachaRarity = "Unknown", cinematic = true,
		cooldown = 45, kegare = 12, range = 40, radius = 26, duration = 16, count = 6, damage = 60,
		per = { damage = 0.2, count = 1, duration = 1.5, radius = 1.5, cooldown = -2 },
		color = Color3.fromRGB(214, 52, 62),
		desc = "??? Spell. Plant the standard of the Night Parade: anomalies around it take a command ofuda and fight for you. Press it again to send them where you aim. When the parade ends the ofuda burn.",
		costs = { { kegare = 120, yen = 2400, specimens = 1 }, { kegare = 160, yen = 3200 }, { kegare = 210, yen = 4200 },
			{ kegare = 280, yen = 5600, specimens = 1 }, { kegare = 350, yen = 7500, specimens = 2 } },
	},
	Katashiro = {
		name = "KATASHIRO", jp = "形代", glyph = "形", element = "WOOD", start = 0, isNew = true,
		gachaOnly = true, gachaRarity = "Unknown", cinematic = true,
		cooldown = 38, kegare = 10, count = 4, hp = 120, life = 18, speed = 17, damage = 26,
		per = { damage = 0.18, count = 0.5, hp = 25, life = 1.5, cooldown = -1.8 },
		color = Color3.fromRGB(176, 200, 118),
		desc = "??? Spell. Fold a squad of ofuda into spearmen. They march with you, run anomalies through and draw the dead onto themselves; torn, they burst into a storm of paper.",
		costs = { { kegare = 120, yen = 2400, specimens = 1 }, { kegare = 160, yen = 3200 }, { kegare = 210, yen = 4200 },
			{ kegare = 280, yen = 5600, specimens = 1 }, { kegare = 350, yen = 7500, specimens = 2 } },
	},
	Gashadokuro = {
		name = "GASHADOKURO", jp = "餓者髑髏", glyph = "骨", element = "EARTH", start = 0, isNew = true,
		gachaOnly = true, gachaRarity = "Unknown", cinematic = true,
		cooldown = 48, kegare = 14, range = 90, slams = 3, radius = 9, damage = 120, crush = 400,
		per = { damage = 0.18, slams = 0.5, radius = 0.5, crush = 90, cooldown = -2 },
		color = Color3.fromRGB(214, 190, 150),
		desc = "??? Spell. The starving giant climbs out of the ground, breaks the street with its fists wherever they are thickest, then closes its hand on the strongest one left.",
		costs = { { kegare = 120, yen = 2400, specimens = 1 }, { kegare = 160, yen = 3200 }, { kegare = 210, yen = 4200 },
			{ kegare = 280, yen = 5600, specimens = 1 }, { kegare = 350, yen = 7500, specimens = 2 } },
	},
	Oboroguruma = {
		name = "OBOROGURUMA", jp = "朧車", glyph = "車", element = "FIRE", start = 0, isNew = true,
		gachaOnly = true, gachaRarity = "Unknown", cinematic = true,
		cooldown = 26, kegare = 8, speed = 62, length = 130, width = 12, damage = 170, force = 60, burnDps = 18, burnTime = 5,
		per = { damage = 0.2, length = 10, burnTime = 0.5, cooldown = -1.4 },
		color = Color3.fromRGB(255, 132, 62),
		desc = "??? Spell. A demon-faced ox-cart on burning wheels charges down your line of sight, runs over everything in the road and dies in fire against the first wall.",
		costs = { { kegare = 120, yen = 2400, specimens = 1 }, { kegare = 160, yen = 3200 }, { kegare = 210, yen = 4200 },
			{ kegare = 280, yen = 5600, specimens = 1 }, { kegare = 350, yen = 7500, specimens = 2 } },
	},
	Susanoo = {
		name = "SUSANOO", jp = "須佐之男", glyph = "嵐", element = "WATER", start = 0, isNew = true,
		gachaOnly = true, gachaRarity = "Unknown", cinematic = true,
		cooldown = 52, kegare = 14, range = 90, radius = 18, duration = 9, speed = 5, damage = 14, bolt = 70, finish = 160,
		per = { damage = 0.2, duration = 0.7, radius = 1, bolt = 12, finish = 35, cooldown = -2.2 },
		color = Color3.fromRGB(116, 180, 222),
		desc = "??? Spell. A typhoon walks the street with the sword Kusanagi in its eye: it drags anomalies in, soaks them, strikes them with lightning, then the blade falls.",
		costs = { { kegare = 120, yen = 2400, specimens = 1 }, { kegare = 160, yen = 3200 }, { kegare = 210, yen = 4200 },
			{ kegare = 280, yen = 5600, specimens = 1 }, { kegare = 350, yen = 7500, specimens = 2 } },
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
-- (Jan 2 2027) the owner of the game: every spell, in every mode; in a battle they cost him nothing. Never write this anywhere a player can read it
S.OWNER = 487656533
function S.owner(p) return p ~= nil and (p.UserId == S.OWNER or workspace:GetAttribute("QA_Owner") == true and game:GetService("RunService"):IsStudio()) end
function S.free(p) return workspace:GetAttribute("MatchMode") == "War" and S.owner(p) end
function S.level(player, id)
	if S.owner(player) then return S.MAX_LEVEL end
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
	add("duration", "Lasts", "%.1f", "s")
	local function whole(key, label) local x, y = math.floor(a[key] or 0), math.floor(b[key] or 0) if x ~= y then table.insert(parts, ("%s %d  >  %d"):format(label, x, y)) end end
	whole("count", id == "Hyakki" and "Commands" or id == "Tsuchigumo" and "Webbed" or "Soldiers")
	whole("sweeps", "Gales")
	whole("tolls", "Tolls")
	whole("cuts", "Cuts")
	whole("slams", "Slams")
	add("hp", "Endures", "%d")
	add("crush", "Crush", "%d")
	add("bolt", "Bolts", "%d")
	add("finish", id == "Suzaku" and "Dive" or "Blade", "%d")
	add("life", "Lives", "%.1f", "s")
	add("hits", "Leaps", "%d")
	add("blades", "Blades", "%d")
	add("heal", "Heals", "%d", id == "Suzaku" and "" or "/s")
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
	-- YOKAI AND SACRED BEAST COMBOS (9, Dec 22 2026)
	FireStorm = { name = "FIRE STORM", a = "Tengu", b = "Kitsunebi", anyFire = true, bonus = 45, color = Color3.fromRGB(255, 136, 56),
		desc = "Tengu + any fire. Swing the fan across burning ground: the gale takes the flames down the street with it." },
	MountainFlock = { name = "MOUNTAIN FLOCK", a = "Tengu", b = "Shikigami", mult = 1.4, color = Color3.fromRGB(206, 206, 150),
		desc = "Tengu + Shikigami. Your crows ride the wind: faster, harder and longer." },
	BurningWeb = { name = "BURNING WEB", a = "Tsuchigumo", b = "Kitsunebi", anyFire = true, bonus = 95, color = Color3.fromRGB(255, 128, 52),
		desc = "Tsuchigumo + any fire. Silk burns: one spark and every cocoon goes up." },
	SilkAndThorn = { name = "SILK AND THORN", a = "Tsuchigumo", b = "Ibara", bonus = 45, color = Color3.fromRGB(168, 178, 122),
		desc = "Tsuchigumo + Ibara. Whatever the thorns already hold is wrapped too, however many there are." },
	ThunderBell = { name = "THUNDER BELL", a = "Bonsho", b = "Inazuma", bonus = 60, color = Color3.fromRGB(176, 214, 240),
		desc = "Bonsho + Inazuma. Lightning in the bronze: every toll strikes the ones nearest the bell." },
	DragonAndPhoenix = { name = "DRAGON AND PHOENIX", a = "Suzaku", b = "Mizuchi", secret = true, bonus = 150, color = Color3.fromRGB(240, 186, 110),
		desc = "Secret. Suzaku + Mizuchi. The bird falls where the dragon swam: fire and water, the wedding pair." },
	NewYearsBell = { name = "NEW YEAR'S BELL", a = "Kekkai", b = "Bonsho", secret = true, color = Color3.fromRGB(236, 206, 140),
		desc = "Secret. Bonsho inside a Kekkai. A hundred and eight, as on the last night of the year, and two strokes more." },
	RedMoon = { name = "RED MOON", a = "Kuchisake", b = "Tsukuyomi", color = Color3.fromRGB(226, 40, 72),
		desc = "Kuchisake + Tsukuyomi. Under the blood moon she never stops: twice the cuts, twice as fast." },
	ThousandCuts = { name = "THOUSAND CUTS", a = "Kuchisake", b = "Yaiba", bonus = 40, color = Color3.fromRGB(216, 208, 214),
		desc = "Kuchisake + Yaiba. Your knives follow her shears: every cut opens everything round it." },
	-- ??? SPELL COMBOS (6, Dec 22 2026)
	DemonArmy = { name = "DEMON ARMY", a = "Hyakki", b = "Katashiro", color = Color3.fromRGB(224, 84, 74),
		desc = "Hyakki + Katashiro. The paper squad marches under the Night Parade's standard: its spears hit half again as hard." },
	BoneQuake = { name = "BONE QUAKE", a = "Gashadokuro", b = "Iwanami", bonus = 90, color = Color3.fromRGB(222, 188, 138),
		desc = "Gashadokuro + Iwanami. The giant's fist comes down on fresh stone and the whole field bursts." },
	WheelsOfFire = { name = "WHEELS OF FIRE", a = "Oboroguruma", b = "Kitsunebi", anyFire = true, color = Color3.fromRGB(255, 116, 48),
		desc = "Oboroguruma + any fire. Drive the cart through burning ground and it lays a road of flame behind it." },
	HeavensWrath = { name = "HEAVEN'S WRATH", a = "Susanoo", b = "Inazuma", color = Color3.fromRGB(150, 214, 248),
		desc = "Susanoo + Inazuma (or Kanashibari's chains). Iron in the storm: the sky answers twice as fast." },
	PaperPyre = { name = "PAPER PYRE", a = "Katashiro", b = "Kitsunebi", anyFire = true, secret = true, color = Color3.fromRGB(255, 146, 70),
		desc = "Secret. Katashiro + any fire. The soldiers catch fire and keep fighting: every thrust burns." },
	NobleChildren = { name = "THREE NOBLE CHILDREN", a = "Susanoo", b = "Amaterasu", secret = true, bonus = 160, color = Color3.fromRGB(246, 222, 160),
		desc = "Secret. Susanoo + Amaterasu or Tsukuyomi. Storm, sun and moon, born of the same father, stand in one sky." },
}
S.COMBO_ORDER = {
	"Wildfire", "Pyre", "Magma", "Impale", "Landslide", "StoneCircle", "SacredFlame", "Sanctuary", "Lantern", "GhostRound",
	"Scald", "Electrolysis", "Frostbind", "LightningRod", "BladeStorm", "MoltenSteel", "SoulEruption", "CursedFlock",
	"SolarEclipse", "DivineJudgment",
	"FireStorm", "MountainFlock", "BurningWeb", "SilkAndThorn", "ThunderBell", "RedMoon", "ThousandCuts", "NewYearsBell", "DragonAndPhoenix",
	"DemonArmy", "BoneQuake", "WheelsOfFire", "HeavensWrath", "PaperPyre", "NobleChildren",
}
S.YOKAI = { Tengu = true, Bonsho = true, Tsuchigumo = true, Suzaku = true, Kuchisake = true } -- SpellYokai / SpellYokaiFx draw these
S.GUN = { name = "GUN", glyph = "銃", color = Color3.fromRGB(220, 220, 220) } -- the banner icon for gun combos
-- elemental sets (combos marked anyFire / anyWater accept any spell in that role)
S.FIRE = { Kitsunebi = true, Onibi = true, Kagutsuchi = true, Amaterasu = true, Oboroguruma = true, Suzaku = true }
S.WATER = { Kiri = true, Hisame = true, Suikyo = true, Mizuchi = true, Susanoo = true }
S.METAL = { Yaiba = true, Inazuma = true, Kanashibari = true, Futsunushi = true, Bonsho = true }
S.FORBIDDEN = { YomiBaku = true, Shikigami = true, Amaterasu = true, Tsukuyomi = true, Hyakki = true, Kuchisake = true }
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
	-- Dec 22 2026: the five yokai (ProSoundEffects via the Creator Store, Roblox-licensed)
	gong          = "rbxassetid://9114630556",  -- Gong Humming Metallic Whomping Impacts 2
	birdCry       = "rbxassetid://9117889959",  -- Prehistoric Bird 1
	birdCry2      = "rbxassetid://9117890291",  -- Prehistoric Bird 4
	scissors      = "rbxassetid://9118830451",  -- Scissors Squeaky Snips 12
	-- Dec 19 2026 spell impact layers (ProSoundEffects via the Creator Store, Roblox-licensed)
	fireBlast     = "rbxassetid://9114554567",  -- Gas Fire Explosion (4.3s)
	magicGlow     = "rbxassetid://9116395089",  -- Magic Glow (2.9s)
	iceShatter    = "rbxassetid://9114855870",  -- Ice Shatter (2.1s)
	chainRattle   = "rbxassetid://9113763639",  -- Chain Rattle (2.0s)
	raven         = "rbxassetid://9118067220",  -- Raven Caw (1.5s)
	wings         = "rbxassetid://9120769674",  -- Wing Flaps (3.7s)
	rockImpact    = "rbxassetid://9118633662",  -- Rock Impacts Deep (6s)
	rocksMove     = "rbxassetid://9118690959",  -- Rocks Movement (3.3s)
	woodSplinter  = "rbxassetid://9120963881",  -- Wood Splinter (4.1s)
	woodCracks    = "rbxassetid://9120826936",  -- Wood Cracks
	electricBurst = "rbxassetid://9116277527",  -- Electric Burst (2.8s)
	static        = "rbxassetid://9119588288",  -- Electric Static
	splashDeep    = "rbxassetid://9119476512",  -- Splash Deep (3.6s)
	splashHuge    = "rbxassetid://9116326720",  -- Logs Splash Huge (4.8s)
	steam         = "rbxassetid://9116495722",  -- Air Release / steam hiss
	distantBoom   = "rbxassetid://9113169432",  -- Artillery Distant (6.8s)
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
S.CARD_IMAGES = { -- drawn from the game's own models: Tools\build_all_cards.py (Dec 22 2026)
	Kitsunebi   = "rbxassetid://102228606581955",
	Onibi       = "rbxassetid://70666092643049",
	Kagutsuchi  = "rbxassetid://139059670775977",
	Ibara       = "rbxassetid://101747996099426",
	Kodama      = "rbxassetid://78061394633493",
	Kekkai      = "rbxassetid://104360122522815",
	Ishigaki    = "rbxassetid://139760970695928",
	Iwanami     = "rbxassetid://111297694840525",
	Kiri        = "rbxassetid://87128194179207",
	Hisame      = "rbxassetid://117789480002372",
	Suikyo      = "rbxassetid://99445901647768",
	Mizuchi     = "rbxassetid://84451571820893",
	Yaiba       = "rbxassetid://92952990503240",
	Inazuma     = "rbxassetid://90379153847504",
	Kanashibari = "rbxassetid://128215657725412",
	Futsunushi  = "rbxassetid://74897255915962",
	YomiBaku    = "rbxassetid://97482189361770",
	Shikigami   = "rbxassetid://103886905965290",
	Amaterasu   = "rbxassetid://108486744947078",
	Tsukuyomi   = "rbxassetid://127056574066600",
	Tengu       = "rbxassetid://127898255061461",
	Bonsho      = "rbxassetid://137941814810684",
	Tsuchigumo  = "rbxassetid://109886212378909",
	Suzaku      = "rbxassetid://82294968924407",
	Kuchisake   = "rbxassetid://140620448761662",
	Hyakki      = "rbxassetid://132717675349992", -- Tools\build_unknown_cards.py
	Katashiro   = "rbxassetid://92419371944830",
	Gashadokuro = "rbxassetid://86970700545251",
	Oboroguruma = "rbxassetid://77147771191985",
	Susanoo     = "rbxassetid://120888628060240",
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

-- seconds from the key press to the moment the talisman leaves the hand (client pose, server effect)
function S.castHold(id)
	local sp = S.SPELLS[id]
	if not sp or sp.ultimate then return 0 end
	return S.isMythicCard(id) and 0.4 or 0.22
end

require(script.Parent:WaitForChild("SkinSet")).spells(S) -- folklore ranks on the spell cards

function S.isMythicCard(id)
	local sp = S.SPELLS[id]
	if not sp then return false end
	return sp.ultimate == true or sp.gachaRarity == "Mythic" or sp.gachaRarity == "Unknown" or sp.gachaRarity == "Covert" or sp.gachaRarity == "Admin" or sp.element == "FORBIDDEN"
end

return S

-- (real weapons 3) Dec 24 2026

-- (admin spells 1) Jan 2 2027

-- (owner 1) Jan 2 2027
