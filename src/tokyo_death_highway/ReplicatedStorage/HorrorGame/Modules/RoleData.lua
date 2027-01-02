--!nocheck
-- RoleData (shared, all three places) - Nov 27 2026, nations Dec 25 2026
-- The squad layer of the Sanctuary:
--   * NATIONS (R.CLASSES, in the order of R.CLASS_ORDER): Sakura, Federation, Union, Dragon, Great, Jade and the Noobians (key "Yomikawa": the people of the town, no soldiers).
--     An army has the seven classes of the WAR mode, with its own guns, uniform and perk (NationPerk). The townspeople have the spells.
--     Picked in the lobby (NationRoster), used in the Highway and the Ward. Guns are lent: they go back when you get home.
--     A class opens with Survivor Rank, the same rank in every nation. Saved in the WardSecrets profile as prof.ext.role ("Union_Recon").
--     mult: damage by kind (gun, melee, spell, explosive), heal, revive, heat, xp. use = the tools on the two keys, acts = what the
--     binoculars can call (WarConfig.CLASSES, own waiting times here). bonus = the lines on the card.
--   * RATION: the Daily Ration Drop ladder (prof.ext.ration = { day, streak }).
--   * SHOUTS: the shout / emote wheel (hold V).
local War = require(script.Parent:WaitForChild("WarConfig"))
local R = {}
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

---------------------------------------------------------------------------------------- the seven classes of an army
local WORDS = { mine = "Goes off under the dead", treat = "Heal the one in front of you" } -- where the war says something that is only true in the war
local function tool(cls, id, cd)
	local u = War.ability(cls, id)
	local t = {}
	for k, v in pairs(u or {}) do t[k] = v end
	t.cd = cd or t.cd
	t.line = WORDS[id] or t.line
	return t
end
local RALLY = { id = "rally", name = "RALLY", cd = 60, line = "+20% damage near you, 15 s" }
local function quiet(t) t.quiet = true return t end -- on the wheel, not on the card
-- (Alex, Dec 26 2026) the class system of the WAR mode, ported: guns, launcher, pistol, grenades, injectors, tools and their waiting times come out of
-- WarConfig.CLASSES, so a change there changes both. Here: the rank it opens with, the bonus, and slower big calls (nobody else shares them).
-- What is left of the ammo, grenades and injectors goes back when you get home (RosterService)
local SLOW = { humvee = 180, carrier = 220, ifv = 300, tank = 420, heavy = 540, rockets = 480, artillery = 120, strike = 210 }
local KIT = {
	Assault  = { rank = 1, mult = { gun = 1.12 }, bonus = { "Gun damage +12%" } },
	Medic    = { rank = 2, mult = { heal = 1.5, revive = 2 }, aura = { radius = 16, hps = 1 }, bonus = { "Healing +50%. People near you heal slowly" } },
	Recon    = { rank = 3, mult = {}, seen = 0.8, bonus = { "Enemies notice you later" } },
	Heavy    = { rank = 5, mult = { explosive = 1.25 }, guard = 0.15, slow = 0.93, bonus = { "Takes 15% less damage" }, own = { { name = "LAUNCHER", line = "Two shells for the whole trip" } } },
	Engineer = { rank = 6, mult = { explosive = 1.5 }, bonus = { "Explosions +50%" } },
	Crewman  = { rank = 8, mult = { gun = 1.06 }, bonus = { "Gun damage +6%" }, plus = { quiet(tool("Engineer", "repair")) } },
	Command  = { rank = 10, mult = {}, bonus = {}, plus = { RALLY } },
}
for cls, k in pairs(KIT) do
	local w = War.CLASSES[cls]
	k.more, k.issue, k.use, k.refill = {}, {}, {}, w.refill
	for i, e in ipairs(w.gear) do
		local id, n = e[1], e[2]
		if i == 1 then k.gun = id
		elseif id == "ammo:" .. k.gun then k.ammo = n
		elseif id == "ammo:tube" then table.insert(k.issue, { id, n + 1 }) -- (there one more is in the tube)
		elseif id == "pistol" or id == "tube" or id == "Shovel" then table.insert(k.more, id)
		elseif n and not id:find("^ammo:") then table.insert(k.issue, { id, n }) end
	end
	for _, u in ipairs(w.use) do table.insert(k.use, tool(cls, u.id, SLOW[u.id])) end
	for _, u in ipairs(k.plus or {}) do table.insert(k.use, u) end
	if w.acts then k.acts = {} for _, u in ipairs(w.acts) do table.insert(k.acts, tool(cls, u.id, SLOW[u.id])) end end
end
-- the Iron Pact's crewmen call their own machines
local function named(list, army)
	local t = {}
	for i, u in ipairs(list or {}) do
		t[i] = u
		local v = War.CALLS[u.id] and u.id ~= "strike" and War.vehicle(u.id, army)
		if v and War.VEHICLE[v] then t[i] = table.clone(u) t[i].veh, t[i].name, t[i].line = v, War.VEHICLE[v][1], War.VEHICLE[v][2] end
		if u.pact and War.PACT[army] then t[i] = table.clone(u) for k, v in pairs(u.pact) do t[i][k] = v end end
	end
	return t
end
-- guns that never leave their owner are not lent: the Union's scouts get the Vityaz here (in WAR they keep the AS VAL)
local LEND = { ASVAL = "PP19" }

---------------------------------------------------------------------------------------- nations
R.CLASSES = {
	Sakura     = { name = "SAKURA COUNTRY",   short = "SAKURA",     jp = "桜国",     color = rgb(226, 150, 160), line = "This is their home. They hold it street by street.", army = true },
	Federation = { name = "THE FEDERATION",   short = "FEDERATION", jp = "連邦",     color = rgb(110, 160, 214), line = "Marines from across the sea. They came to help.", army = true },
	Union      = { name = "THE UNION",        short = "UNION",      jp = "同盟",     color = rgb(206, 72, 60),   line = "They landed as the enemy. These ones threw their orders away.", army = true },
	Dragon     = { name = "DRAGON NATION",    short = "DRAGON",     jp = "竜国",     color = rgb(222, 160, 60),  line = "Sent to win a war. They saw the dead and changed sides.", army = true },
	Great      = { name = "THE GREAT NATION", short = "GREAT",      jp = "大国",     color = rgb(126, 160, 96),  line = "They did not come to invade. They came to keep a promise.", army = true },
	Jade       = { name = "JADE ISLAND",      short = "JADE",       jp = "翡翠島",   color = rgb(92, 178, 160),  line = "A small island with good machines and long nights.", army = true },
	Yomikawa   = { name = "THE NOOBIANS",     short = "NOOBIAN",   jp = "夜見川",   color = rgb(170, 142, 220), line = "The people of Yomikawa. Not one of them is a soldier." },
}
R.CLASS_ORDER = { "Sakura", "Federation", "Union", "Dragon", "Great", "Jade", "Yomikawa" }

R.ROLES = {}
for _, key in ipairs(R.CLASS_ORDER) do
	local n = R.CLASSES[key]
	n.mult, n.perks, n.roles = {}, {}, {}
	if n.army then
		for i, cls in ipairs(War.CLASS_ORDER) do
			local k, w = KIT[cls], War.CLASSES[cls]
			local id = key .. "_" .. cls
			R.ROLES[id] = { id = id, class = key, nation = key, army = key, cls = cls, look = cls == "Medic" and "Support" or cls, base = i == 1, rank = k.rank, name = w.name, full = n.short .. " " .. w.name, color = n.color, line = w.line,
				mult = k.mult, bonus = k.bonus, use = named(k.use, key), own = k.own, more = k.more, refill = k.refill, acts = k.acts, aura = k.aura, guard = k.guard, slow = k.slow, seen = k.seen, gun = k.gun, ammo = k.ammo, issue = k.issue or {}, actions = {}, perks = {} }
			table.insert(n.roles, id)
		end
		n.base = key .. "_Assault"
	end
end

-- the people of the town: your own clothes, and what you do with your hands
local OFUDA = CFrame.new(0, -0.2, -0.75) * CFrame.Angles(math.rad(-90), 0, 0)
local TOWN = {
	{ id = "Civilian", name = "CIVILIAN", rank = 1, line = "A pistol and a will to live.", mult = { xp = 1.1 }, loan = { { "USP", 1 } }, gunId = "USP", issue = { { "Ammo9mm", 30 } }, bonus = { "Raid XP +10% more" },
		use = { tool("Assault", "ration", 60) } },
	{ id = "DevilCleanser", name = "DEVIL CLEANSER", rank = 1, line = "One paper charm to begin with.", mult = { spell = 1.25, gun = 0.85 }, prop = { "SpellAssets", "SK_Ofuda", OFUDA, 1 }, bonus = { "Spells +25%, guns -15%" },
		use = { { id = "purify", name = "PURIFY", cd = 120, line = "+20 Kegare" } } },
	{ id = "ShrineMaiden", name = "SHRINE MAIDEN", rank = 3, line = "Her bells keep people alive.", mult = { spell = 1.25, gun = 0.85, heal = 1.25, revive = 1.6 }, aura = { radius = 14, hps = 0.6 }, prop = { "SpellAssets", "SK_Ofuda", OFUDA, 1 },
		bonus = { "Spells and healing +25%, guns -15%" }, use = { { id = "blessing", name = "BLESSING", cd = 45, line = "Heals everyone near you" } } },
	{ id = "MartialArtist", name = "MARTIAL ARTIST", rank = 3, line = "Breaks the dead by hand.", mult = { melee = 1.6, gun = 0.85 }, bonus = { "Melee +60%, guns -15%." },
		use = { { id = "focus", name = "FOCUS", cd = 75, line = "Blows hit 35% harder for 12 s" }, tool("Assault", "ration", 60) } },
	{ id = "TalismanUser", name = "TALISMAN USER", rank = 6, line = "Writes faster than they rise.", mult = { spell = 1.5, gun = 0.85 }, prop = { "SpellAssets", "SK_Ofuda", OFUDA, 1.25 }, bonus = { "Spells +50%, guns -15%" },
		use = { { id = "purify", name = "PURIFY", cd = 75, line = "+20 Kegare" } } },
	{ id = "Doctor", name = "DOCTOR", rank = 6, line = "The last one at the hospital.", mult = { heal = 1.75, revive = 2, xp = 1.1 }, loan = { { "USP", 1 } }, gunId = "USP", issue = { { "Ammo9mm", 30 }, { "HealthInjector", 1 } }, bonus = { "Healing +75%" },
		use = { tool("Medic", "treat", 6), tool("Medic", "medbag", 80) } },
	{ id = "Exorcist", name = "EXORCIST", rank = 10, line = "Prayer beads and bare hands.", mult = { spell = 1.25, melee = 1.3, gun = 0.85 }, bonus = { "Spells +25%, melee +30%, guns -15%" },
		use = { { id = "focus", name = "FOCUS", cd = 75, line = "Blows hit 35% harder for 12 s" }, { id = "purify", name = "PURIFY", cd = 120, line = "+20 Kegare" } } },
}
do
	local n = R.CLASSES.Yomikawa
	for i, r in ipairs(TOWN) do
		r.class, r.nation, r.base, r.full, r.color, r.actions, r.perks, r.issue = "Yomikawa", "Yomikawa", i == 1, "NOOBIAN " .. r.name, n.color, {}, {}, r.issue or {}
		r.look = r.id
		R.ROLES[r.id] = r
		table.insert(n.roles, r.id)
	end
	n.base = "Civilian"
end
R.DEFAULT = "Sakura_Assault"
-- what people had picked before Dec 25
R.ALIASES = { Signaller = "Sakura_Command", Soldier = "Sakura_Assault", Officer = "Sakura_Assault", Medic = "Sakura_Medic", Command = "Sakura_Command", Engineer = "Sakura_Engineer" }

-- the inner ring of the shout wheel is empty now: tools sit on their own keys
R.ACTIONS = {}
R.RALLY = { radius = 30, time = 15, mult = 1.2, heal = 10 }

function R.resolve(id)
	if type(id) ~= "string" then return nil end
	id = R.ALIASES[id] or id
	return R.ROLES[id] and id or nil
end
function R.valid(id) return type(id) == "string" and R.ROLES[id] ~= nil end
function R.get(id) return R.ROLES[R.resolve(id) or R.DEFAULT] end
function R.classOf(id) local r = R.ROLES[id or ""] return r and R.CLASSES[r.class] end
-- the first class of a nation (where a player lands if a class is still locked)
function R.baseOf(id) local c = R.classOf(id) return (c and c.base) or R.DEFAULT end
function R.unlocked(id, rank, forceUnlocked)
	local r = R.ROLES[id or ""]
	if not r then return false end
	if forceUnlocked == true then return true end
	return (tonumber(rank) or 1) >= (r.rank or 1)
end
function R.mult(id, kind)
	local r = R.ROLES[id or ""]
	local m = r and r.mult[kind] or 1
	if kind == "xp" and r and r.nation == "Yomikawa" then m *= 1.1 end
	return m
end
-- a tool by its id: what the two keys do and what the binoculars can call
function R.ability(id, what)
	local r = R.ROLES[id or ""]
	for _, list in ipairs(r and { r.use or {}, r.acts or {} } or {}) do for _, u in ipairs(list) do if u.id == what then return u end end end
	return nil
end
-- the gun of a class, lent for the trip (get = ItemRegistry.get)
function R.gunOf(id, get)
	local r = R.ROLES[id or ""]
	if not r then return nil end
	if not r.army then return r.gunId end
	local g = War.item(r.army, r.gun, get)
	return LEND[g] and get(LEND[g]) and LEND[g] or g
end
function R.loanList(id, get)
	local r = R.ROLES[id or ""]
	if not r then return {} end
	if not r.army then return r.loan or {} end
	local g = R.gunOf(id, get)
	local out = g and { { g, 1 } } or {}
	for _, k in ipairs(r.more or {}) do
		local x = (k == "pistol" or k == "tube") and War.item(r.army, k, get) or k
		if x and get(x) and x ~= g then table.insert(out, { x, 1 }) end
	end
	return out
end
-- what the soldiers of a nation carry besides the gun, for the card
function R.moreOf(id, get)
	local out = {}
	for i, e in ipairs(R.loanList(id, get)) do if i > 1 then out[#out + 1] = e[1] end end
	return out
end
function R.issueList(id, get)
	local r = R.ROLES[id or ""]
	local out = {}
	if not r then return out end
	if r.army then
		local g = R.gunOf(id, get)
		local d = g and get(g)
		if d and d.ammoId then table.insert(out, { d.ammoId, r.ammo or 60 }) end
	end
	local seen = {}
	for _, e in ipairs(r.issue or {}) do table.insert(out, e[1] == "ammo:tube" and { War.item(r.army, e[1], get) or "Round84", e[2] } or e) end
	if r.army then -- rounds for the pistol
		local x = War.item(r.army, "pistol", get)
		local d = x and get(x)
		if d and d.ammoId then table.insert(out, { d.ammoId, 45 }) end
	end
	return out
end

---------------------------------------------------------------------------------------- ration
-- one claim a day (UTC day, Progression.today); miss a day and the ladder starts again at 1;
-- after day 7 it starts over
R.RATION = {
	{ yen = 400, text = "¥400" },
	{ items = { { "Ammo9mm", 36 } }, text = "36 × 9MM" },
	{ yen = 800, items = { { "AmmoShotgun", 8 } }, text = "¥800 + 8 SHELLS" },
	{ items = { { "Grenade", 2 } }, text = "2 GRENADES" },
	{ yen = 600, items = { { "AmmoRifle", 60 } }, text = "60 × 5.56 + ¥600" },
	{ yen = 1000, items = { { "Grenade", 3 } }, text = "3 GRENADES + ¥1,000" },
	{ yen = 2000, items = { { "HealthInjector", 2 } }, text = "2 INJECTORS + ¥2,000" },
}
function R.nextStreak(saved, today)
	saved = type(saved) == "table" and saved or {}
	local last, streak = tonumber(saved.day) or 0, tonumber(saved.streak) or 0
	if last == today then return nil end
	if last == today - 1 and streak >= 1 then return streak % #R.RATION + 1 end
	return 1
end

---------------------------------------------------------------------------------------- shouts
R.SHOUTS = {
	{ id = "FollowMe", label = "FOLLOW ME", say = "Follow me!", anim = "rbxassetid://128853357", mark = "self", color = rgb(255, 196, 70) },
	{ id = "Salute", label = "SALUTE", anim = "Player/Salute" },
	{ id = "Point", label = "POINT", say = "There!", anim = "rbxassetid://128853357", mark = "aim", color = rgb(232, 224, 210) },
	{ id = "Cheer", label = "CHEER", say = "Banzai!", anim = "rbxassetid://129423030" },
	{ id = "Help", label = "HELP!", say = "Help!", mark = "self", color = rgb(226, 64, 52) },
	{ id = "Wave", label = "WAVE", say = "Oi!", anim = "rbxassetid://128777973" },
	{ id = "Thanks", label = "THANKS", say = "Thanks!", anim = "Player/Salute" },
	{ id = "Hold", label = "HOLD HERE", say = "Hold here!", mark = "self", color = rgb(110, 190, 220) },
	{ id = "HoldFire", label = "STAY QUIET", say = "Quiet!" },
	{ id = "FallBack", label = "FALL BACK", say = "Fall back!", mark = "self", color = rgb(226, 140, 52) },
	{ id = "Ride", label = "GET IN", say = "Get in!", mark = "self", color = rgb(232, 224, 210) },
	-- (Jan 1 2027) aim = it goes to the place you look at
	{ id = "Attack", label = "ATTACK", say = "Take that place!", anim = "rbxassetid://128853357", mark = "aim", aim = true, color = rgb(226, 64, 52) },
	{ id = "Defend", label = "DEFEND", say = "Hold that place!", anim = "rbxassetid://128853357", mark = "aim", aim = true, color = rgb(110, 190, 220) },
	{ id = "Suppress", label = "COVER FIRE", say = "Keep their heads down!", anim = "rbxassetid://128853357", mark = "aim", aim = true, color = rgb(226, 140, 52) },
	{ id = "Grenade", label = "GRENADE", say = "Grenade, over there!", mark = "aim", aim = true, color = rgb(226, 140, 52) },
	{ id = "Smoke", label = "SMOKE", say = "Smoke, over there!", mark = "aim", aim = true, color = rgb(232, 224, 210) },
	{ id = "AntiTank", label = "HIT THE TANK", say = "Launcher, on that one!", mark = "aim", aim = true, color = rgb(226, 64, 52) },
	{ id = "Spread", label = "SPREAD OUT", say = "Spread out!" },
	{ id = "Regroup", label = "REGROUP", say = "On me!", mark = "self", color = rgb(255, 196, 70) },
	{ id = "GetOut", label = "GET OUT", say = "Everybody out!" },
	{ id = "ManGun", label = "TAKE THE GUN", say = "Get on the gun!", aim = true },
	{ id = "Drive", label = "DRIVE", say = "You drive!" },
}
-- the two pages of the [V] wheel (SquadClient)
R.SHOUT_PAGES = {
	{ name = "ORDERS", "FollowMe", "Attack", "Defend", "Hold", "Suppress", "Grenade", "Smoke", "AntiTank", "Help", "FallBack", "Spread", "Point" },
	{ name = "VEHICLES AND SIGNS", "Ride", "GetOut", "ManGun", "Drive", "Regroup", "HoldFire", "Salute", "Wave", "Cheer", "Thanks" },
}
R.SHOUT_BY_ID = {}
for _, s in ipairs(R.SHOUTS) do R.SHOUT_BY_ID[s.id] = s end
R.SHOUT_RANGE = 160
R.MARK_TIME = 8

---------------------------------------------------------------------------------------- records / feed
R.FEED_TOPIC = "TLN_WardFeed_v1"
R.RECORDS = {
	{ key = "XP", store = "TLN_Records_XP_v1", title = "SURVIVOR RANK", jp = "階級", unit = "XP" },
	{ key = "Extracts", store = "TLN_Records_Extracts_v1", title = "EXTRACTIONS", jp = "脱出", unit = "" },
	{ key = "Kills", store = "TLN_Records_Kills_v1", title = "KILLS", jp = "討伐", unit = "" },
}

return R

-- (calls 1) Dec 25 2026

-- (no heat 1) Dec 26 2026

-- (kit 1) Dec 26 2026

-- (kit 2) Dec 26 2026

-- (kit 3) Dec 26 2026

-- (orders 2) Jan 1 2027

-- (steel 1) Jan 1 2027

-- (guns 5) Jan 2 2027
