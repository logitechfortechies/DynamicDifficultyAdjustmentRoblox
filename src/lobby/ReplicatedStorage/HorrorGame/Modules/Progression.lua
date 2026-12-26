--!nocheck
-- Progression (shared) - Nov 23 2026
-- Survivor Rank, daily contracts and the field issue: the "one more raid" layer (what Those Who
-- Remain, Guts & Blackpowder and HUSH all have: levels that keep moving, short goals, a kit
-- that grows with you). Saved in the WardSecrets profile as prof.prog (ProgressionService).
local P = {}

-- ranks ------------------------------------------------------------------------------
P.TITLES = {
	{ 1, "NOOB" }, { 4, "SCAVENGER" }, { 8, "SURVIVOR" }, { 12, "WARD RUNNER" },
	{ 16, "KEGARE HUNTER" }, { 22, "ONI SLAYER" }, { 30, "THE LAST NOOBIAN" },
}
P.MAX_LEVEL = 60

-- XP from `level` to level + 1 (the first raid reaches rank 3-5)
function P.need(level) return 100 + 75 * (level - 1) end

-- level, xp into this level, xp needed for the next
function P.levelOf(xp)
	xp = math.max(0, math.floor(tonumber(xp) or 0))
	local lv = 1
	while lv < P.MAX_LEVEL and xp >= P.need(lv) do
		xp -= P.need(lv)
		lv += 1
	end
	return lv, xp, P.need(lv)
end

function P.title(level)
	local t = P.TITLES[1][2]
	for _, e in ipairs(P.TITLES) do if level >= e[1] then t = e[2] end end
	return t
end

-- what reaching a level pays (yen always; items go straight into your inventory or stash)
P.REWARDS = {
	[2] = { yen = 300, items = { { "Grenade", 2 } }, text = "2 HAND GRENADES" },
	[3] = { yen = 400, items = { { "HealthInjector", 1 } }, text = "HEALTH INJECTOR" },
	[4] = { yen = 600, items = { { "AmmoRifle", 30 }, { "Grenade", 1 } }, text = "RIFLE AMMO + GRENADE  ·  TITLE: SCAVENGER" },
	[5] = { yen = 800, items = { { "Shotgun", 1 }, { "AmmoShotgun", 12 } }, text = "REMINGTON 870" },
	[6] = { yen = 900, text = "2 FREE GRENADES EVERY TIME YOU GO OUT" },
	[8] = { yen = 1200, items = { { "M4", 1 }, { "AmmoRifle", 60 } }, text = "M4A1  ·  TITLE: SURVIVOR" },
	[10] = { yen = 1500, items = { { "HealthInjector", 2 } }, text = "A FREE INJECTOR EVERY TIME YOU GO OUT" },
	[12] = { yen = 2000, items = { { "HuntingRifle", 1 }, { "Ammo308", 20 } }, text = "HOWA M1500  ·  TITLE: WARD RUNNER" },
	[15] = { yen = 2500, items = { { "Magnum44", 1 }, { "Ammo44", 18 } }, text = "MODEL 29 .44" },
}
function P.reward(level)
	return P.REWARDS[level] or { yen = 150 * level + 300 }
end

-- the field issue at deployment, by rank (a sidearm is issued to anyone who deploys without a gun)
function P.issue(level)
	local list = {}
	if level >= 2 then table.insert(list, { "Grenade", level >= 6 and 2 or 1 }) end
	if level >= 10 then table.insert(list, { "HealthInjector", 1 }) end
	return list
end
P.SIDEARM = { { "Handgun", 1 }, { "Ammo9mm", 24 }, { "GreenHerb", 1 } }

-- XP ----------------------------------------------------------------------------------
P.XP = {
	kill = 10, headshot = 6, explosive = 4,
	byType = { Soldier = 22, Tank = 45, GanadoSprint = 13, Screamer = 18, Crawler = 14, Spitter = 18, Boss = 150 },
	search = 6, file = 25, collapse = 45, collapseNear = 15, minute = 3,
	extract = 200, extractPerMinute = 10, extractMinuteCap = 150,
}

-- daily contracts -----------------------------------------------------------------------
P.CONTRACTS = {
	{ id = "Herd", text = "Kill %d of them", goal = 25, stat = "kills", xp = 200, yen = 400 },
	{ id = "Heads", text = "Get %d headshots", goal = 10, stat = "headshots", xp = 250, yen = 450 },
	{ id = "Demo", text = "Bring down %d building (Ward)", goal = 1, stat = "collapses", xp = 220, yen = 500 },
	{ id = "Out", text = "Get home alive %d time", goal = 1, stat = "extracts", xp = 250, yen = 600 },
	{ id = "Search", text = "Search %d containers", goal = 8, stat = "searches", xp = 180, yen = 350 },
	{ id = "Blast", text = "Blow up %d of them", goal = 6, stat = "blastKills", xp = 220, yen = 450 },
	{ id = "Files", text = "Find %d file (Ward)", goal = 1, stat = "files", xp = 160, yen = 300 },
	{ id = "Endure", text = "Stay out for %d minutes", goal = 12, stat = "minutes", xp = 200, yen = 350 },
}
P.BY_ID = {}
for _, c in ipairs(P.CONTRACTS) do P.BY_ID[c.id] = c end

function P.today() return math.floor(os.time() / 86400) end

-- three different contracts, the same all day for a player
function P.pick(day, userId)
	local r = Random.new(day * 7919 + (userId % 100003))
	local pool = {}
	for _, c in ipairs(P.CONTRACTS) do table.insert(pool, c.id) end
	local out = {}
	for _ = 1, 3 do
		local i = r:NextInteger(1, #pool)
		table.insert(out, { id = pool[i], n = 0, done = false })
		table.remove(pool, i)
	end
	return out
end

-- "id:n:done|id:n:done|..." for the Contracts attribute
function P.encode(list)
	local t = {}
	for _, c in ipairs(list or {}) do table.insert(t, ("%s:%d:%d"):format(c.id, c.n or 0, c.done and 1 or 0)) end
	return table.concat(t, "|")
end
function P.decode(s)
	local out = {}
	for part in string.gmatch(s or "", "[^|]+") do
		local id, n, d = part:match("^(%w+):(%d+):(%d)$")
		if id and P.BY_ID[id] then table.insert(out, { id = id, n = tonumber(n), done = d == "1" }) end
	end
	return out
end

function P.describe(c)
	local def = P.BY_ID[c.id]
	return def and def.text:format(def.goal) or c.id, def and def.goal or 1
end

-- the raid clock (HUSH-style): after RAID_TIME the army starts purging the ward around you
P.RAID_TIME = 20 * 60
P.ROOKIE_RAIDS = 3

return P

-- (real weapons) Dec 24 2026
