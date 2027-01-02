--!nocheck
-- ArmyData (ReplicatedStorage.HorrorGame.Modules, Dec 24 2026)
-- The five armies: how they look, what they carry, what they say. One soldier brain runs all of them (SoldierBrain for
-- the ones who may shoot at you, AllyService for the ones on your side), this table is the only difference.
-- Names and flags are made up (story bible, Dec 24). Uniforms: ServerStorage.AllyTemplates R15_<army>_<n> (ArmyKit).
local Registry = require(script.Parent:WaitForChild("ItemRegistryData"))
local A = {}

-- guns only soldiers carry (Alex, Dec 24). Hold, clips and sounds come from the closest gun players have.
local function gun(like, over)
	return setmetatable(over, { __index = Registry[like] })
end
local QUIET = Registry.ASVAL and Registry.ASVAL.fireSoundId
-- (Dec 25 2026) players carry these too now (WeaponRealism). In a soldier's hands both are silenced: NpcGun.FIT puts the parts on.
A.GUNS = {
	QBZ191 = gun("Type20", { modelName = "TLN_QBZ191", name = "QBZ-191", fireSoundId = QUIET, damage = 50, fireRate = 7, magazineSize = 30, silent = true, fxClass = "silenced", npcOnly = true }),
	STV215 = gun("Type20", { modelName = "TLN_STV215", name = "STV-215", fireSoundId = QUIET, damage = 55, fireRate = 6.5, magazineSize = 30, silent = true, fxClass = "silenced", npcOnly = true }),
}
function A.spec(id)
	return id and (A.GUNS[id] or Registry[id]) or nil
end

A.ARMY = {
	Sakura = {
		name = "SAKURA DEFENSE FORCE", short = "SDF", gun = "Type20", looks = 3, hp = 150,
		calls = { "Sato", "Endo", "Mori", "Kudo", "Hara", "Nishi" }, rank = { "Pvt.", "Cpl.", "Sgt." },
	},
	Union = {
		name = "THE UNION", short = "UNION", gun = "AK12", guns = { "AK12", "AK12", "ASVAL" }, -- every third one is a scout (Alex, Dec 25); the AS VAL never drops
	 looks = 3, hp = 150,
		calls = { "Volkov", "Orlov", "Petrov", "Sokolov", "Morozov", "Belov" }, rank = { "Pvt.", "Cpl.", "Sgt." },
		drops = { { "AmmoRifle", 20, 40 }, { "AK12", 1, 1, 0.07 }, { "Handgun", 1, 1, 0.35 }, { "Ammo9mm", 12, 24, 0.6 }, { "HealthInjector", 1, 1, 0.3 } },
		stop = { "Stop there!", "Not one more step!" }, lower = { "Gun down. Now.", "Put it away and we talk." },
		last = { "Last warning!" }, fight = { "Open fire!", "Contact!", "They want a fight. Give it to them." },
	},
	Federation = {
		name = "FEDERATION MARINES", short = "MARINES", gun = "M4", looks = 3, hp = 150,
		calls = { "Reyes", "Cole", "Harris", "Walker", "Brooks", "Diaz" }, rank = { "Pvt.", "Cpl.", "Sgt." },
	},
	Dragon = {
		name = "DRAGON NATION", short = "DRAGON", gun = "QBZ191", looks = 3, hp = 140,
		calls = { "Shen", "Bai", "Luo", "Feng", "Tao", "Qin" }, rank = { "Pvt.", "Cpl.", "Sgt." },
		drops = { { "AmmoRifle", 20, 40 }, { "QBZ191", 1, 1, 0.07 }, { "GreenHerb", 1, 2, 0.5 }, { "HealthInjector", 1, 1, 0.35 }, { "Ammo9mm", 12, 24, 0.4 } },
		fight = { "Targets on the road!", "Take the truck!", "Nobody gets past." },
	},
	Great = {
		name = "THE GREAT NATION", short = "COMMANDOS", gun = "STV215", looks = 3, hp = 150,
		calls = { "Minh", "Long", "Duc", "Khanh", "Phuc", "Tuan" }, rank = { "Pvt.", "Cpl.", "Sgt." },
	},
}
-- shouts in a fight, short and plain (the same words for everyone who shoots back)
A.SHOUT = {
	cover = { "Moving to cover!", "Get down!", "Move, move!" },
	reload = { "Reloading!", "Cover me, reloading!" },
	flank = { "Going around!", "I'll take the side." },
	hurt = { "I'm hit!", "Need help here!" },
	lost = { "Where did they go?", "Lost them. Move up." },
	down = { "Man down!", "We lost one!" },
	dead = { "The dead are here too!", "Behind us, the dead!" },
	last = { "I'm the last one!" },
}
function A.callsign(army, n)
	local a = A.ARMY[army] or A.ARMY.Union
	return a.rank[(n - 1) % #a.rank + 1] .. " " .. a.calls[(n - 1) % #a.calls + 1]
end
return A

-- (subsonic 1) Jan 1 2027

-- (numbers 1) Jan 1 2027
