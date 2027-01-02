-- Exclusives (shared module, all three places: keep identical) - Jan 1 2027, Alex
-- Guns that belong to one person. Nobody else can hold them, find them, buy them or trade for them; the server checks the account, not the name.
-- OWNER has all of them. To give a gun to somebody: put the number of the account into its list.
local X = {}
X.OWNER = 487656533
X.GUNS = {
	-- (Jan 2 2027) SIG 552: roankhoinhuyen. M16: W1oWah. In WAR it is their rifle in every class that has one, on both sides; for OWNER one class each, so he can choose
	AK12M = { to = {}, slot = "rifle", class = "Assault", pact = true, ammo = 180 }, -- Alex only
	SIG552 = { to = { 401497175 }, slot = "rifle", class = "Assault", pact = false, ammo = 150, any = true },
	M16 = { to = { 11614003706 }, slot = "rifle", class = "Medic", pact = false, ammo = 150, any = true },
	VSS = { to = {}, class = "Recon", slot = "sniper", pact = true, ammo = 60 }, -- class, slot, pact: in WAR it takes the place of that gun of that class (pact = on the Pact's side)
}
X.SKINS = { WS_AK12M_Takemikazuchi = "AK12M", WS_VSS_Tsukuyomi = "VSS", WS_SIG552_Susanoo = "SIG552", WS_M16_Amaterasu = "M16" } -- a finish goes to whoever has the gun
-- (Jan 2 2027) the spells of the admins: everybody sees them in the lobby with the rank ADMIN, no case holds them. OWNER has them all. Whoever drew one before keeps it
X.SPELLS = {
	Amaterasu = { to = { 11614003706 } }, -- W1oWah
	Susanoo = { to = { 401497175 } }, -- roankhoinhuyen
	Tsukuyomi = { to = {} }, -- Alex only
}
function X.spell(player, id)
	local g = X.SPELLS[id or ""]
	if not g then return true end
	local u = typeof(player) == "Instance" and player.UserId or tonumber(player)
	return u == X.OWNER or table.find(g.to, u) ~= nil
end
function X.may(player, gun)
	local g = X.GUNS[gun or ""]
	if not g then return true end
	local id = typeof(player) == "Instance" and player.UserId or tonumber(player)
	return id == X.OWNER or table.find(g.to, id) ~= nil
end
-- the gun that takes the place of this class's own, or nil
function X.war(player, class, slot, pact)
	for gun, g in pairs(X.GUNS) do
		local id = typeof(player) == "Instance" and player.UserId or tonumber(player)
		local wide = g.any and id ~= X.OWNER -- the one it belongs to has it wherever a gun of that kind is
		if g.slot == slot and (wide or g.class == class and (g.pact == nil or g.pact == (pact == true))) and X.may(player, gun) then return gun, g.ammo end
	end
	return nil
end
return X

-- (guns 5) Jan 2 2027

-- (ak12m 1) Jan 2 2027

-- (admin spells 1) Jan 2 2027
