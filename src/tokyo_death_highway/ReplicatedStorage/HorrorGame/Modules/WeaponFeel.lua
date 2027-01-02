--!nocheck
-- WeaponFeel (ReplicatedStorage.HorrorGame.Modules, all places: keep identical) - Dec 26 2026
-- How long things take with each kind of weapon, and how heavy it is. ONE table for everybody: the hands (HolsterClient, WeaponDisplayService),
-- the sights (RECameraController, SightView), the trigger after a run (WeaponController), the reload (ItemRegistry) and the wheel's items (ItemHands).
-- Alex, Dec 26: melee is the fastest, then the pistol, the SMG, rifles and shotguns together, snipers, and the machine guns last.
--   draw    from the back / hip into the hands, ready to shoot (s)      stow   out of the hands (s)
--   ads     hip to a full sight picture (s)                             out    back down again (s)
--   raise   out of a run until the first shot can go (s)
--   carry   share of your walking and running speed with it in the hands
--   walk    share of your speed while you look through the sights
--   heft    how far the gun trails behind your eyes, sways and settles (1 = a rifle)
local F = {}
F.CLASS = {
	melee    = { name = "MELEE",       draw = 0.28, stow = 0.22, ads = 0.12, out = 0.12, raise = 0.08, carry = 1.00, walk = 0.90, heft = 0.45 },
	item     = { name = "ITEM",        draw = 0.40, stow = 0.28, ads = 0.20, out = 0.16, raise = 0.12, carry = 1.00, walk = 0.85, heft = 0.50 },
	pistol   = { name = "PISTOL",      draw = 0.48, stow = 0.34, ads = 0.17, out = 0.14, raise = 0.13, carry = 1.00, walk = 0.80, heft = 0.55 },
	smg      = { name = "SMG",         draw = 0.68, stow = 0.50, ads = 0.22, out = 0.17, raise = 0.17, carry = 0.985, walk = 0.72, heft = 0.75 },
	rifle    = { name = "RIFLE",       draw = 0.90, stow = 0.62, ads = 0.28, out = 0.21, raise = 0.22, carry = 0.97, walk = 0.62, heft = 1.00 },
	shotgun  = { name = "SHOTGUN",     draw = 0.90, stow = 0.62, ads = 0.28, out = 0.21, raise = 0.22, carry = 0.97, walk = 0.62, heft = 1.05 },
	sniper   = { name = "SNIPER",      draw = 1.10, stow = 0.80, ads = 0.42, out = 0.28, raise = 0.32, carry = 0.95, walk = 0.48, heft = 1.30 },
	lmg      = { name = "MACHINE GUN", draw = 1.30, stow = 1.00, ads = 0.55, out = 0.34, raise = 0.42, carry = 0.90, walk = 0.42, heft = 1.60 },
	launcher = { name = "LAUNCHER",    draw = 1.35, stow = 1.05, ads = 0.60, out = 0.36, raise = 0.45, carry = 0.90, walk = 0.42, heft = 1.65 },
	minigun  = { name = "MINIGUN",     draw = 1.50, stow = 1.20, ads = 0.60, out = 0.40, raise = 0.50, carry = 1.00, walk = 0.50, heft = 1.80 },
}
F.ORDER = { "melee", "item", "pistol", "smg", "rifle", "shotgun", "sniper", "lmg", "launcher", "minigun" }
-- every gun by name; a gun that is not here is sorted by its numbers (F.sort), so a new one works without a line in this file
local GUN = {
	Handgun = "pistol", USP = "pistol", Magnum44 = "pistol",
	SMG = "smg", PP19 = "smg",
	M4 = "rifle", SIG552 = "rifle", M16 = "rifle", RPG7 = "launcher", Type20 = "rifle", AK12 = "rifle", AK12M = "rifle", QBZ191 = "rifle", STV215 = "rifle", ASVAL = "rifle", VSS = "rifle",
	Shotgun = "shotgun", Judge = "shotgun",
	HuntingRifle = "sniper", M95 = "sniper", SVD = "sniper",
	M249 = "lmg", PKP = "lmg", Minigun = "minigun", Gustaf = "launcher",
}
-- the reload, dry (the first round has to be racked). With a round in the chamber it is about a third shorter (WeaponController). Shells: one.
local RELOAD = {
	USP = 1.45, Handgun = 1.60, Magnum44 = 0.46,
	SMG = 2.00, PP19 = 2.20,
	STV215 = 2.70, QBZ191 = 2.75, M4 = 2.80, SIG552 = 2.70, M16 = 2.85, Type20 = 2.80, ASVAL = 2.85, VSS = 2.70, AK12 = 2.90, AK12M = 3.10,
	Shotgun = 0.62, Judge = 0.62,
	SVD = 3.40, HuntingRifle = 3.60, M95 = 4.20,
	M249 = 5.80, PKP = 6.20, Gustaf = 4.60, RPG7 = 4.40, Minigun = 6.60,
}
function F.sort(d)
	if type(d) ~= "table" then return "item" end
	if d.isMelee then return "melee" end
	if d.isWeapon ~= true then return "item" end
	if d.launcher then return "launcher" end
	if d.spinUp then return "minigun" end
	if (tonumber(d.pellets) or 1) > 1 then return "shotgun" end
	if d.scope == true and (d.pumpAction or (d.fireMode or "semi") ~= "auto") then return "sniper" end
	if (tonumber(d.magazineSize) or 0) >= 75 or d.heavy == true then return "lmg" end
	if tostring(d.idleAnimId or ""):find("Pistol") then return "pistol" end
	if (d.fireMode or "semi") == "auto" and tostring(d.ammoId or ""):find("9mm") then return "smg" end
	return "rifle"
end
function F.key(id, d)
	if id == nil then return "melee" end
	return GUN[id] or F.sort(d)
end
function F.of(id, d) return F.CLASS[F.key(id, d)] or F.CLASS.rifle end
-- ItemRegistry: the reload times above are the ones the whole game uses
function F.apply(data)
	for id, t in pairs(RELOAD) do if type(data[id]) == "table" then data[id].reloadTime = t end end
	return data
end
-- the speed of a holster clip so that it takes this weapon's time: what = "stow" | "draw", clip = HolsterKit.STOW / DRAW[kind]
-- QUICK HANDS (the SFP9's perk) counts, but not in the WAR. HolsterClient and WeaponDisplayService both ask here, so they cannot drift apart
function F.pace(what, clip, id, d)
	local f = F.of(id, d)
	local quick = type(d) == "table" and d.perk and tonumber(d.perk.draw) and workspace:GetAttribute("MatchMode") ~= "War" and 1.35 or 1
	if what == "stow" then return clip.go / f.stow * quick end
	return clip.len * 0.86 / f.draw * quick
end
-- 0..1 -> 0..1, slow at both ends: arms start and stop, they do not slide
function F.ease(x)
	x = math.clamp(x, 0, 1)
	return x * x * x * (x * (x * 6 - 15) + 10)
end
return F

-- (exclusive 1) Jan 1 2027

-- (guns 5) Jan 2 2027

-- (ak12m 1) Jan 2 2027
