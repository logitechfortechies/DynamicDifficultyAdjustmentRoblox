-- WeaponAttachments (shared module, Dec 24 2026; free since Jan 1 2027): the parts of a gun. Each gun has up to five places: SIGHT, MUZZLE, GRIP, LASER,
-- MAGAZINE. Every part is yours from the start and costs nothing: take it on or off wherever and whenever you want (GunsmithMenu, _G.OpenParts).
-- Everyone sees it on the gun. Guns with subsonic rounds (the Pact's) come with their silencer on.
--   saved and published by WardSecretsService as the player attribute  Att_<weaponId> = "RDS2*,SUPR2"   (part, level, * = on the gun)
--   levels are gone: everything works at LEVEL. The number stays in the text so that old saves still read.
--   The server and the client both read the effect from A.mods(player, weaponId).
--   models: HorrorGame.WeaponAttachments.<PART> (ServerStorage.ArmsKit builds them); the guns carry the mounts AtSight,
--   AtMuzzle, AtUnder, AtSide and a hidden long magazine, MagExt.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local A = {}
local function id(n) return n and ("rbxassetid://" .. n) or nil end

A.SLOTS = {
	{ key = "sight",  name = "SIGHT",    mount = "AtSight" },
	{ key = "muzzle", name = "MUZZLE",   mount = "AtMuzzle" },
	{ key = "grip",   name = "GRIP",     mount = "AtUnder" },
	{ key = "light",  name = "LASER",    mount = "AtSide" },
	{ key = "mag",    name = "MAGAZINE" },
}
-- per level: the value at level 1, 2, 3. cost: yen and Scrap for level 1 (level 2 = x1.6, level 3 = x2.4)
A.PARTS = {
	RDS    = { slot = "sight",  name = "Red Dot",          line = "Tighter aim.",                          ads = { 0.80, 0.68, 0.56 }, zoom = { 1.5, 1.6, 1.7 }, order = 1 },
	HOLO   = { slot = "sight",  name = "Holo Sight",       line = "Aim and move without slowing down.",    ads = { 0.88, 0.80, 0.72 }, zoom = { 1.4, 1.45, 1.5 }, adsWalk = { 1.25, 1.4, 1.55 }, order = 2 },
	LPVO   = { slot = "sight",  name = "1-8x Scope",       line = "For medium range.",        ads = { 0.60, 0.50, 0.40 }, scope = "lpvo", zoom = { 2.6, 3.2, 3.8 }, order = 3 },
	SCOPE  = { slot = "sight",  name = "Marksman Scope",   line = "For long range.",          ads = { 0.5, 0.35, 0.2 }, scope = "mil", zoom = { 4.2, 5.2, 6.5 }, order = 4 },
	SUPR   = { slot = "muzzle", name = "Rifle Silencer",   line = "No flash, and they only hear you up close.",  noise = { 0.45, 0.32, 0.2 }, kick = { 0.95, 0.92, 0.88 }, quiet = true, order = 1 },
	SUPP   = { slot = "muzzle", name = "Pistol Silencer",  line = "No flash, and they only hear you up close.",  noise = { 0.4, 0.28, 0.16 }, kick = { 0.95, 0.92, 0.88 }, quiet = true, order = 1 },
	COMP   = { slot = "muzzle", name = "Compensator",      line = "Less kick.",                            kick = { 0.82, 0.74, 0.66 }, order = 2 },
	BRAKE  = { slot = "muzzle", name = "Muzzle Brake",     line = "Much less kick. Louder.",               kick = { 0.72, 0.62, 0.52 }, noise = { 1.2, 1.2, 1.2 }, order = 3 },
	VGRIP  = { slot = "grip",   name = "Vertical Grip",    line = "The gun wanders less.",                 yaw = { 0.70, 0.58, 0.46 }, hip = { 0.92, 0.87, 0.82 }, order = 1 },
	AGRIP  = { slot = "grip",   name = "Angled Grip",      line = "Accurate from the hip.",                hip = { 0.80, 0.70, 0.60 }, order = 2 },
	PGRIP  = { slot = "grip",   name = "Bipod Grip",       line = "Crouch: almost no kick.",               crouchKick = { 0.55, 0.45, 0.35 }, order = 3 },
	GPL    = { slot = "grip",   name = "GP-34 Launcher",   line = "[G] fires a hand grenade out of the launcher.", blast = { 13, 15, 17 }, order = 4 },
	LIGHT  = { slot = "light",  name = "Laser",            line = "Tighter from the hip, even on the move.", hip = { 0.78, 0.68, 0.58 }, order = 1 },
	EXT    = { slot = "mag",    name = "Long Magazine",    line = "More rounds.",                          rounds = true, order = 1 },
}
A.LEVELS = 3
A.LEVEL = 2 -- how good every part is
-- which parts go on which gun; ext = extra rounds per level
A.GUNS = {
	M4           = { parts = { "RDS", "HOLO", "LPVO", "SUPR", "COMP", "VGRIP", "AGRIP", "PGRIP", "LIGHT", "EXT" }, ext = { 10, 15, 20 }, start = { RDS = 1 } },
	Type20       = { parts = { "RDS", "HOLO", "LPVO", "SUPR", "COMP", "VGRIP", "AGRIP", "PGRIP", "LIGHT", "EXT" }, ext = { 10, 15, 20 } },
	M249         = { parts = { "RDS", "HOLO", "LPVO", "SUPR", "COMP", "VGRIP", "AGRIP", "LIGHT" } },
	PKP          = { parts = { "RDS", "HOLO", "LPVO", "SUPR", "COMP", "LIGHT" }, start = { SUPR = 1 } },
	SVD          = { parts = { "SUPR", "COMP", "VGRIP", "PGRIP", "LIGHT" } },
	PP19         = { parts = { "RDS", "HOLO", "SUPP", "COMP", "VGRIP", "AGRIP", "LIGHT" }, start = { SUPP = 1 } },
	AK12         = { parts = { "RDS", "HOLO", "LPVO", "SUPR", "COMP", "VGRIP", "AGRIP", "PGRIP", "GPL", "LIGHT", "EXT" }, ext = { 10, 15, 20 }, start = { SUPR = 1 } },
	QBZ191       = { parts = { "RDS", "HOLO", "LPVO", "SUPR", "COMP", "VGRIP", "AGRIP", "PGRIP", "LIGHT", "EXT" }, ext = { 10, 15, 20 }, start = { SUPR = 1 } },
	STV215       = { parts = { "RDS", "HOLO", "LPVO", "SUPR", "COMP", "VGRIP", "AGRIP", "PGRIP", "LIGHT", "EXT" }, ext = { 10, 15, 20 }, start = { SUPR = 1 } },
	SMG          = { parts = { "RDS", "HOLO", "SUPP", "COMP", "LIGHT", "EXT" }, ext = { 8, 12, 15 } },
	HuntingRifle = { parts = { "SCOPE", "LPVO", "BRAKE", "SUPR", "PGRIP", "EXT" }, ext = { 2, 4, 5 }, start = { SCOPE = 1 } },
	USP          = { parts = { "RDS", "SUPP", "COMP", "EXT" }, ext = { 3, 5, 7 } },
	ASVAL        = { parts = { "RDS", "HOLO", "VGRIP", "AGRIP", "PGRIP", "LIGHT" }, start = {} },
	AK12M        = { parts = { "RDS", "HOLO", "LPVO", "LIGHT" }, start = { HOLO = 1 } }, -- (Jan 2 2027) one person only: silencer and launcher are part of it, a holo sight is on it
	SIG552       = { parts = { "RDS", "HOLO", "LPVO", "SUPR", "COMP", "VGRIP", "AGRIP", "LIGHT" }, start = {} }, -- (Jan 2 2027) one person's own
	M16          = { parts = { "SUPR", "COMP", "LIGHT" }, start = {} }, -- the handle is where a sight would go
	VSS          = { parts = { "AGRIP", "LIGHT" }, start = {} }, -- its own scope and silencer stay on
	Magnum44     = { parts = { "RDS" } },
	M95          = { parts = { "SCOPE", "LPVO", "EXT" }, ext = { 1, 2, 3 }, start = { SCOPE = 1 } },
}

function A.gun(wid) return type(wid) == "string" and A.GUNS[wid] or nil end
function A.fits(wid, part)
	local g = A.gun(wid)
	return g ~= nil and A.PARTS[part] ~= nil and table.find(g.parts, part) ~= nil
end

-- "RDS2*,SUPR1" <-> { RDS = { level = 2, on = true }, SUPR = { level = 1 } }
function A.parse(wid, str)
	local out, taken, named = {}, {}, {}
	local g = A.gun(wid)
	if not g then return out end
	if type(str) == "string" then
		for part, _, star in str:gmatch("(%u+)(%d)(%*?)") do
			if A.fits(wid, part) and not named[part] then
				named[part] = true
				local slot = A.PARTS[part].slot
				local on = star == "*" and not taken[slot]
				if on then taken[slot] = true end
				out[part] = { level = A.LEVEL, on = on }
			end
		end
	end
	-- what the gun comes with is on it until you take it off (or put something else there)
	for part in pairs(g.start or {}) do
		if not named[part] then
			local slot = A.PARTS[part].slot
			out[part] = { level = A.LEVEL, on = not taken[slot] }
			taken[slot] = true
		end
	end
	for _, part in ipairs(g.parts) do if not out[part] then out[part] = { level = A.LEVEL, on = false } end end
	return out
end
function A.encode(wid, set)
	local t = {}
	local g = A.gun(wid)
	for _, part in ipairs(g and g.parts or {}) do
		local e = set and set[part]
		if e and (e.on or (g.start and g.start[part])) then table.insert(t, part .. A.LEVEL .. (e.on and "*" or "")) end
	end
	return table.concat(t, ",")
end
function A.setFor(player, wid) return A.parse(wid, player and player:GetAttribute("Att_" .. tostring(wid))) end
-- put a part on (whatever was in its place comes off), or take it off. Gives back the new text
function A.change(wid, str, part, on)
	if not A.fits(wid, part) then return nil end
	local set = A.parse(wid, str)
	if on then for p, e in pairs(set) do if A.PARTS[p].slot == A.PARTS[part].slot then e.on = p == part end end else set[part].on = false end
	return A.encode(wid, set)
end
function A.fitted(set, slot)
	for part, e in pairs(set) do
		if e.on and A.PARTS[part].slot == slot then return part, e.level end
	end
	return nil
end

-- what the fitted parts do, all in one table (1 = nothing changes)
local function read(set, wid)
	local m = { hip = 1, ads = 1, kick = 1, yaw = 1, crouchKick = 1, noise = 1, adsWalk = 1, rounds = 0, quiet = false }
	local g = A.gun(wid)
	for part, e in pairs(set) do
		if e.on then
			local p, lv = A.PARTS[part], e.level
			for _, k in ipairs({ "hip", "ads", "kick", "yaw", "crouchKick", "noise", "adsWalk" }) do
				if p[k] then m[k] *= p[k][lv] end
			end
			if p.zoom then m.zoom = p.zoom[lv] end
			if p.slot == "sight" then m.scope, m.reticle = p.scope ~= nil, p.scope end
			if p.quiet then m.quiet = true end
			if p.rounds and g and g.ext then m.rounds += g.ext[lv] or 0 end
		end
	end
	return m
end
local cache = setmetatable({}, { __mode = "k" }) -- player -> { [weaponId] = { str, mods } }
function A.mods(player, wid)
	if not A.gun(wid) or not player then return nil end
	local str = player:GetAttribute("Att_" .. wid)
	local c = cache[player]
	if not c then c = {} cache[player] = c end
	local e = c[wid]
	if e and e.str == str and e.mods then return e.mods end
	e = { str = str, mods = read(A.parse(wid, str), wid) }
	c[wid] = e
	return e.mods
end
A.read = read
-- what you look through: scope?, reticle, zoom. A gun that came with a sight has bare iron sights once you take it off.
function A.sight(player, wid, reg)
	local m = A.mods(player, wid)
	if m and m.scope ~= nil then return m.scope, m.reticle, m.zoom end
	local g = A.gun(wid)
	if g and g.start then
		for part in pairs(g.start) do
			if A.PARTS[part].slot == "sight" then return false, nil, 1.4 end
		end
	end
	return reg ~= nil and reg.scope == true, reg and reg.reticle, reg and reg.adsZoom
end

-- MODEL: put the fitted parts on a gun model (a fresh clone of a gun or a skin: nothing is anchored, all welded to Handle)
local function weldTo(handle, p)
	local w = Instance.new("WeldConstraint")
	w.Name, w.Part0, w.Part1, w.Parent = p.Name, handle, p, p
end
function A.dress(model, wid, set)
	local g = A.gun(wid)
	local handle = model and model:FindFirstChild("Handle")
	if not handle then return end
	local folder = ReplicatedStorage.HorrorGame:FindFirstChild("WeaponAttachments")
	local scale = tonumber(model:GetAttribute("Scale")) or 1
	set = set or {}
	local endPart = model:FindFirstChild("End")
	for _, slot in ipairs(A.SLOTS) do
		local part = g and A.fitted(set, slot.key)
		if slot.key == "mag" then
			local short, long = model:FindFirstChild("Mag"), model:FindFirstChild("MagExt")
			if long then
				-- the moving-parts code looks for "Mag": the one you see is the one that is called that
				if part then
					if short then short:Destroy() end
					long.Transparency, long.Name = 0, "Mag"
				else
					long:Destroy()
				end
			end
		elseif part and folder then
			local mount, src = model:FindFirstChild(slot.mount), folder:FindFirstChild(part)
			if mount and src then
				local m = src:Clone()
				m:ScaleTo(scale * m:GetScale())
				local at = mount.Position
				local own_ = slot.key == "muzzle" and model:FindFirstChild("Muzzle")
				if own_ then
					local a, c = handle.CFrame:PointToObjectSpace(at), handle.CFrame:PointToObjectSpace(own_.Position).Z
					if a.Z < c then at = handle.CFrame * Vector3.new(a.X, a.Y, c + own_.Size.Z / 2 - 0.02) end
				end
				m:PivotTo(CFrame.new(at) * handle.CFrame.Rotation)
				for _, p in ipairs(m:GetChildren()) do
					if p:IsA("BasePart") then
						p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, false, true
						if p.Name == "Tip" and slot.key == "muzzle" and endPart then
							endPart.CFrame = CFrame.new(p.Position) * endPart.CFrame.Rotation -- the flash comes out of the new end
							for _, c in ipairs(handle:GetChildren()) do
								if c:IsA("WeldConstraint") and c.Part1 == endPart then c:Destroy() weldTo(handle, endPart) break end
							end
						end
						if p.Transparency >= 1 then p.Name = "Att" .. p.Name end -- markers: AttTip, AttEye
						if slot.key == "grip" and p.Name == part and part ~= "GPL" then p.Name = "Foregrip" end -- the left hand goes to it (TwoHandGrip)
						p.Parent = model
						if p.Name == "GPL" and model:GetAttribute("SkinOf") then -- the launcher wears the skin of the gun: its picture is on the same sheet
							local r = model:FindFirstChild("Receiver")
							local sa = r and r:FindFirstChildOfClass("SurfaceAppearance")
							if sa then
								for _, x in ipairs(p:GetChildren()) do if x:IsA("SurfaceAppearance") then x:Destroy() end end
								sa:Clone().Parent = p
							end
						end
						weldTo(handle, p)
					end
				end
				m:Destroy()
				-- the gun's own part in that place comes off
				local own = slot.key == "sight" and { "Optic", "Lens" } or slot.key == "muzzle" and { "Muzzle" } or {}
				for _, n in ipairs(own) do
					local o = model:FindFirstChild(n)
					if o then o:Destroy() end
				end
			end
		end
	end
end
-- for the scripts that hold a gun: dress it the way this player has it
function A.apply(model, wid, player)
	local ok, err = pcall(A.dress, model, wid, A.setFor(player, wid))
	if not ok then warn("[WeaponAttachments] " .. tostring(wid) .. ": " .. tostring(err)) end
end
return A

-- (rifles 1) Dec 25 2026

-- (guns 2) Dec 25 2026

-- (guns 5) Jan 2 2027

-- (muzzle 1) Jan 2 2027

-- (ak12m 1) Jan 2 2027
