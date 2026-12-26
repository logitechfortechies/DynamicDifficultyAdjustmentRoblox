--!nocheck
-- WeaponAbilities (ModuleScript, ReplicatedStorage.HorrorGame.Modules, all places: keep identical) - Dec 23 2026
-- One ability per weapon, on one key (Keybinds "Ability"). WeaponAbilityServer checks and runs it, WeaponAbilityClient
-- shows it. A weapon without an entry simply has none.
--   id        what the server runs        name / line   what the player reads
--   time      seconds it lasts            cooldown      seconds until it is ready again (from the moment it starts)
return {
	ASVAL = { id = "Ghost", name = "GHOST", line = "Hostiles lose you. Double damage.", time = 6, cooldown = 40, damage = 2 },
	Minigun = { id = "Storm", name = "BULLET STORM", line = "No spin-up. No ammo used. Nothing stops you.", time = 6, cooldown = 55, pierce = 4 },
	Katana = { id = "Flash", name = "FLASH DRAW", line = "Dash through and cut everything in your path.", time = 1.3, cooldown = 14, damage = 85, reach = 24, melee = true },
}
