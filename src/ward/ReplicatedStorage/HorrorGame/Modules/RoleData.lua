--!nocheck
-- RoleData (shared, both places) - Nov 27 2026
-- The Sanctuary's squad layer (Guts & Blackpowder's classes, cheers and officer morale):
--   * CLASSES: three - SOLDIER, DEVIL CLEANSER, CIVILIAN. Each is a role of its own (the base class,
--     open from rank 1) with three specialisations that unlock with Survivor Rank (3 / 6 / 10).
--     Picked at the Barracks duty roster before deploying. A role's perks = its class's perks + its
--     own; real effects in the ward through _G.TLN_RoleMult(player, kind) (RosterService), plus
--     role actions on the shout wheel. Saved in the WardSecrets profile as prof.ext.role.
--   * RATION: the Daily Ration Drop ladder (prof.ext.ration = { day, streak }).
--   * SHOUTS: the shout / emote wheel (hold V).
local R = {}
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

---------------------------------------------------------------------------------------- classes
-- mult: damage dealt by kind (gun, melee, spell, explosive), heal = healing items, revive = the
-- health a revived squadmate gets back (x), heat = Heat gained from melee, xp = raid XP.
-- issue: extra field issue at deployment. loan: issued at deployment, taken back at extraction.
R.CLASSES = {
	Soldier = {
		name = "SOLDIER", jp = "兵士", color = rgb(176, 168, 120),
		blurb = "JGSDF, 3rd Platoon. Everyone in uniform draws a service rifle from the armoury and shoots straighter.",
		perks = { "Issued an M4 + 60 rounds every raid (returned at extraction)", "Firearm damage +10%" },
		mult = { gun = 1.1 }, loan = { { "M4", 1 } }, issue = { { "AmmoRifle", 60 } },
		base = "Soldier", roles = { "Officer", "Medic", "Command" },
	},
	DevilCleanser = {
		name = "DEVIL CLEANSER", jp = "祓い師", color = rgb(150, 120, 230),
		blurb = "Trained at the Sanctuary's shrine. Onmyodo hits harder in these hands; guns feel wrong in them.",
		perks = { "Spell damage +25%", "Firearm damage -15%" },
		mult = { spell = 1.25, gun = 0.85 },
		base = "DevilCleanser", roles = { "ShrineMaiden", "TalismanUser", "Exorcist" },
	},
	Civilian = {
		name = "CIVILIAN", jp = "民間人", color = rgb(226, 150, 80),
		blurb = "No uniform, no rites - just people of Shimokawa who learned to survive it. They learn fast.",
		perks = { "Raid XP +10%" },
		mult = { xp = 1.1 },
		base = "Civilian", roles = { "MartialArtist", "Doctor", "Engineer" },
	},
}
R.CLASS_ORDER = { "Soldier", "DevilCleanser", "Civilian" }

---------------------------------------------------------------------------------------- roles
-- the base classes and their specialisations; base = true for a class's own role (rank 1, the class
-- perks only); actions: ids in R.ACTIONS (the wheel's inner ring); aura: squad regen
R.ROLES = {
	Soldier = {
		class = "Soldier", base = true, name = "SOLDIER", jp = "兵士", rank = 1, color = rgb(176, 168, 120),
		blurb = "A rifleman of the 3rd Platoon. Earn your stripes in the ward and the platoon will train you up.",
		perks = {}, mult = {}, actions = {},
	},
	DevilCleanser = {
		class = "DevilCleanser", base = true, name = "DEVIL CLEANSER", jp = "祓い師", rank = 1, color = rgb(150, 120, 230),
		blurb = "A novice of the shrine: one ofuda, one stone, and the will to use them. The rites come with rank.",
		perks = {}, mult = {}, actions = {},
	},
	Civilian = {
		class = "Civilian", base = true, name = "CIVILIAN", jp = "民間人", rank = 1, color = rgb(226, 150, 80),
		blurb = "A knife and a green herb. Every survivor starts here - the ward teaches the rest.",
		perks = {}, mult = {}, actions = {},
	},
	Officer = {
		class = "Soldier", name = "OFFICER", jp = "将校", rank = 3, color = rgb(214, 190, 110),
		blurb = "Leads the line from the front. Keeps the squad fed with ammunition and its nerve steady.",
		perks = { "Rally: squad within 30 studs +20% damage for 15 s", "Resupply: ammo from the webbing", "Firearm damage +5% more" },
		mult = { gun = 1.05 }, actions = { "Rally", "Resupply" },
	},
	Medic = {
		class = "Soldier", name = "MEDIC", jp = "衛生兵", rank = 6, color = rgb(120, 200, 140),
		blurb = "Combat medic. Every heal goes further, and the squad around you keeps patching itself up.",
		perks = { "Healing items +50%", "Revived squadmates get 70% health (not 35%)", "Squad near you regenerates" },
		mult = { heal = 1.5, revive = 2 }, aura = { radius = 16, hps = 1 }, actions = { "Triage" },
		issue = { { "GreenHerb", 1 } },
	},
	Command = {
		class = "Soldier", name = "COMMAND", jp = "指揮官", rank = 10, color = rgb(110, 190, 220),
		blurb = "Leads from the radio: calls the Raijin gunship onto the horde and a Humvee to the road.",
		perks = { "Radio the Raijin gunship onto your position", "Radio a Humvee to the nearest road" },
		mult = {}, actions = { "Gunship", "Humvee" },
	},
	ShrineMaiden = {
		class = "DevilCleanser", name = "SHRINE MAIDEN", jp = "巫女", rank = 3, color = rgb(232, 96, 110),
		blurb = "A miko of the Sanctuary. Her blessing keeps the squad alive while the dead are cleansed.",
		perks = { "Blessing: heal the squad near you", "Healing items +25%", "Squad near you regenerates (slowly)" },
		mult = { heal = 1.25, revive = 1.6 }, aura = { radius = 14, hps = 0.6 }, actions = { "Blessing" },
	},
	TalismanUser = {
		class = "DevilCleanser", name = "TALISMAN USER", jp = "札使い", rank = 6, color = rgb(176, 130, 255),
		blurb = "Writes ofuda faster than the dead can rise. The strongest spells in the ward.",
		perks = { "Spell damage +20% more (+50% in all)", "Purify: draw 20 Kegare out of the ward" },
		mult = { spell = 1.2 }, actions = { "Purify" },
	},
	Exorcist = {
		class = "DevilCleanser", name = "EXORCIST", jp = "退魔師", rank = 10, color = rgb(120, 110, 220),
		blurb = "Prayer beads and bare hands. Drives the Kegare out of the dead up close.",
		perks = { "Melee damage +30%", "Heat builds 25% faster", "Focus: Heat to full" },
		mult = { melee = 1.3, heat = 1.25 }, actions = { "Focus" },
	},
	MartialArtist = {
		class = "Civilian", name = "MARTIAL ARTIST", jp = "武道家", rank = 3, color = rgb(226, 96, 64),
		blurb = "Fists, kicks and a tactical axe. Closes the distance and breaks the dead by hand.",
		perks = { "Melee damage +60%", "Heat builds 50% faster", "Firearm damage -15%" },
		mult = { melee = 1.6, heat = 1.5, gun = 0.85 }, actions = { "Focus" },
	},
	Engineer = {
		class = "Civilian", name = "ENGINEER", jp = "技師", rank = 10, color = rgb(230, 170, 60),
		blurb = "Site engineer. Blows things up properly and walls the dead out with sandbags.",
		perks = { "Explosive damage +50%", "2 extra grenades each raid", "Barricade: sandbag walls (3 at a time)" },
		mult = { explosive = 1.5 }, issue = { { "Grenade", 2 } }, actions = { "Barricade" },
	},
	Doctor = {
		class = "Civilian", name = "DOCTOR", jp = "医師", rank = 6, color = rgb(140, 210, 220),
		blurb = "Shimokawa General's last doctor. The strongest medicine in the ward, and steady hands.",
		perks = { "Healing items +75%", "Revived squadmates get 70% health", "Triage: heal you and the squad near you" },
		mult = { heal = 1.75, revive = 2 }, actions = { "Triage" },
	},
}
R.DEFAULT = "Soldier"
-- saves from the first roster (Nov 27 morning)
R.ALIASES = { Signaller = "Command" }

-- role actions: cd = seconds; ward = only works in the ward
R.ACTIONS = {
	Focus = { label = "FOCUS", cd = 75, ward = false, text = "Heat to full" },
	Triage = { label = "TRIAGE", cd = 50, ward = true, text = "Heal you and the squad near you" },
	Blessing = { label = "BLESSING", cd = 45, ward = true, text = "Heal the squad near you" },
	Resupply = { label = "RESUPPLY", cd = 150, ward = true, text = "Ammo from your webbing" },
	Purify = { label = "PURIFY", cd = 90, ward = true, text = "+20 Kegare" },
	Barricade = { label = "BARRICADE", cd = 20, ward = true, text = "Sandbag wall ahead of you" },
	Rally = { label = "RALLY", cd = 60, ward = false, text = "+20% damage to the squad near you" },
	Gunship = { label = "GUNSHIP", cd = 480, ward = true, text = "Raijin 1-1 on your position" },
	Humvee = { label = "HUMVEE", cd = 360, ward = true, text = "A Humvee to the nearest road" },
}
R.RALLY = { radius = 30, time = 15, mult = 1.2, heal = 10 }

function R.resolve(id)
	if type(id) ~= "string" then return nil end
	id = R.ALIASES[id] or id
	return R.ROLES[id] and id or nil
end
function R.valid(id) return type(id) == "string" and R.ROLES[id] ~= nil end
function R.get(id) return R.ROLES[R.resolve(id) or R.DEFAULT] end
function R.classOf(id) local r = R.ROLES[id or ""] return r and R.CLASSES[r.class] end
-- the base role of a role's class (where a player lands if a specialisation is still locked)
function R.baseOf(id) local c = R.classOf(id) return (c and c.base) or R.DEFAULT end
function R.unlocked(id, rank, forceUnlocked)
	local r = R.ROLES[id or ""]
	if not r then return false end
	if forceUnlocked == true then return true end
	return (tonumber(rank) or 1) >= (r.rank or 1)
end
-- class x role multiplier
function R.mult(id, kind)
	local r = R.ROLES[id or ""]
	if not r then return 1 end
	local c = R.CLASSES[r.class]
	return ((c and c.mult[kind]) or 1) * (r.mult[kind] or 1)
end
local function both(id, key)
	local r = R.ROLES[id or ""]
	local out = {}
	if not r then return out end
	local c = R.CLASSES[r.class]
	for _, e in ipairs(c and c[key] or {}) do table.insert(out, e) end
	for _, e in ipairs(r[key] or {}) do table.insert(out, e) end
	return out
end
function R.issueList(id) return both(id, "issue") end
function R.loanList(id) return both(id, "loan") end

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
	{ id = "Hold", label = "HOLD UP", say = "Hold here!", mark = "self", color = rgb(110, 190, 220) },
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
