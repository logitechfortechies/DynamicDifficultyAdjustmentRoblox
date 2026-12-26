--!nocheck
-- WarConfig (ReplicatedStorage.HorrorGame.Modules, Dec 25 2026): everything about the WAR mode (PvPvE) that is a choice, not code.
-- The mode runs on any map that has a folder Workspace.WarMap with these parts (their attribute Label is the name players read):
--   Base1, Base2            where side 1 and side 2 come in                         (kind = "hold")
--   A, B, C                 the places both sides fight for                          (kind = "hold")
--   Line1 .. Line4          what the attackers take, one after the other             (kind = "assault"), start = Base1
-- So the new Ward only needs new parts, no new code. Spells are sealed, real gear is never touched (InventoryService).
local W = {}

-- the battles (Alex, Dec 25). sides[1] comes from Base1. size = people on that side; soldiers fill the empty places.
W.ORDER = { "UnionSakura", "FederationUnion", "AssaultSakura" }
W.BATTLES = {
	UnionSakura = {
		kind = "hold", sides = { { "Union" }, { "Sakura" } }, size = { 6, 6 },
		title = "THE UNION  vs  SAKURA COUNTRY", line = "The landing. Whoever holds the streets holds the well.",
	},
	FederationUnion = {
		kind = "hold", sides = { { "Union" }, { "Federation" } }, size = { 6, 6 },
		title = "THE FEDERATION  vs  THE UNION", line = "The marines came to push the Union back into the sea.",
	},
	AssaultSakura = {
		kind = "assault", sides = { { "Union", "Dragon" }, { "Sakura" } }, size = { 8, 6 },
		title = "THE UNION + DRAGON NATION  attack  SAKURA COUNTRY", line = "Two armies, one town. Sakura falls back street by street.",
	},
}
-- the guns of each army (Alex, Dec 25): Sakura and the Federation carry NATO guns, the Iron Pact modern Pact guns (in this story the
-- Warsaw Pact never ended). AS VAL = Union only. A gun that does not exist yet falls back to INSTEAD.
W.ARMY = {
	Sakura     = { name = "SAKURA COUNTRY",   rifle = "Type20", sniper = "HuntingRifle", mg = "M249", smg = "SMG",   pistol = "USP" },
	Federation = { name = "THE FEDERATION",   rifle = "M4",     sniper = "M95",          mg = "M249", smg = "M4",    pistol = "USP" },
	Union      = { name = "THE UNION",        rifle = "AK12",   sniper = "SVD",          mg = "PKP",  smg = "ASVAL", pistol = "Handgun" },
	Dragon     = { name = "DRAGON NATION",    rifle = "QBZ191", sniper = "SVD",          mg = "PKP",  smg = "PP19",  pistol = "Handgun" },
	Great      = { name = "THE GREAT NATION", rifle = "STV215", sniper = "SVD",          mg = "PKP",  smg = "PP19",  pistol = "Handgun" },
	Jade       = { name = "JADE ISLAND",      rifle = "M4",     sniper = "HuntingRifle", mg = "M249", smg = "SMG",   pistol = "USP" },
}
local INSTEAD = { sniper = "HuntingRifle", smg = "SMG" }
-- "rifle", "sniper", "mg", "smg", "pistol" = your army's own; "ammo:rifle" = what goes into it; anything else is an item id
function W.item(army, key, get)
	local a = W.ARMY[army or ""] or W.ARMY.Sakura
	local slot = key:match("^ammo:(%a+)$") or key
	if slot == "name" or not a[slot] then return key end
	local id = a[slot]
	if not get(id) then id = INSTEAD[slot] or a.rifle end
	if key == slot then return id end
	local d = get(id)
	return d and d.ammoId or nil
end

-- the same numbers for every army: no side has the better gun. Upgrades and perks do not count here, skins and attachments do.
-- (BodyHealth: head 50, body 150, limb 100) rifles 45-49, subsonic 50-70
local RIFLE = { damage = 47, fireRate = 7, reloadTime = 2.8, range = 240 }
local SMG = { damage = 32, fireRate = 10, reloadTime = 2.1, range = 120 }
local QUIET = { damage = 58, fireRate = 5.6, reloadTime = 2.8, range = 120 } -- the AS VAL: slow heavy rounds, the same damage per second as the others
local SNIPER = { damage = 130, fireRate = 0.9, reloadTime = 3.6, range = 560 }
local MG = { damage = 48, fireRate = 9, reloadTime = 5.9, range = 260 }
W.GUNS = {
	Type20 = RIFLE, AK12 = RIFLE, M4 = RIFLE, QBZ191 = RIFLE, STV215 = RIFLE,
	USP = { damage = 34, fireRate = 3.2, reloadTime = 1.5, range = 160 }, Handgun = { damage = 34, fireRate = 3.2, reloadTime = 1.5, range = 160 },
	SMG = SMG, PP19 = SMG, ASVAL = QUIET,
	HuntingRifle = SNIPER, M95 = SNIPER, SVD = SNIPER,
	M249 = MG, PKP = MG,
}

-- Every class wears its own uniform: ServerStorage.AllyTemplates R15_<army>_<class> (ArmyKit.CLASS, ArmyUniform)
-- the classes of this mode (nothing to do with the class you pick in the lobby). Gear: see W.item.
W.CLASS_ORDER = { "Assault", "Recon", "Heavy", "Medic", "Engineer", "Command", "Crewman" }
-- use = what the class has on its [Q] wheel. tool = what your hands do first (WarTools): "glass" binoculars, "eat", "drop" set something down, "treat"
-- somebody else, "build", "repair"; no tool = at once. item = the model in the hands (InspectModels). acts = what the binoculars can call.
-- max = how many of them a side can have (Alex, Dec 26: only the Assault has no limit). pact = the same thing with the Iron Pact's name.
W.CLASSES = {
	Assault = { name = "ASSAULT", line = "First through the door.", hp = 100, look = "Assault",
		gear = { { "rifle" }, { "ammo:rifle", 150 }, { "pistol" }, { "ammo:pistol", 45 }, { "Grenade", 3 }, { "HealthInjector", 2 }, { "CombatKnife" } },
		use = { { id = "smoke", name = "SMOKE", cd = 30, line = "Where you look" },
			{ id = "ration", name = "RATION", cd = 45, tool = "eat", item = "Ration", sec = 2.2, line = "Health, fast legs" },
			{ id = "ammobox", name = "AMMO BOX", cd = 60, tool = "drop", item = "AmmoBox", line = "Bullets for all near it" } } }, -- (Alex, Dec 26: the box went from the Heavy to the Assault; no launcher shells in it)
	Recon = { name = "RECON", max = 4, line = "One shot from far away.", hp = 100, look = "Recon",
		gear = { { "sniper" }, { "ammo:sniper", 35 }, { "pistol" }, { "ammo:pistol", 60 }, { "Grenade", 1 }, { "HealthInjector", 2 }, { "CombatKnife" } },
		use = { { id = "glass", name = "BINOCULARS", cd = 0, tool = "glass", item = "Binocular", line = "Keep an enemy or a vehicle in view: marked for your side" } },
		acts = { { id = "mark", name = "MARK", cd = 1.2, button = "LMB" } } },
	Heavy = { name = "HEAVY", max = 4, line = "Tanks are afraid of him.", hp = 130, slow = 0.93, look = "Heavy",
		gear = { { "mg" }, { "ammo:mg", 400 }, { "Gustaf" }, { "Round84", 1 }, { "pistol" }, { "ammo:pistol", 45 }, { "Grenade", 1 }, { "HealthInjector", 2 }, { "CombatKnife" } },
		use = {}, own = { { name = "LAUNCHER", line = "Two shells, no more. A tank takes three hits: bring a friend" } } }, -- own = only words on his card
	Medic = { name = "MEDIC", max = 2, line = "Nobody dies on your watch.", hp = 100, look = "Support", refill = { id = "HealthInjector", max = 4, every = 20 }, -- a new injector every 20 s, four at most (Alex, Dec 26: not endless)
		gear = { { "rifle" }, { "ammo:rifle", 120 }, { "pistol" }, { "ammo:pistol", 45 }, { "HealthInjector", 4 }, { "Grenade", 1 }, { "CombatKnife" } },
		use = { { id = "treat", name = "MEDKIT", cd = 6, tool = "treat", item = "Bandage", sec = 1.5, line = "Heal the one in front of you" },
			{ id = "medbag", name = "MEDICAL BAG", cd = 60, tool = "drop", item = "Medkit", line = "Heals everyone near it" } } },
	Engineer = { name = "ENGINEER", max = 2, line = "Builds it, fixes it.", hp = 100, look = "Engineer",
		gear = { { "smg" }, { "ammo:smg", 200 }, { "pistol" }, { "ammo:pistol", 45 }, { "HealthInjector", 2 }, { "Grenade", 2 }, { "Shovel" } },
		use = { { id = "build", name = "BUILD", cd = 7, tool = "build", item = "Hammer", sec = 1.4, line = "Barriers and walls, four at most" },
			{ id = "repair", name = "REPAIR", cd = 2, tool = "repair", item = "Hammer", sec = 1.6, line = "Vehicles and your walls" } } },
	Command = { name = "COMMAND", max = 1, line = "The big guns listen to you.", hp = 100, look = "Command",
		gear = { { "smg" }, { "ammo:smg", 200 }, { "pistol" }, { "ammo:pistol", 45 }, { "Grenade", 1 }, { "HealthInjector", 2 }, { "CombatKnife" } },
		use = { { id = "glass", name = "BINOCULARS", cd = 0, tool = "glass", item = "Binocular", line = "Look at a place, call fire on it" } },
		acts = { { id = "artillery", name = "ARTILLERY", cd = 95, button = "LMB" }, { id = "strike", name = "AIR STRIKE", cd = 160, button = "RMB" } } },
	Crewman = { name = "CREWMAN", max = 1, line = "Brings the armour.", hp = 100, look = "Crewman",
		gear = { { "smg" }, { "ammo:smg", 200 }, { "pistol" }, { "ammo:pistol", 45 }, { "Grenade", 1 }, { "HealthInjector", 2 }, { "CombatKnife" } },
		use = { { id = "humvee", name = "HUMVEE", cd = 90, line = "Eight seats, one roof gun", pact = { name = "TIGR" } },
			{ id = "ifv", name = "BRADLEY", cd = 170, line = "Cannon and missiles", pact = { name = "T-80", line = "Low, fast and heavy" } },
			{ id = "tank", name = "ABRAMS", cd = 280, line = "The big gun", pact = { name = "T-14 ARMATA", line = "The big gun" } } } },
}
-- who rides what (VehicleData names). The Coalition: Sakura, the Federation, Jade Island. The Iron Pact: the Union, Dragon Nation, the Great Nation
W.PACT = { Union = true, Dragon = true, Great = true }
W.CALLS = { -- id -> { Coalition, Pact }
	humvee = { "TLN_HMV", "TLN_Tigr" }, ifv = { "TLN_Bradley", "TLN_T80" }, tank = { "TLN_Abrams", "TLN_T14" },
	strike = { "TLN_Apache", "TLN_Hind" },
}
-- the voices on the radio: the guns behind your start and the gunship
W.RADIO = {
	Sakura = { guns = "KAEDE BATTERY", air = "RAIJIN 1-1" }, Federation = { guns = "ANVIL BATTERY", air = "LONGBOW 2-1" }, Jade = { guns = "HERON BATTERY", air = "HERON 3-1" },
	Union = { guns = "MOLOT BATTERY", air = "KROKODIL 1" }, Dragon = { guns = "RED RIVER BATTERY", air = "SKY DRAGON 1" }, Great = { guns = "BAMBOO BATTERY", air = "STORK 1" },
}
-- the class with the names your own army uses (the card and the wheel read it)
local named = {}
function W.classFor(id, army)
	local c = W.CLASSES[id or ""]
	if not c or not W.PACT[army or ""] then return c end
	if named[c] then return named[c] end
	local n, change = table.clone(c), false
	n.use = {}
	for i, u in ipairs(c.use or {}) do
		n.use[i] = u
		if u.pact then
			n.use[i] = table.clone(u)
			for k, v in pairs(u.pact) do n.use[i][k] = v end
			change = true
		end
	end
	named[c] = change and n or c
	return named[c]
end
-- an ability of a class by its id: what its tools do and what the binoculars can call
function W.ability(class, id)
	local c = W.CLASSES[class or ""]
	for _, list in ipairs(c and { c.use, c.acts or {} } or {}) do for _, u in ipairs(list) do if u.id == id then return u end end end
	return nil
end
W.BAG = { heal = 6, time = 30 } -- the medical bag: health per second, how long it lasts
-- the launcher against vehicles: the share of a full hull one direct hit takes (Alex, Dec 26: three hits at least for a tank, four from the front, so one Heavy with his two shells never kills one alone). One shell in the tube, one more on the back
W.NO_REFILL = { Round84 = true } -- no box, crate or class tool ever gives these back: only a new life does (Alex, Dec 26)
W.LAUNCHER = { front = 0.26, side = 0.34, rear = 0.34, light = 0.6, air = 1 }
-- how long marked enemies keep their red outline: the more at once, the shorter (Alex, Dec 26)
local MARKED = { 15, 14, 13, 12, 10 }
function W.markTime(n) return MARKED[math.clamp(n, 1, #MARKED)] end
function W.markRest(n) return 15 + 3 * (math.max(1, n) - 1) end -- and how long until you can mark again: 15 s, 3 more for every enemy after the first
W.HEAL = 0.6             -- an injector gives 60, not 100
W.BUILD = {              -- what the engineer can put up (ServerStorage template, health)
	{ id = "barrier", name = "BARRIER", model = "AK_Barrier", hp = 450 },
	{ id = "wall", name = "WALL", model = "LK_Hesco", hp = 900 },
}
W.BUILD_MAX = 4
W.VEHICLE_HP = { TLN_HMV = 1400, TLN_IFV = 3200 }

W.RADIUS = 28            -- studs around a point that count
W.CAPTURE = 0.045        -- per second and person more than the other side (three at most)
W.HOLD_GOAL = 200        -- points to win: 1 per kill, 1 every 4 s for each place you hold
W.HOLD_TIME = 15 * 60
W.ASSAULT_TIME = 5 * 60  -- for each line
W.ASSAULT_TICKETS = 110  -- the attackers' people
W.RESPAWN_SHIELD = 4
W.WAVE = 9               -- seconds between groups of soldiers
W.BREAK = 18             -- seconds between two battles
W.YEN = { win = 600, lose = 300, kill = 15 }

-- Choose your army (Alex, Dec 25): friends can stand together or against each other. A side is full at its size; soldiers fill what is left.
W.SWITCH = 45            -- seconds before you can change sides again
W.LOYAL = 90             -- you share a win only if you were on that side this long
function W.sideOf(b, army) -- which side of a battle an army is on
	for i, list in ipairs(b and b.sides or {}) do for _, a in ipairs(list) do if a == army then return i end end end
	return nil
end

function W.on() return workspace:GetAttribute("MatchMode") == "War" end
function W.battle() return W.BATTLES[workspace:GetAttribute("War_Battle") or ""] end
return W
