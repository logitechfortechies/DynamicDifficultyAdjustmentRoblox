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
S.ORDER = { "Kitsunebi", "Onibi", "Ibara", "Kodama", "Kekkai", "Ishigaki", "Iwanami", "Kagutsuchi" }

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
}
S.COMBO_ORDER = { "Wildfire", "Pyre", "Magma", "Impale", "Landslide", "StoneCircle", "SacredFlame", "Sanctuary", "Lantern", "GhostRound" }
S.GUN = { name = "GUN", glyph = "銃", color = Color3.fromRGB(220, 220, 220) } -- the banner icon for gun combos
-- fire spells (combos marked anyFire accept any of them in the fire role)
S.FIRE = { Kitsunebi = true, Onibi = true, Kagutsuchi = true }
local function nameOf(id) return (S.SPELLS[id] and S.SPELLS[id].name) or (id == "GUN" and "GUN") or tostring(id) end
-- the combos a spell takes part in, in COMBO_ORDER: { key, name, partner = "IBARA", desc, secret }
function S.combosFor(id)
	local out = {}
	for _, key in ipairs(S.COMBO_ORDER) do
		local c = S.COMBOS[key]
		local partner
		if c.a == id then
			partner = c.anyFire and "ANY FIRE SPELL" or nameOf(c.b)
		elseif c.b == id or (c.anyFire and S.FIRE[id] and S.FIRE[c.b]) then
			partner = nameOf(c.a)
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
	cast = "rbxassetid://9114446852", -- Fire Whoosh 15 (Pro Sound Effects)
	burst = "rbxassetid://9114446802", -- Fire Whoosh 13
	beam = "rbxassetid://9114446277", -- Fire Whoosh 6
	ward = "rbxassetid://186311262", -- the parry chime, pitched down
}

return S
