-- WeaponUpgrades (shared: ReplicatedStorage.HorrorGame.Modules)
--
-- The Sanctuary gunsmith's tune-ups, RE4-style. Every firearm has up to four
-- stats with their own levels:
--   damage    Firepower     base damage x (1 + bonus)
--   capacity  Capacity      + rounds in the magazine / cylinder / tube
--   reload    Reload Speed  reload time (per shell for shell-by-shell guns) x factor
--   rate      Fire Rate     shots per second x factor
-- A level costs yen plus Scrap carried to the workbench. Levels belong to the
-- player (WardSecretsService keeps them in TLN_Progress_v1) and are published
-- as the player attribute  Upg_<weaponId> = "<damage>,<capacity>,<reload>,<rate>"
-- (levels, 0 = stock). WeaponServer and WeaponController both take a weapon's
-- effective stats from WeaponUpgrades.forPlayer, so server and client agree.
-- The stock numbers stay in ItemRegistryData; this only holds the steps.

local Attach = require(script.Parent:WaitForChild("WeaponAttachments"))
local WeaponUpgrades = {}

WeaponUpgrades.STATS = {
	{ key = "damage",   name = "Firepower",    short = "DMG" },
	{ key = "capacity", name = "Capacity",     short = "CAP" },
	{ key = "reload",   name = "Reload Speed", short = "RLD" },
	{ key = "rate",     name = "Fire Rate",    short = "ROF" },
}
local STAT_INDEX = { damage = 1, capacity = 2, reload = 3, rate = 4 }

-- Per weapon, per stat: the value of every level, index 1 = stock (level 0).
--   damage: bonus fraction   capacity: extra rounds
--   reload: time factor      rate: speed factor
-- price: yen for the first level of a stat; later levels cost more (STEP).
-- (Economy for scale: a kill pays 12-90 yen, extracting 300, the guns cost
-- 1200-4200 at the vending machine. Fully tuning the Marakov is ~11k.)
WeaponUpgrades.WEAPONS = {
	Handgun = { price = 400,
		damage = { 0, 0.15, 0.30, 0.50, 0.75 }, capacity = { 0, 2, 4, 6, 8 },
		reload = { 1, 0.85, 0.72, 0.60 },      rate = { 1, 1.15, 1.30 } },
	USP = { price = 450,
		damage = { 0, 0.15, 0.30, 0.50, 0.75 }, capacity = { 0, 2, 4, 6, 8 },
		reload = { 1, 0.85, 0.72, 0.60 },      rate = { 1, 1.15, 1.30 } },
	SMG = { price = 700,
		damage = { 0, 0.15, 0.30, 0.45 },       capacity = { 0, 8, 16, 24 },
		reload = { 1, 0.85, 0.72 },            rate = { 1, 1.10, 1.20 } },
	Shotgun = { price = 750,
		damage = { 0, 0.15, 0.30, 0.50, 0.70 }, capacity = { 0, 1, 2, 3, 4 },
		reload = { 1, 0.85, 0.72, 0.60 },      rate = { 1, 1.15, 1.30 } },
	Judge = { price = 800,
		damage = { 0, 0.15, 0.30, 0.50 },       capacity = { 0 }, -- two barrels are two barrels
		reload = { 1, 0.85, 0.70 },            rate = { 1, 1.15 } },
	M4 = { price = 900,
		damage = { 0, 0.12, 0.25, 0.40, 0.55 }, capacity = { 0, 5, 10, 15, 20 },
		reload = { 1, 0.85, 0.72, 0.60 },      rate = { 1, 1.08, 1.16 } },
	HuntingRifle = { price = 1000,
		damage = { 0, 0.20, 0.40, 0.65, 0.90 }, capacity = { 0, 1, 2, 3 },
		reload = { 1, 0.85, 0.72, 0.60 },      rate = { 1, 1.15, 1.30 } },
	Type20 = { price = 950,
		damage = { 0, 0.12, 0.25, 0.40, 0.55 }, capacity = { 0, 5, 10, 15, 20 },
		reload = { 1, 0.85, 0.72, 0.60 },      rate = { 1, 1.08, 1.16 } },
	M249 = { price = 1700,
		damage = { 0, 0.12, 0.25, 0.40, 0.55 }, capacity = { 0, 20, 40, 70, 100 },
		reload = { 1, 0.86, 0.74, 0.62 },      rate = { 1, 1.05, 1.1 } },
	PKP = { price = 1800,
		damage = { 0, 0.12, 0.25, 0.40, 0.55 }, capacity = { 0, 20, 40, 70, 100 },
		reload = { 1, 0.86, 0.74, 0.62 },      rate = { 1, 1.05, 1.1 } },
	SVD = { price = 1250,
		damage = { 0, 0.15, 0.30, 0.45, 0.60 }, capacity = { 0, 2, 4, 6, 10 },
		reload = { 1, 0.85, 0.72, 0.60 },      rate = { 1, 1.1, 1.2 } },
	PP19 = { price = 800,
		damage = { 0, 0.12, 0.25, 0.40, 0.55 }, capacity = { 0, 5, 10, 15, 20 },
		reload = { 1, 0.85, 0.72, 0.60 },      rate = { 1, 1.08, 1.16 } },
	AK12 = { price = 1050,
		damage = { 0, 0.12, 0.25, 0.40, 0.55 }, capacity = { 0, 5, 10, 15, 20 },
		reload = { 1, 0.85, 0.72, 0.60 },      rate = { 1, 1.08, 1.16 } },
	QBZ191 = { price = 1030,
		damage = { 0, 0.12, 0.25, 0.40, 0.55 }, capacity = { 0, 5, 10, 15, 20 },
		reload = { 1, 0.85, 0.72, 0.60 },      rate = { 1, 1.08, 1.16 } },
	STV215 = { price = 980,
		damage = { 0, 0.12, 0.25, 0.40, 0.55 }, capacity = { 0, 5, 10, 15, 20 },
		reload = { 1, 0.85, 0.72, 0.60 },      rate = { 1, 1.08, 1.16 } },
	Magnum44 = { price = 1200,
		damage = { 0, 0.20, 0.40, 0.65, 0.90 }, capacity = { 0, 2, 4 },
		reload = { 1, 0.85, 0.70 },            rate = { 1, 1.15 } },
}

-- level n of a stat costs price x STEP[n] x the stat's weight, plus SCRAP[n] Scrap
local STEP   = { 1, 1.6, 2.4, 3.4, 4.6 }
local SCRAP  = { 0, 0, 0, 0, 0 } -- (Jan 2 2027, Alex) no Scrap for now. It was { 1, 1, 2, 3, 4 }
local WEIGHT = { damage = 1.4, capacity = 1.0, reload = 0.8, rate = 1.2 }

function WeaponUpgrades.spec(weaponId)
	return type(weaponId) == "string" and WeaponUpgrades.WEAPONS[weaponId] or nil
end

-- highest level of a stat (0 if the weapon can't be upgraded that way)
function WeaponUpgrades.maxLevel(weaponId, stat)
	local spec = WeaponUpgrades.spec(weaponId)
	local list = spec and STAT_INDEX[stat] and spec[stat]
	return list and #list - 1 or 0
end

-- "1,0,2,0" -> { damage = 1, capacity = 0, reload = 2, rate = 0 }, clamped to the weapon's levels
function WeaponUpgrades.parse(weaponId, str)
	local levels = { damage = 0, capacity = 0, reload = 0, rate = 0 }
	if type(str) ~= "string" then return levels end
	local i = 0
	for part in string.gmatch(str, "[^,]+") do
		i += 1
		local s = WeaponUpgrades.STATS[i]
		if not s then break end
		local n = tonumber(part)
		if n and n == n then
			levels[s.key] = math.clamp(math.floor(n), 0, WeaponUpgrades.maxLevel(weaponId, s.key))
		end
	end
	return levels
end

function WeaponUpgrades.encode(levels)
	levels = levels or {}
	return string.format("%d,%d,%d,%d", levels.damage or 0, levels.capacity or 0, levels.reload or 0, levels.rate or 0)
end

function WeaponUpgrades.levelsFor(player, weaponId)
	return WeaponUpgrades.parse(weaponId, player and player:GetAttribute("Upg_" .. tostring(weaponId)))
end

-- yen and Scrap to go from level-1 to `level` (nil when there is no such level)
function WeaponUpgrades.cost(weaponId, stat, level)
	local spec = WeaponUpgrades.spec(weaponId)
	if not spec or not STAT_INDEX[stat] or level < 1 or level > WeaponUpgrades.maxLevel(weaponId, stat) then return nil end
	local yen = math.floor(spec.price * (STEP[level] or STEP[#STEP]) * (WEIGHT[stat] or 1) / 50 + 0.5) * 50
	return yen, SCRAP[level] or SCRAP[#SCRAP]
end

-- Effective stats of a weapon at the given levels. `base` is its ItemRegistry
-- entry (stock damage / magazineSize / reloadTime / fireRate).
function WeaponUpgrades.stats(weaponId, base, levels)
	base = base or {}
	local spec = WeaponUpgrades.spec(weaponId)
	local out = {
		damage = tonumber(base.damage) or 20,
		magazineSize = math.max(1, math.floor(tonumber(base.magazineSize) or 7)),
		reloadTime = tonumber(base.reloadTime) or 1.1,
		fireRate = tonumber(base.fireRate) or 3,
	}
	if not spec or not levels then return out end
	local function at(stat)
		local list = spec[stat]
		return list and list[math.clamp(levels[stat] or 0, 0, #list - 1) + 1]
	end
	out.damage = out.damage * (1 + (at("damage") or 0))
	out.magazineSize += at("capacity") or 0
	out.reloadTime = out.reloadTime * (at("reload") or 1)
	out.fireRate = out.fireRate * (at("rate") or 1)
	return out
end

function WeaponUpgrades.forPlayer(player, weaponId, base)
	if workspace:GetAttribute("MatchMode") == "War" then -- no upgrades there: the same gun for everyone
		local w = require(script.Parent:WaitForChild("WarConfig")).GUNS[weaponId]
		local o = WeaponUpgrades.stats(weaponId, base, nil)
		if w then o.damage, o.fireRate, o.reloadTime = w.damage or o.damage, w.fireRate or o.fireRate, w.reloadTime or o.reloadTime end
		local m = Attach.mods(player, weaponId)
		if m then o.magazineSize += m.rounds end
		return o
	end
	local out = WeaponUpgrades.stats(weaponId, base, WeaponUpgrades.levelsFor(player, weaponId))
	local mods = Attach.mods(player, weaponId) -- a long magazine (real weapons)
	if mods then out.magazineSize += mods.rounds end
	return out
end

-- how a stat reads in the menu ("12", "1.85s", "2.3/s")
function WeaponUpgrades.format(stat, stats)
	if stat == "damage" then return (string.format("%.1f", stats.damage):gsub("%.0$", "")) end
	if stat == "capacity" then return tostring(stats.magazineSize) end
	if stat == "reload" then return string.format("%.2fs", stats.reloadTime) end
	if stat == "rate" then return string.format("%.1f/s", stats.fireRate) end
	return ""
end

return WeaponUpgrades

-- (rifles 1) Dec 25 2026

-- (war 1) Dec 25 2026

-- (guns 2) Dec 25 2026

-- (no scrap 1) Jan 2 2027
