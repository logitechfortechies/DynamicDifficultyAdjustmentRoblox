--!nocheck
-- WarConfig (ReplicatedStorage.HorrorGame.Modules, Dec 25 2026): everything about the WAR mode (PvPvE) that is a choice, not code.
-- The mode runs on any map that has a folder Workspace.WarMap with these parts (their attribute Label is the name players read):
--   Base1, Base2            where side 1 and side 2 come in                         (kind = "hold")
--   A, B, C                 the places both sides fight for                          (kind = "hold", "invasion")
--   Line1 .. Line4          what the attackers take, one after the other             (kind = "assault"), start = Base1
-- So the new Ward only needs new parts, no new code. Spells are sealed, real gear is never touched (InventoryService).
local W = {}

-- the battles (Alex, Dec 25). sides[1] comes from Base1. size = people on that side; soldiers fill the empty places.
W.ORDER = { "UnionSakura", "FederationUnion", "Invasion", "AssaultSakura", "Swarm" }
-- the modes (Alex, Dec 26): chosen in the lobby before you leave (LobbyHub, QueueService, Travel). A server keeps its mode; the battles of it take turns.
W.MODES = {
	{ id = "hold", name = "CONQUEST", short = "First to 200 points", line = "Two sides, three places. Whoever holds more of them wins." },
	{ id = "invasion", name = "INVASION", short = "200 against 500 tickets", line = "The Union and Dragon Nation attack with tanks. The Federation and Sakura hold the town." },
	{ id = "assault", name = "ASSAULT", short = "One place after the other", line = "Take four places in a row, or hold them until the time runs out." },
}
W.DEFAULT = "hold"
-- (Jan 2 2027) the swarm belongs to the story: the lobby shows it under YOMIKAWA WARD, not with the modes of the war
W.STORY = { id = "swarm", name = "THE LAST BOAT", short = "Both armies, one way out", line = "The swarm is in the town. The Pact and the Coalition hold one place after the other until a boat comes." }
function W.mode(id) if id == W.STORY.id then return W.STORY end for _, m in ipairs(W.MODES) do if m.id == id then return m end end return nil end
function W.battlesOf(id) -- the battles of a mode, in order
	local t = {}
	for _, k in ipairs(W.ORDER) do if W.BATTLES[k].kind == id then t[#t + 1] = k end end
	return t
end
W.BATTLES = {
	-- everybody on one side. max = classes with another limit than usual (Alex: "only 1 crewman slot"), noAir = Signal 121.5 took every aircraft
	Swarm = {
		kind = "swarm", sides = { { "Union", "Sakura", "Dragon", "Federation" }, {} }, size = { 12, 0 }, max = { Crewman = 1 }, noAir = true,
		title = "THE LAST BOAT", line = "Tonight nobody shoots at a uniform. Get to the sea.",
	},
	UnionSakura = {
		kind = "hold", sides = { { "Union" }, { "Sakura" } }, size = { 8, 8 },
		title = "THE UNION  vs  SAKURA COUNTRY", line = "The landing. Whoever holds the streets holds the well.",
	},
	FederationUnion = {
		kind = "hold", sides = { { "Union" }, { "Federation" } }, size = { 8, 8 },
		title = "THE FEDERATION  vs  THE UNION", line = "The marines came to push the Union back into the sea.",
	},
	-- (Alex, Dec 26) hard to win for both: the attackers have the armour but few people, the defenders hold the town and have many
	Invasion = {
		kind = "invasion", sides = { { "Union", "Dragon" }, { "Federation", "Sakura" } }, size = { 10, 10 },
		tickets = { 200, 500 }, armour = 1, -- armour = the only side that can call tanks and IFVs
		title = "THE INVASION OF YOMIKAWA", line = "Every soldier who falls costs a ticket. The town belongs to Sakura and the Federation.",
	},
	AssaultSakura = {
		kind = "assault", sides = { { "Union", "Dragon" }, { "Sakura" } }, size = { 10, 8 },
		title = "THE UNION + DRAGON NATION  attack  SAKURA COUNTRY", line = "Two armies, one town. Sakura falls back street by street.",
	},
}
-- the guns of each army (Alex, Dec 25): Sakura and the Federation carry NATO guns, the Iron Pact modern Pact guns (in this story the
-- Warsaw Pact never ended). AS VAL = Union only. A gun that does not exist yet falls back to INSTEAD.
W.ARMY = {
	Sakura     = { name = "SAKURA COUNTRY",   rifle = "Type20", sniper = "HuntingRifle", mg = "M249", smg = "SMG",   pistol = "USP", tube = "Gustaf" },
	Federation = { name = "THE FEDERATION",   rifle = "M4",     sniper = "M95",          mg = "M249", smg = "M4",    pistol = "USP", tube = "Gustaf" },
	Union      = { name = "THE UNION",        rifle = "AK12",   sniper = "SVD",          mg = "PKP",  smg = "ASVAL", pistol = "Handgun", tube = "RPG7" },
	Dragon     = { name = "DRAGON NATION",    rifle = "QBZ191", sniper = "SVD",          mg = "PKP",  smg = "PP19",  pistol = "Handgun", tube = "RPG7" },
	Great      = { name = "THE GREAT NATION", rifle = "STV215", sniper = "SVD",          mg = "PKP",  smg = "PP19",  pistol = "Handgun", tube = "RPG7" },
	Jade       = { name = "JADE ISLAND",      rifle = "M4",     sniper = "HuntingRifle", mg = "M249", smg = "SMG",   pistol = "USP", tube = "Gustaf" },
}
local INSTEAD = { sniper = "HuntingRifle", smg = "SMG", tube = "Gustaf" } -- tube = the launcher of a Heavy (Jan 2 2027)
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
-- (BodyHealth: head 50, body 150, limb 100) sonic 35-48, subsonic 50-80
-- (Jan 1, Alex's rule from December) the Pact shoots subsonic rounds: one in the head kills for certain, three in the body. They lose power past
-- 300, the sonic rounds of the Coalition past 750 (Alex, 18:04; WeaponRealism FALL). Sonic: four in the body, two in the head, a little faster, less kick
-- (Jan 1 2027, 18:10) the damage is the registry's own round number (WeaponRealism.DAMAGE): the fire rates make it even
local function g(damage, rate, reload, range) return { damage = damage, fireRate = rate, reloadTime = reload, range = range } end
W.GUNS = {
	M4 = g(45, 7.9, 2.8, 900), SIG552 = g(45, 7.9, 2.8, 900), M16 = g(47, 7.6, 2.8, 900), Type20 = g(47, 7.6, 2.8, 900),
	QBZ191 = g(50, 6.2, 2.8, 900), STV215 = g(55, 5.8, 2.8, 900), AK12 = g(60, 5.4, 2.8, 900), AK12M = g(60, 10, 2.8, 900),
	SMG = g(35, 9.6, 2.1, 120), PP19 = g(40, 8.4, 2.1, 140), ASVAL = g(70, 6, 2.8, 600), -- the AS VAL: three hits, but only twenty rounds
	M249 = g(48, 9, 5.9, 900), PKP = g(60, 6.9, 5.9, 900),
	HuntingRifle = g(120, 0.9, 3.6, 1100), M95 = g(120, 0.9, 3.6, 1100), SVD = g(120, 0.9, 3.6, 1100),
	VSS = g(80, 2.2, 2.8, 600), -- Alex's own (Exclusives): two in the body like the other marksman rifles, faster, but only strong up to 300
	USP = g(35, 3.2, 1.5, 160), Handgun = g(35, 3.2, 1.5, 160),
}

-- Every class wears its own uniform: ServerStorage.AllyTemplates R15_<army>_<class> (ArmyKit.CLASS, ArmyUniform)
-- the classes of this mode (nothing to do with the class you pick in the lobby). Gear: see W.item.
W.CLASS_ORDER = { "Assault", "Recon", "Heavy", "Medic", "Engineer", "Command", "Crewman" }
-- use = what the class has on its [Q] wheel. tool = what your hands do first (WarTools): "glass" binoculars, "eat", "drop" set something down, "treat"
-- somebody else, "build", "repair"; no tool = at once. item = the model in the hands (InspectModels). acts = what the binoculars can call.
-- max = how many of them a side can have (Alex, Dec 26: only the Assault has no limit; Jan 1: two crewmen). pact = the same thing with the Iron Pact's name.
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
		gear = { { "mg" }, { "ammo:mg", 400 }, { "tube" }, { "ammo:tube", 1 }, { "pistol" }, { "ammo:pistol", 45 }, { "Grenade", 1 }, { "HealthInjector", 2 }, { "CombatKnife" } },
		use = {}, own = { { name = "LAUNCHER", line = "Two shells, no more. A tank takes three hits: bring a friend" } } }, -- own = only words on his card
	Medic = { name = "MEDIC", max = 2, line = "Nobody dies on your watch.", hp = 100, look = "Support", refill = { id = "HealthInjector", max = 4, every = 20 }, -- a new injector every 20 s, four at most (Alex, Dec 26: not endless)
		gear = { { "rifle" }, { "ammo:rifle", 120 }, { "pistol" }, { "ammo:pistol", 45 }, { "HealthInjector", 4 }, { "Grenade", 1 }, { "CombatKnife" } },
		use = { { id = "treat", name = "MEDKIT", cd = 6, tool = "treat", item = "Bandage", sec = 1.5, line = "Heal the one in front of you" },
			{ id = "medbag", name = "MEDICAL BAG", cd = 60, tool = "drop", item = "Medkit", line = "Heals everyone near it" } } },
	Engineer = { name = "ENGINEER", max = 2, line = "Builds it, fixes it.", hp = 100, look = "Engineer",
		gear = { { "smg" }, { "ammo:smg", 200 }, { "pistol" }, { "ammo:pistol", 45 }, { "HealthInjector", 2 }, { "Grenade", 2 }, { "Shovel" } },
		use = { { id = "build", name = "BUILD", cd = 7, tool = "build", item = "Hammer", sec = 1.4, line = "Walls, barriers" },
			{ id = "turret", name = "TURRET", cd = 45, tool = "build", piece = "sentry", item = "Sentry", sec = 2, line = "Shoots by itself" },
			{ id = "mine", name = "AT MINE", cd = 20, tool = "drop", item = "ATMine", line = "Stops tanks" },
			{ id = "repair", name = "REPAIR", cd = 2, tool = "repair", item = "Hammer", sec = 1.6, line = "Vehicles, walls, the turret" } } },
	Command = { name = "COMMAND", max = 1, line = "The big guns listen to you.", hp = 100, look = "Command",
		gear = { { "smg" }, { "ammo:smg", 200 }, { "pistol" }, { "ammo:pistol", 45 }, { "Grenade", 1 }, { "HealthInjector", 2 }, { "CombatKnife" } },
		use = { { id = "glass", name = "BINOCULARS", cd = 0, tool = "glass", item = "Binocular", line = "Look at a place, call fire on it" } },
		acts = { { id = "artillery", name = "ARTILLERY", cd = 95, button = "LMB" }, { id = "strike", name = "AIR STRIKE", cd = 160, button = "RMB" } } },
	Crewman = { name = "CREWMAN", max = 2, line = "Brings the armour.", hp = 100, look = "Crewman",
		gear = { { "smg" }, { "ammo:smg", 200 }, { "pistol" }, { "ammo:pistol", 45 }, { "Grenade", 1 }, { "HealthInjector", 2 }, { "CombatKnife" } },
		-- (Jan 1 2027) six of them, light to heavy. Name and words come from the vehicle your own army has (classFor)
		use = { { id = "humvee", name = "HUMVEE", cd = 90 }, { id = "carrier", name = "AAV7", cd = 130 }, { id = "ifv", name = "BRADLEY", cd = 180 },
			{ id = "tank", name = "ABRAMS", cd = 260 }, { id = "heavy", name = "LEOPARD 2", cd = 340 }, { id = "rockets", name = "HIMARS", cd = 300 } } },
}
-- THE LAST BOAT (SwarmMode). Places in studs on the map of the Ward; time = seconds the bar needs; cap = how many of the dead at once
W.SWARM = {
	start = Vector3.new(-222, 1, 0), radius = 30, cap = 50, climb = 46, claw = 0.0016,
	lives = { base = 8, each = 4 }, -- for all players together
	sound = { horn = "9119077419", siren = "9039931258", metal = "9120253198", done = "9116630454", scream = "9125474863" },
	stages = {
		{ name = "THE UNDERPASS", at = Vector3.new(0, 0.5, 114), back = Vector3.new(-58, 0.5, 90), time = 70, go = "GET TO THE UNDERPASS", job = "Start the generator. Without light no boat finds the harbour.", done = "THE HARBOUR HAS LIGHT",
			props = { { "TK_Pump", Vector3.new(-9, 0, 6), 20 }, { "TK_WorkLight", Vector3.new(10, 0, 8), 150 }, { "TK_WorkLight", Vector3.new(-14, 0, -6), -40 } } },
		{ name = "THE HOSPITAL", at = Vector3.new(0, 0.5, -128), back = Vector3.new(-58, 0.5, -90), time = 90, go = "GET TO THE HOSPITAL", job = "Hold the yard while they carry the wounded out.", done = "THE WOUNDED ARE OUT",
			props = { { "SW_Stretcher", Vector3.new(-6, 0, 4), 15 }, { "SW_Stretcher", Vector3.new(-1, 0, 5), -8 }, { "SW_Stretcher", Vector3.new(5, 0, 3), 30 } } },
		{ name = "HARBOUR STREET", at = Vector3.new(112, 0.5, 0), back = Vector3.new(56, 0.5, 0), time = 95, go = "GET TO HARBOUR STREET", job = "Hold while they cut the barrier to the pier.", done = "THE WAY TO THE PIER IS OPEN", clears = true,
			props = { { "TK_Hedgehog", Vector3.new(42, 0, -9), 10 }, { "TK_Hedgehog", Vector3.new(43, 0, 0), 50 }, { "TK_Hedgehog", Vector3.new(42, 0, 9), -20 }, { "TK_Wire", Vector3.new(39, 0, -6), 90 }, { "TK_Wire", Vector3.new(39, 0, 6), 90 } } },
		{ name = "THE PIER", at = Vector3.new(246, 0.5, 0), back = Vector3.new(188, 0.5, 0), time = 110, radius = 34, boat = true, go = "GET TO THE PIER", job = "Keep the lamp on. The boat comes to the light.", done = "THE BOAT IS HERE", box = Vector3.new(-6, 0, 14),
			flags = Vector3.new(-2, 2, -24), props = { { "TK_WorkLight", Vector3.new(12, 0, 15), -90 }, { "TK_WorkLight", Vector3.new(12, 0, -26), -90 } } },
	},
	special = { { "Anom_Screamer", "Anom_Mukuro3" }, { "Anom_Brute", "Anom_Screamer", "Anom_Gaki" }, { "Anom_Brute", "Anom_Riot", "Anom_Hazmat", "Anom_Gaki" }, { "Anom_Brute", "Anom_Riot", "Anom_Firefighter", "Anom_Bride", "Anom_Gaki" } },
	boat = { dock = Vector3.new(276.4, -7.6, 0), wait = 45, leaveTime = 30, engine = "1493012080",
		come = { Vector3.new(560, 0, -560), Vector3.new(330, 0, -420), Vector3.new(276.4, 0, -190), Vector3.new(276.4, 0, 0) }, go = { Vector3.new(276.4, 0, 0), Vector3.new(282, 0, 120), Vector3.new(360, 0, 300), Vector3.new(640, 0, 460) } },
	wrecks = { { "TK_PlaneNose", Vector3.new(-96, 0, -168), -84 }, { "TK_PlaneTail", Vector3.new(-166, 0, -172), -97 }, { "TK_PlaneWing", Vector3.new(-128, 0, -146), 12 }, { "TK_WreckH", Vector3.new(104, 0, -172), 118 }, { "TK_WreckA", Vector3.new(332, -10.5, -62), 64 } },
}
function W.maxOf(id) -- how many of a class a side can have in this battle
	local b = W.on() and W.battle()
	return b and b.max and b.max[id] or W.CLASSES[id] and W.CLASSES[id].max
end
-- who rides what (VehicleData names). The Coalition: Sakura, the Federation, Jade Island. The Iron Pact: the Union, Dragon Nation, the Great Nation
W.PACT = { Union = true, Dragon = true, Great = true }
W.CALLS = { -- id -> { Coalition, Pact }
	humvee = { "TLN_HMV", "TLN_Tigr" }, carrier = { "TLN_AAV7", "TLN_BTR80" }, ifv = { "TLN_Bradley", "TLN_BMPT" }, tank = { "TLN_Abrams", "TLN_T80" }, heavy = { "TLN_Leopard", "TLN_T90" }, rockets = { "TLN_HIMARS", "TLN_Grad" },
	strike = { "TLN_Apache", "TLN_Hind" },
}
W.VEHICLE = { -- what the wheel says about them
	TLN_HMV = { "HUMVEE", "Eight seats, one roof gun" }, TLN_Tigr = { "TIGR", "Eight seats, one roof gun" },
	TLN_AAV7 = { "AAV7", "Ten marines, grenades and a heavy gun" }, TLN_LAV25 = { "LAV-25", "Six soldiers, a fast cannon" }, TLN_BTR80 = { "BTR-80A", "Eight soldiers, a fast cannon" },
	TLN_Bradley = { "BRADLEY", "Cannon, missiles, six soldiers" }, TLN_BMPT = { "BMPT", "Two cannons, four missiles" },
	TLN_Abrams = { "ABRAMS", "The big gun" }, TLN_T80 = { "T-80", "Low, fast and heavy" },
	TLN_Leopard = { "LEOPARD 2", "The thickest front there is" }, TLN_T90 = { "T-90M", "The thickest front there is" }, TLN_T14 = { "T-14 ARMATA", "The big gun" },
	TLN_HIMARS = { "HIMARS", "Six rockets from far behind" }, TLN_Grad = { "GRAD", "Forty rockets from far behind" },
}
-- which one it is for this army, in this battle
function W.vehicle(id, army)
	local c = W.CALLS[id or ""]
	if not c then return nil end
	local pact = W.PACT[army or ""] == true
	if id == "carrier" and (army == "Sakura" or army == "Jade") then return "TLN_LAV25" end
	local b = W.on() and W.battle()
	if id == "heavy" and pact and b and b.kind ~= "hold" then return "TLN_T14" end -- where the Pact attacks, it brings the Armata
	return c[pact and 2 or 1]
end
-- the voices on the radio: the guns behind your start and the gunship
W.RADIO = {
	Sakura = { guns = "KAEDE BATTERY", air = "RAIJIN 1-1" }, Federation = { guns = "ANVIL BATTERY", air = "LONGBOW 2-1" }, Jade = { guns = "HERON BATTERY", air = "HERON 3-1" },
	Union = { guns = "MOLOT BATTERY", air = "KROKODIL 1" }, Dragon = { guns = "RED RIVER BATTERY", air = "SKY DRAGON 1" }, Great = { guns = "BAMBOO BATTERY", air = "STORK 1" },
}
-- the class with the names your own army uses (the card and the wheel read it)
local named = {}
function W.classFor(id, army)
	local c = W.CLASSES[id or ""]
	if not c then return c end
	local light = W.light(army) -- no tanks for this side in this battle
	local pact = W.PACT[army or ""] == true
	if not army then return c end
	local b = W.on() and W.battle()
	local key = c.name .. tostring(army) .. (light and "L" or "") .. (b and b.kind or "")
	if named[key] then return named[key] end
	local n, change = table.clone(c), light
	n.use = {}
	for i, u in ipairs(c.use or {}) do
		n.use[i] = u
		local v = W.CALLS[u.id] and W.vehicle(u.id, army)
		if v then
			n.use[i] = table.clone(u)
			n.use[i].veh, n.use[i].name, n.use[i].line = v, W.VEHICLE[v] and W.VEHICLE[v][1] or u.name, W.VEHICLE[v] and W.VEHICLE[v][2] or u.line
			change = true
		end
	end
	if b and b.noAir and c.acts then n.acts = {} for _, a in ipairs(c.acts) do if a.id ~= "strike" then table.insert(n.acts, a) end end change = true end -- no aircraft tonight
	if b and b.kind == "swarm" and id == "Command" then -- no guns, no aircraft: the soldiers are what he has tonight
		n.acts, n.line, change = nil, "Every soldier listens to you. Hold [V].", true
		n.use = { W.ability("Assault", "ammobox"), W.ability("Medic", "medbag") }
	end
	if light then for i = #n.use, 1, -1 do if W.ARMOUR[n.use[i].id] then table.remove(n.use, i) end end end
	named[key] = change and n or c
	return named[key]
end
W.ARMOUR = { carrier = true, ifv = true, tank = true, heavy = true, rockets = true }
function W.light(army)
	local b = W.on() and W.battle()
	return b ~= nil and b ~= false and b.armour ~= nil and W.sideOf(b, army) ~= nil and W.sideOf(b, army) ~= b.armour
end
-- an ability of a class by its id: what its tools do and what the binoculars can call
function W.ability(class, id)
	local c = W.CLASSES[class or ""]
	local b = class == "Command" and W.on() and W.battle()
	if b and b.kind == "swarm" then c = W.classFor(class, "Union") end
	for _, list in ipairs(c and { c.use, c.acts or {} } or {}) do for _, u in ipairs(list) do if u.id == id then return u end end end
	return nil
end
W.BAG = { heal = 6, time = 30 } -- the medical bag: health per second, how long it lasts
-- the launcher against vehicles: the share of a full hull one direct hit takes (Alex, Dec 26: three hits at least for a tank, four from the front, so one Heavy with his two shells never kills one alone). One shell in the tube, one more on the back
W.NO_REFILL = { Round84 = true, RocketPG7 = true, ["ammo:tube"] = true } -- no box, crate or class tool ever gives these back: only a new life does (Alex, Dec 26)
-- (Jan 1 2027) the share is what a shell does that went THROUGH (ArmourData); one that did not takes HELD of it. class = a share of its own
W.LAUNCHER = { front = 0.34, side = 0.34, rear = 0.34, light = 0.6, air = 1, heat = 600, held = 0.18, class = { CARRIER = 0.55, IFV = 0.45, ROCKETS = 0.7 } }
-- how long marked enemies keep their red outline: the more at once, the shorter (Alex, Dec 26)
local MARKED = { 15, 14, 13, 12, 10 }
function W.markTime(n) return MARKED[math.clamp(n, 1, #MARKED)] end
function W.markRest(n) return 15 + 3 * (math.max(1, n) - 1) end -- and how long until you can mark again: 15 s, 3 more for every enemy after the first
W.HEAL = 0.6             -- an injector gives 60, not 100
W.BUILD = {              -- what the engineer can put up (ServerStorage template, health)
	{ id = "barrier", name = "BARRIER", model = "AK_Barrier", hp = 450 },
	{ id = "wall", name = "WALL", model = "LK_Hesco", hp = 900 },
	-- (EngineerKit: the TURRET tool) one each. lock = seconds on somebody before it fires, cone = degrees to each side, spread in degrees; the hammer refills it
	{ id = "sentry", name = "SENTRY GUN", model = "ENG_Sentry", hp = 480, turret = true, rounds = 150, range = 110, cone = 65, lock = 0.75, spread = 1.3, damage = 11, damageStory = 26 },
}
W.BUILD_MAX = 4
W.VEHICLE_HP = { TLN_HMV = 1400, TLN_IFV = 3200 }

W.CLEAN = true           -- clean streets in every mode (Alex, Dec 26): a free lane for tanks, few cars, two burnt out wrecks beside the road, barricades along the roadside
W.RADIUS = 28            -- studs around a point that count
W.CAPTURE = 0.045        -- per second and person more than the other side (three at most)
W.HOLD_GOAL = 200        -- points to win: 1 per kill, 1 every 4 s for each place you hold
W.HOLD_TIME = 15 * 60
-- Invasion: a death costs your side one ticket. Every BLEED seconds the defenders lose one for each place the attackers hold, twice that for all three
W.INVASION = { time = 25 * 60, bleed = 8, bonus = 20, attack = 0.7, defend = 1.3, guns = 60 } -- bonus = tickets for each place taken the first time. attack, defend = how fast each side takes a place. guns = seconds until the turret of a held place stands again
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

-- (ak12m 1) Jan 2 2027

-- (swarm 1) Jan 2 2027

-- (swarm 2) Jan 2 2027
